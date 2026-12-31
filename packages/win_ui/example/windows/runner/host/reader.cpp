#include "reader.h"

#include <windows.h>
#include <shlobj.h>

#include <map>
#include <utility>

namespace host {

std::string Utf8(const wchar_t* value) {
  const int size = WideCharToMultiByte(CP_UTF8, 0, value, -1, nullptr, 0,
                                       nullptr, nullptr);
  if (size <= 1) return {};
  std::string text(size, '\0');
  WideCharToMultiByte(CP_UTF8, 0, value, -1, text.data(), size, nullptr, nullptr);
  text.pop_back();
  return text;
}

std::wstring WidePath(const std::string& utf8) {
  if (utf8.empty() || utf8.size() > 131000 ||
      utf8.find('\0') != std::string::npos) {
    return {};
  }
  const int size = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS,
                                       utf8.c_str(), -1, nullptr, 0);
  if (size <= 1 || size > 32760) return {};
  std::wstring path(size, L'\0');
  MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8.c_str(), -1,
                      path.data(), size);
  path.pop_back();
  return path;
}

bool LocalVolume(const wchar_t* root) {
  const auto type = GetDriveTypeW(root);
  return type == DRIVE_FIXED || type == DRIVE_REMOVABLE || type == DRIVE_CDROM;
}

// A host path is always absolute and drive-qualified. Do not follow junctions,
// UNC paths or device namespaces from the address bar or a stale menu item.
uint32_t CheckDirectory(const std::wstring& path) {
  if (path.size() < 3 || path[1] != L':' || path[2] != L'\\' ||
      !((path[0] >= L'A' && path[0] <= L'Z') ||
        (path[0] >= L'a' && path[0] <= L'z')) ||
      path.find_first_of(L":/*?\"<>|", 2) != std::wstring::npos ||
      !LocalVolume(path.substr(0, 3).c_str())) {
    return ERROR_BAD_PATHNAME;
  }
  for (size_t start = 3; start < path.size();) {
    size_t end = path.find(L'\\', start);
    if (end == std::wstring::npos) end = path.size();
    if (start == end || path[end - 1] == L'.' || path[end - 1] == L' ') {
      return ERROR_BAD_PATHNAME;
    }
    const auto prefix = L"\\\\?\\" + path.substr(0, end);
    const DWORD attributes = GetFileAttributesW(prefix.c_str());
    if (attributes == INVALID_FILE_ATTRIBUTES) return GetLastError();
    if ((attributes & FILE_ATTRIBUTE_DIRECTORY) == 0) return ERROR_DIRECTORY;
    if (attributes & FILE_ATTRIBUTE_REPARSE_POINT) return ERROR_CANT_ACCESS_FILE;
    start = end + 1;
  }
  return ERROR_SUCCESS;
}

namespace {

constexpr size_t kPageSize = 256;
constexpr size_t kMaxScans = 32;

Reply Roots() {
  List entries;
  const DWORD drives = GetLogicalDrives();
  if (!drives) return Reply::Fail("drives", GetLastError());
  for (int i = 0; i < 26; ++i) {
    if (!(drives & (1u << i))) continue;
    const wchar_t root[] = {static_cast<wchar_t>(L'A' + i), L':', L'\\', 0};
    if (!LocalVolume(root)) continue;
    ULARGE_INTEGER free{}, total{};
    wchar_t label[MAX_PATH + 1]{};
    const bool ready = GetDiskFreeSpaceExW(root, &free, &total, nullptr) != 0;
    if (ready) {
      GetVolumeInformationW(root, label, MAX_PATH + 1, nullptr, nullptr, nullptr,
                            nullptr, 0);
    }
    entries.emplace_back(List{
        Value(Utf8(root)), Value("drive"), Value(Utf8(label)),
        ready ? Value(static_cast<int64_t>(total.QuadPart)) : Value(),
        ready ? Value(static_cast<int64_t>(free.QuadPart)) : Value()});
  }

  const struct {
    const KNOWNFOLDERID* id;
    const char* name;
  } folders[] = {
      {&FOLDERID_Desktop, "desktop"},     {&FOLDERID_Downloads, "downloads"},
      {&FOLDERID_Documents, "documents"}, {&FOLDERID_Pictures, "pictures"},
      {&FOLDERID_Music, "music"},         {&FOLDERID_Videos, "videos"},
      {&FOLDERID_Objects3D, "objects"}};
  for (const auto& folder : folders) {
    PWSTR path = nullptr;
    const auto result = SHGetKnownFolderPath(*folder.id, KF_FLAG_DONT_VERIFY,
                                              nullptr, &path);
    if (SUCCEEDED(result) && path && CheckDirectory(path) == ERROR_SUCCESS) {
      entries.emplace_back(List{Value(Utf8(path)), Value(folder.name)});
    }
    CoTaskMemFree(path);
  }
  return {Value(std::move(entries))};
}

struct Scan {
  HANDLE handle = INVALID_HANDLE_VALUE;
  WIN32_FIND_DATAW item{};
  ULONGLONG last_read = 0;

  ~Scan() {
    if (handle != INVALID_HANDLE_VALUE) FindClose(handle);
  }
};

int64_t FileMillis(const FILETIME& time) {
  ULARGE_INTEGER value{};
  value.LowPart = time.dwLowDateTime;
  value.HighPart = time.dwHighDateTime;
  return static_cast<int64_t>(value.QuadPart / 10000) - 11644473600000LL;
}

}  // namespace

struct Reader::State {
  std::map<int64_t, Scan> scans;
  int64_t next_id = 0;

  // The continuation points to the first unconsumed item. A closed or
  // abandoned cursor cannot silently restart a scan or leak a find handle.
  Reply Page(int64_t id) {
    const auto it = scans.find(id);
    if (it == scans.end()) return Reply::Fail("expired");
    Scan& scan = it->second;
    scan.last_read = GetTickCount64();
    List rows;
    rows.reserve(kPageSize);
    while (rows.size() < kPageSize) {
      const auto& item = scan.item;
      if (wcscmp(item.cFileName, L".") && wcscmp(item.cFileName, L"..")) {
        ULARGE_INTEGER size{};
        size.HighPart = item.nFileSizeHigh;
        size.LowPart = item.nFileSizeLow;
        ULARGE_INTEGER created{};
        created.HighPart = item.ftCreationTime.dwHighDateTime;
        created.LowPart = item.ftCreationTime.dwLowDateTime;
        rows.emplace_back(List{
            Value(Utf8(item.cFileName)), Value(static_cast<int64_t>(item.dwFileAttributes)),
            Value(static_cast<int64_t>(size.QuadPart)), Value(FileMillis(item.ftLastWriteTime)),
            Value(static_cast<int64_t>(created.QuadPart))});
      }
      if (!FindNextFileW(scan.handle, &scan.item)) {
        const DWORD error = GetLastError();
        scans.erase(it);
        if (error != ERROR_NO_MORE_FILES) return Reply::Fail("directory", error);
        id = 0;
        break;
      }
    }
    return {Value(List{Value(id), Value(std::move(rows))})};
  }

  Reply Begin(const std::string& path) {
    auto folder = WidePath(path);
    const auto error = CheckDirectory(folder);
    if (error != ERROR_SUCCESS) return Reply::Fail("directory", error);
    const auto now = GetTickCount64();
    for (auto it = scans.begin(); it != scans.end();) {
      if (now - it->second.last_read > 60000) {
        it = scans.erase(it);
      } else {
        ++it;
      }
    }
    if (scans.size() >= kMaxScans) return Reply::Fail("busy");
    if (folder.back() != L'\\') folder += L'\\';
    const auto pattern = L"\\\\?\\" + folder + L'*';
    const auto id = ++next_id;
    auto& scan = scans[id];
    scan.handle = FindFirstFileExW(pattern.c_str(), FindExInfoBasic, &scan.item,
                                   FindExSearchNameMatch, nullptr, FIND_FIRST_EX_LARGE_FETCH);
    if (scan.handle == INVALID_HANDLE_VALUE) {
      const DWORD status = GetLastError();
      scans.erase(id);
      if (status == ERROR_FILE_NOT_FOUND) return {Value(List{Value(0), Value(List{})})};
      return Reply::Fail("directory", status);
    }
    return Page(id);
  }
};

Reader::Reader() : state_(std::make_unique<State>()) {}
Reader::~Reader() = default;

Reply Reader::Read(const std::string& method, const Value& argument) {
  if (method == "locations") return Roots();
  if (method == "sample") return SampleMachine();
  if (const auto* name = std::get_if<std::string>(&argument)) {
    if (method == "directory") return state_->Begin(*name);
    if (method == "fileType") return FileType(*name);
  }
  if (const auto id = argument.TryGetLongValue()) {
    if (method == "windowIcon") return WindowIcon(*id);
    if (method == "next") return state_->Page(*id);
    if (method == "close") {
      state_->scans.erase(*id);
      return {};
    }
  }
  return Reply::Fail("unsupported");
}

}  // namespace host
