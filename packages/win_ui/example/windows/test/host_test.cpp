// Run with TEMP pointing at a dedicated scratch directory. No personal file
// names, process names, user paths or system counter values are printed.
#include "../runner/host/reader.h"
#include "../runner/host/transfer.h"

#include <windows.h>

#include <iostream>
#include <set>
#include <utility>

namespace {
using host::List;
using host::Reader;
using host::Value;

#define CHECK(condition)                                      \
  do {                                                        \
    if (!(condition)) {                                       \
      std::cerr << "Failed: " #condition << " at " << __LINE__ \
                << std::endl;                                 \
      return false;                                           \
    }                                                         \
  } while (false)

struct Fixture {
  std::wstring path;
  std::set<std::string> names;

  bool Create() {
    wchar_t temp[MAX_PATH]{};
    const DWORD length = GetTempPathW(MAX_PATH, temp);
    CHECK(length > 0 && length < MAX_PATH);
    std::wstring folder = temp + std::wstring(L"win-host-") +
                          std::to_wstring(GetCurrentProcessId());
    CHECK(CreateDirectoryW(folder.c_str(), nullptr));
    path = std::move(folder);
    for (int i = 0; i < 530; ++i) {
      const std::wstring name = L"\u6d4b\u8bd5-" + std::to_wstring(i) + L".txt";
      HANDLE file = CreateFileW((path + L'\\' + name).c_str(), GENERIC_WRITE,
                                0, nullptr, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, nullptr);
      CHECK(file != INVALID_HANDLE_VALUE);
      CloseHandle(file);
      names.insert(host::Utf8(name.c_str()));
    }
    return true;
  }

  ~Fixture() {
    if (path.empty()) return;
    for (size_t i = 0; i < names.size(); ++i) {
      DeleteFileW((path + L"\\\u6d4b\u8bd5-" + std::to_wstring(i) + L".txt").c_str());
    }
    RemoveDirectoryW(path.c_str());
  }
};

bool DirectoryTest() {
  Fixture fixture;
  CHECK(fixture.Create());
  Reader reader;
  for (const auto* bad : {"..", "\\\\server\\share", "\\\\?\\C:\\",
                          "C:\\..", "C:\\.", "C:\\file:stream", "C:relative"}) {
    CHECK(reader.Read("directory", Value(bad)).error == "directory");
  }
  CHECK(reader.Read("delete", Value()).error == "unsupported");
  CHECK(reader.Read("terminate", Value(1)).error == "unsupported");
  CHECK(reader.Read("fileType", Value("path.txt")).error == "extension");
  const auto locations = reader.Read("locations", Value());
  CHECK(locations.error.empty() && !std::get<List>(locations.value).empty());

  const Value path(host::Utf8(fixture.path.c_str()));
  auto result = reader.Read("directory", path);
  std::set<std::string> found;
  int pages = 0;
  for (;;) {
    CHECK(result.error.empty());
    const auto& page = std::get<List>(result.value);
    const auto& rows = std::get<List>(page.at(1));
    CHECK(!rows.empty() && rows.size() <= 256);
    for (const auto& row : rows) {
      const auto& fields = std::get<List>(row);
      CHECK(fields.size() == 5 && fields.at(2).LongValue() == 0 && fields.at(4).LongValue() > 0);
      CHECK(fields.at(3).LongValue() > 0);
      CHECK(found.insert(std::get<std::string>(fields.at(0))).second);
    }
    ++pages;
    if (!page.at(0).LongValue()) break;
    result = reader.Read("next", page.at(0));
  }
  CHECK(pages == 3 && found == fixture.names);
  for (int i = 0; i < 35; ++i) {
    const auto start = reader.Read("directory", path);
    CHECK(start.error.empty());
    const auto& cursor = std::get<List>(start.value).at(0);
    CHECK(reader.Read("close", cursor).error.empty());
    CHECK(reader.Read("next", cursor).error == "expired");
  }
  const auto icon = reader.Read("fileType", Value(".txt"));
  CHECK(icon.error.empty());
  const auto& type = std::get<List>(icon.value);
  CHECK(!std::get<std::string>(type.at(0)).empty());
  const auto* png = std::get_if<std::vector<uint8_t>>(&type.at(1));
  CHECK(png && png->size() > 8 && png->at(0) == 137 && png->at(1) == 'P');
  return true;
}

bool SampleTest() {
  Reader reader;
  int64_t previous = 0;
  for (int pass = 0; pass < 2; ++pass) {
    const auto result = reader.Read("sample", Value());
    CHECK(result.error.empty());
    const auto& values = std::get<List>(result.value);
    CHECK(values.size() == 12 && values[1].LongValue() >= previous);
    CHECK(values[3].LongValue() >= values[4].LongValue());
    CHECK(values[5].LongValue() > 0);
    previous = values[1].LongValue();
    bool self = false;
    for (const auto& process : std::get<List>(values[11])) {
      const auto& row = std::get<List>(process);
      CHECK(row.size() == 14);
      if (row[0].LongValue() == GetCurrentProcessId()) {
        CHECK(row[1].LongValue() > 0 && row[4].LongValue() > 0);
        CHECK(row[5].TryGetLongValue() && row[6].LongValue() > 0);
        CHECK(!std::get<bool>(row[10]) && row[11].LongValue() > 0);
        self = true;
      }
    }
    CHECK(self);
    CHECK(std::get<List>(reader.Read("windowIcon", Value(-1)).value).at(0).IsNull());
  }
  return true;
}
// Only touches files allocated inside the private fixture. Clipboard formats
// are exercised in memory without acquiring or emptying the user's clipboard.
bool FileTest(bool with_recycle) {
  wchar_t temp[MAX_PATH]{};
  CHECK(GetTempPathW(MAX_PATH, temp));
  const auto root = temp + std::wstring(L"win-edit-") + std::to_wstring(GetCurrentProcessId());
  CHECK(CreateDirectoryW(root.c_str(), nullptr));
  const auto folder = root + L"\\\u8d44\u6599";
  const auto path = root + L"\\\u4f7f\u7528\u8bf4\u660e.txt";
  const auto renamed = root + L"\\space & (1).txt";
  const Value directory(host::Utf8(root.c_str()));
  const auto create = [&](const std::string& name, bool is_folder) {
    return host::FileCommand(nullptr, "editCreate", Value(List{directory, Value(name), Value(is_folder)}));
  };
  for (const char* invalid : {"..", "AUX.txt", "a:b", "a/b", "x\\file", "PRN .txt", "x ", "x.", "NUL"}) {
    CHECK(create(invalid, true).error == "name");
  }
  CHECK(create(host::Utf8(L"\u8d44\u6599"), true).error.empty());
  CHECK(create(host::Utf8(L"\u4f7f\u7528\u8bf4\u660e.txt"), false).error.empty());
  CHECK(!create(host::Utf8(L"\u4f7f\u7528\u8bf4\u660e.txt"), false).error.empty());
  host::FileRef file{path}, sub{folder};
  CHECK(file.Check(true) == 0 && !file.folder() && file.created > 0);
  CHECK(sub.Check(true) == 0 && sub.folder());
  HGLOBAL drop = host::EncodeDrop({file, sub});
  host::Files decoded;
  CHECK(drop && host::DecodeDrop(drop, &decoded) && decoded.size() == 2);
  CHECK(decoded[0].path == path && decoded[1].path == folder);
  GlobalFree(drop);
  CHECK(!host::DecodeDrop(nullptr, &decoded));
  CHECK(!host::Transfer(nullptr, {sub}, folder, host::Operation::copy).error.empty());
  CHECK(host::Transfer(nullptr, {file}, root, host::Operation::move).error == "same");
  const auto before = file.created;
  file.created++;
  CHECK(host::FileCommand(nullptr, "editRecycle", Value(List{file.Encode()})).system_error == ERROR_FILE_INVALID);
  CHECK(host::FileCommand(nullptr, "editOpen", file.Encode()).system_error == ERROR_FILE_INVALID);
  file.created = before;
  CHECK(host::FileCommand(nullptr, "editRename",
                           Value(List{file.Encode(), Value(host::Utf8(L"\u8d44\u6599"))})).error == "rename");
  CHECK(host::FileCommand(nullptr, "editRename",
                           Value(List{file.Encode(), Value("space & (1).txt")})).error.empty());
  file.path = renamed;
  CHECK(file.Check(false) == 0);
  const auto copied = host::Transfer(nullptr, {file}, folder, host::Operation::copy);
  CHECK(copied.error.empty() && std::get<List>(copied.value).size() == 1);
  const auto again = host::Transfer(nullptr, {file}, folder, host::Operation::copy);
  CHECK(again.error.empty() && std::get<List>(again.value).size() == 1);
  const auto other = host::PathArgument(std::get<List>(again.value)[0]);
  CHECK(!other.empty() && other != L"space & (1).txt" && other.find_first_of(L"\\/:") == std::wstring::npos);
  CHECK(DeleteFileW((folder + L"\\" + other).c_str()));
  CHECK(DeleteFileW((folder + L"\\space & (1).txt").c_str()));
  CHECK(host::Transfer(nullptr, {file}, folder, host::Operation::move).error.empty());
  CHECK(GetFileAttributesW(renamed.c_str()) == INVALID_FILE_ATTRIBUTES);
  if (with_recycle) {
    // Exercise only the newly created item. No enumeration, global undo or
    // emptying of the user's Recycle Bin. A recovery id works exactly once.
    host::FileRef moved{folder + L"\\space & (1).txt"};
    CHECK(moved.Check(true) == 0);
    auto result = host::FileCommand(nullptr, "editRecycle", Value(List{moved.Encode()}));
    CHECK(result.error.empty() && std::get<List>(result.value).size() == 1);
    CHECK(GetFileAttributesW(moved.path.c_str()) == INVALID_FILE_ATTRIBUTES);
    const auto& id = std::get<List>(result.value)[0];
    CHECK(host::FileCommand(nullptr, "editRestore", id).error.empty());
    CHECK(moved.Check(true) == 0);
    CHECK(host::FileCommand(nullptr, "editRestore", id).error == "expiredRestore");
  }
  CHECK(DeleteFileW((folder + L"\\space & (1).txt").c_str()));
  CHECK(RemoveDirectoryW(folder.c_str()));
  CHECK(RemoveDirectoryW(root.c_str()));
  return true;
}

bool TaskTest() {
  const auto call = [](const char* action, DWORD pid, int64_t start, int level = -1) {
    List request{Value(static_cast<int64_t>(pid)), Value(start)};
    if (level >= 0) request.emplace_back(level);
    return host::TaskCommand(nullptr, action, Value(request));
  };
  FILETIME birth{}, exit{}, kernel{}, user{};
  CHECK(GetProcessTimes(GetCurrentProcess(), &birth, &exit, &kernel, &user));
  CHECK(call("taskEnd", 4, 1).error == "identity");
  CHECK(call("taskEnd", GetCurrentProcessId(), host::Stamp(birth)).error == "protected");
  CHECK(host::TaskCommand(nullptr, "taskRun", Value("notepad.exe & other")).error == "program");
  CHECK(host::TaskCommand(nullptr, "taskRun", Value("\\\\server\\share\\a.exe")).error == "open");
  CHECK(host::TaskCommand(nullptr, "taskEnd", Value(123)).error == "identity");

  // Only start a short-lived, invisible copy of this test. Keep the creation
  // handle open until after PID, executable, start time and exit are verified.
  wchar_t image[MAX_PATH]{};
  CHECK(GetModuleFileNameW(nullptr, image, MAX_PATH));
  auto command = L"\"" + std::wstring(image) + L"\" --host-test-child";
  STARTUPINFOW startup{};
  startup.cb = sizeof(startup);
  PROCESS_INFORMATION child{};
  CHECK(CreateProcessW(image, command.data(), nullptr, nullptr, FALSE, CREATE_NO_WINDOW,
                       nullptr, nullptr, &startup, &child));
  CloseHandle(child.hThread);
  CHECK(GetProcessTimes(child.hProcess, &birth, &exit, &kernel, &user));
  const auto start = host::Stamp(birth);
  const auto pid = GetProcessId(child.hProcess);
  CHECK(pid == child.dwProcessId && pid != GetCurrentProcessId());
  std::cout << "Fixture PID " << pid << " start " << start << " --host-test-child\n";
  auto info = call("taskInfo", pid, start);
  CHECK(info.error.empty());
  CHECK(_wcsicmp(host::PathArgument(std::get<List>(info.value)[0]).c_str(), image) == 0);
  CHECK(call("taskEnd", pid, start + 1).error == "gone");
  CHECK(WaitForSingleObject(child.hProcess, 0) == WAIT_TIMEOUT);
  CHECK(call("taskPriority", pid, start, 99).error == "priority");
  CHECK(call("taskPriority", pid, start, 0).error.empty());
  CHECK(GetPriorityClass(child.hProcess) == IDLE_PRIORITY_CLASS);
  CHECK(call("taskClose", pid, start).error == "noWindow");
  CHECK(call("taskEnd", pid, start).error.empty());
  CHECK(WaitForSingleObject(child.hProcess, 0) == WAIT_OBJECT_0);
  CHECK(!call("taskEnd", pid, start).error.empty());
  CloseHandle(child.hProcess);
  return true;
}
}  // namespace

int main(int argc, char* argv[]) {
  if (argc == 2 && std::string(argv[1]) == "--host-test-child") {
    Sleep(5000);
    return 0;
  }
  SetThreadErrorMode(SEM_FAILCRITICALERRORS | SEM_NOOPENFILEERRORBOX, nullptr);
  const auto com = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  const bool recycle = argc == 2 && std::string(argv[1]) == "--with-recycle";
  const bool ok = DirectoryTest() && SampleTest() && FileTest(recycle) && TaskTest();
  if (SUCCEEDED(com)) CoUninitialize();
  if (!ok) return 1;
  if (recycle) std::cout << "PASSED: recycle, scoped restore and replay rejection\n";
  std::cout << "PASSED: enumeration, icons, counters, create/rename/copy/move, clipboard codec, PID guards, priority and exit\n";
  return 0;
}
