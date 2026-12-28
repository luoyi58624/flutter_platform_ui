#include "transfer.h"

#include <shellapi.h>

#include <algorithm>
#include <cwctype>
#include <set>

namespace host {
namespace {

// In particular, do not let a filename become a relative path, an alternate
// stream or a DOS device when it crosses from extended to Shell paths.
bool ValidName(const std::wstring& name) {
  if (name.empty() || name.size() > 255 || name.back() == L' ' || name.back() == L'.' ||
      name.find_first_of(L"\\/:*?\"<>|") != std::wstring::npos ||
      std::any_of(name.begin(), name.end(), [](wchar_t c) { return c < 32; })) return false;
  auto stem = name.substr(0, name.find(L'.'));
  while (!stem.empty() && stem.back() == L' ') stem.pop_back();
  std::transform(stem.begin(), stem.end(), stem.begin(), towupper);
  if (stem == L"CON" || stem == L"PRN" || stem == L"AUX" || stem == L"NUL" ||
      stem == L"CONIN$" || stem == L"CONOUT$") return false;
  return !(stem.size() == 4 && (stem.substr(0, 3) == L"COM" || stem.substr(0, 3) == L"LPT") &&
           wcschr(L"0123456789\u00b9\u00b2\u00b3", stem[3]));
}

std::wstring Parent(const std::wstring& path) {
  const auto slash = path.rfind(L'\\');
  if (slash == std::wstring::npos) return {};
  return path.substr(0, slash == 2 ? 3 : slash);
}

std::wstring Join(const std::wstring& folder, const std::wstring& leaf) {
  return folder + (folder.back() == L'\\' ? L"" : L"\\") + leaf;
}

DWORD Decode(const Value& value, FileRef* ref, bool change) {
  const auto* row = std::get_if<List>(&value);
  if (!row || row->size() != 2) return ERROR_INVALID_DATA;
  ref->path = PathArgument(row->at(0));
  ref->created = row->at(1).TryGetLongValue().value_or(0);
  if (ref->created <= 0) return ERROR_FILE_INVALID;
  return ref->Check(change);
}

Reply Create(const List& args) {
  if (args.size() != 3) return Reply::Fail("arguments");
  const auto path = PathArgument(args[0]);
  const auto name = PathArgument(args[1]);
  const bool* folder = std::get_if<bool>(&args[2]);
  if (!folder || !ValidName(name)) return Reply::Fail("name");
  const auto status = CheckDirectory(path);
  if (status != ERROR_SUCCESS) return Reply::Fail("create", status);
  const auto full = L"\\\\?\\" + Join(path, name);
  if (*folder) {
    if (!CreateDirectoryW(full.c_str(), nullptr)) return Reply::Fail("create", GetLastError());
  } else {
    const HANDLE file = CreateFileW(full.c_str(), GENERIC_WRITE, FILE_SHARE_READ, nullptr,
                                    CREATE_NEW, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE) return Reply::Fail("create", GetLastError());
    CloseHandle(file);
  }
  return Done();
}

Reply Rename(const List& args) {
  if (args.size() != 2) return Reply::Fail("arguments");
  FileRef ref;
  const auto status = Decode(args[0], &ref, true);
  if (status != ERROR_SUCCESS) return Reply::Fail("rename", status);
  const auto name = PathArgument(args[1]);
  if (!ValidName(name)) return Reply::Fail("name");
  const auto target = Join(Parent(ref.path), name);
  if (ref.path == target) return Done();
  // The new name is a single leaf in the original directory. Never replace
  // an existing item, including one that appeared after the prompt opened.
  if (!MoveFileExW((L"\\\\?\\" + ref.path).c_str(), (L"\\\\?\\" + target).c_str(), 0)) {
    return Reply::Fail("rename", GetLastError());
  }
  return Done();
}

}  // namespace

DWORD FileRef::Check(bool change) {
  const auto folder_path = Parent(path);
  if (folder_path.empty() || !ValidName(path.substr(path.rfind(L'\\') + 1))) return ERROR_BAD_PATHNAME;
  const auto status = CheckDirectory(folder_path);
  if (status != ERROR_SUCCESS) return status;
  WIN32_FILE_ATTRIBUTE_DATA data{};
  if (!GetFileAttributesExW((L"\\\\?\\" + path).c_str(), GetFileExInfoStandard, &data)) {
    return GetLastError();
  }
  attributes = data.dwFileAttributes;
  if (attributes & FILE_ATTRIBUTE_REPARSE_POINT) return ERROR_CANT_ACCESS_FILE;
  if (change && (attributes & FILE_ATTRIBUTE_SYSTEM)) return ERROR_ACCESS_DENIED;
  const int64_t stamp = Stamp(data.ftCreationTime);
  if (created && created != stamp) return ERROR_FILE_INVALID;
  created = stamp;
  return ERROR_SUCCESS;
}

Reply OpenLocalFile(HWND owner, const std::wstring& path) {
  FileRef file{path};
  const auto status = file.Check(false);
  if (status != ERROR_SUCCESS) return Reply::Fail("open", status);
  if (file.folder()) return Reply::Fail("program");
  const auto directory = Parent(path);
  SHELLEXECUTEINFOW info{};
  info.cbSize = sizeof(info);
  info.fMask = SEE_MASK_NOASYNC | SEE_MASK_FLAG_NO_UI;
  info.hwnd = owner;
  info.lpFile = path.c_str();
  info.lpDirectory = directory.c_str();
  info.nShow = SW_SHOWNORMAL;
  if (!ShellExecuteExW(&info)) return Reply::Fail("open", GetLastError());
  return Done();
}

Reply FileCommand(HWND owner, const std::string& method, const Value& args) {
  if (method == "editClipboard") return InspectPaste();
  if (method == "editRestore") return Restore(owner, args.TryGetLongValue().value_or(0));
  const auto* values = std::get_if<List>(&args);
  if (!values) return Reply::Fail("arguments");
  if (method == "editCreate") return Create(*values);
  if (method == "editRename") return Rename(*values);
  if (method == "editOpen") {
    FileRef file;
    const auto status = Decode(args, &file, false);
    if (status != ERROR_SUCCESS) return Reply::Fail("open", status);
    return OpenLocalFile(owner, file.path);
  }
  if (method == "editPaste") {
    if (values->size() != 2) return Reply::Fail("arguments");
    return Paste(owner, PathArgument(values->at(0)), values->at(1).TryGetLongValue().value_or(0));
  }
  const bool recycle = method == "editRecycle";
  const bool cut = method == "editCut";
  if (!recycle && !cut && method != "editCopy") return Reply::Fail("unsupported");
  if (values->empty() || values->size() > kTransferLimit) return Reply::Fail("limit");
  Files files;
  std::set<std::wstring> paths;
  for (const auto& row : *values) {
    FileRef file;
    const auto status = Decode(row, &file, recycle || cut);
    if (status != ERROR_SUCCESS) return Reply::Fail("item", status);
    if (!paths.insert(file.path).second) return Reply::Fail("arguments");
    files.push_back(std::move(file));
  }
  if (recycle) return Transfer(owner, files, {}, Operation::recycle);
  return PutFiles(owner, files, cut);
}

}  // namespace host
