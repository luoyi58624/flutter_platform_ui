#include "commands.h"

#include <shobjidl.h>
#include <wrl/client.h>

#include <algorithm>
#include <array>
#include <limits>
#include <memory>
#include <vector>

namespace host {
namespace {

using Handle = std::unique_ptr<void, decltype(&CloseHandle)>;

// A session alone isn't an ownership check (e.g. "Run as different user").
struct User {
  alignas(TOKEN_USER) BYTE data[sizeof(TOKEN_USER) + SECURITY_MAX_SID_SIZE]{};
  PSID sid = nullptr;
  DWORD session = 0;

  explicit User(HANDLE process) {
    HANDLE token = nullptr;
    if (!OpenProcessToken(process, TOKEN_QUERY, &token)) return;
    DWORD size = 0;
    if (GetTokenInformation(token, TokenUser, data, sizeof(data), &size) &&
        GetTokenInformation(token, TokenSessionId, &session, sizeof(session), &size)) {
      sid = reinterpret_cast<TOKEN_USER*>(data)->User.Sid;
    }
    CloseHandle(token);
  }
};

constexpr DWORD kPriorities[] = {IDLE_PRIORITY_CLASS, BELOW_NORMAL_PRIORITY_CLASS,
                                 NORMAL_PRIORITY_CLASS, ABOVE_NORMAL_PRIORITY_CLASS};

std::wstring ImageName(HANDLE process) {
  DWORD size = 32768;
  std::wstring path(size, L'\0');
  if (!QueryFullProcessImageNameW(process, 0, path.data(), &size)) return {};
  path.resize(size);
  return path;
}

struct MainWindow {
  DWORD pid;
  HWND window = nullptr;
};

BOOL CALLBACK FindWindowForTask(HWND window, LPARAM data) {
  auto& target = *reinterpret_cast<MainWindow*>(data);
  DWORD pid = 0;
  if (GetWindowThreadProcessId(window, &pid) && pid == target.pid &&
      IsWindowVisible(window) && !GetWindow(window, GW_OWNER) &&
      !(GetWindowLongPtrW(window, GWL_EXSTYLE) & WS_EX_TOOLWINDOW)) {
    target.window = window;
    return FALSE;
  }
  return TRUE;
}

Reply WindowAction(DWORD pid, bool close) {
  MainWindow target{pid};
  EnumWindows(FindWindowForTask, reinterpret_cast<LPARAM>(&target));
  const HWND window = target.window;
  DWORD owner = 0;
  if (!window || !GetWindowThreadProcessId(window, &owner) || owner != pid) {
    return Reply::Fail("noWindow");
  }
  if (close) {
    // Asynchronous: the application can ask to save, or veto the close.
    if (!PostMessageW(window, WM_CLOSE, 0, 0)) return Reply::Fail("window", GetLastError());
  } else {
    if (IsIconic(window)) ShowWindowAsync(window, SW_RESTORE);
    if (!SetForegroundWindow(window)) return Reply::Fail("foreground");
  }
  return Done();
}

// Resolve short program names only in Windows' own two directories. Never
// search the current directory, PATH, a command interpreter or a URL handler.
std::wstring Program(std::wstring name) {
  if (name.size() >= 2 && name.front() == L'"' && name.back() == L'"') {
    name = name.substr(1, name.size() - 2);
  }
  if (name.empty()) return {};
  if (name.find_first_of(L":\\/") != std::wstring::npos) return name;
  if (name.find_first_not_of(L"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
                             L"0123456789._-") != std::wstring::npos) return {};
  if (name.find(L'.') == std::wstring::npos) name += L".exe";
  if (name.size() <= 4 || _wcsicmp(name.c_str() + name.size() - 4, L".exe")) return {};
  for (const auto get_path : {GetSystemDirectoryW, GetWindowsDirectoryW}) {
    wchar_t root[MAX_PATH + 1]{};
    const UINT size = get_path(root, MAX_PATH + 1);
    if (size == 0 || size > MAX_PATH) continue;
    const auto file = root + std::wstring(L"\\") + name;
    if (GetFileAttributesW(file.c_str()) != INVALID_FILE_ATTRIBUTES) return file;
  }
  return {};
}

Reply Browse(HWND owner) {
  Microsoft::WRL::ComPtr<IFileOpenDialog> dialog;
  HRESULT hr = CoCreateInstance(CLSID_FileOpenDialog, nullptr, CLSCTX_INPROC_SERVER,
                                 IID_PPV_ARGS(&dialog));
  const COMDLG_FILTERSPEC types[] = {{L"\u7a0b\u5e8f", L"*.exe"}, {L"\u6240\u6709\u6587\u4ef6", L"*.*"}};
  if (SUCCEEDED(hr)) hr = dialog->SetFileTypes(2, types);
  if (SUCCEEDED(hr)) hr = dialog->SetOptions(FOS_FORCEFILESYSTEM | FOS_FILEMUSTEXIST |
                                               FOS_PATHMUSTEXIST | FOS_NOCHANGEDIR | FOS_DONTADDTORECENT);
  if (SUCCEEDED(hr)) hr = dialog->Show(owner);
  if (hr == HRESULT_FROM_WIN32(ERROR_CANCELLED)) return Done();
  Microsoft::WRL::ComPtr<IShellItem> file;
  if (SUCCEEDED(hr)) hr = dialog->GetResult(&file);
  PWSTR path = nullptr;
  if (SUCCEEDED(hr)) hr = file->GetDisplayName(SIGDN_FILESYSPATH, &path);
  if (FAILED(hr)) return Reply::Fail("browse", HRESULT_CODE(hr));
  Reply result{Value(List{Value(Utf8(path))})};
  CoTaskMemFree(path);
  return result;
}

}  // namespace

bool CanManage(HANDLE process, DWORD pid) {
  if (pid <= 4 || pid == GetCurrentProcessId()) return false;
  DWORD shell = 0;
  GetWindowThreadProcessId(GetShellWindow(), &shell);
  if (shell == pid) return false;
  BOOL critical = TRUE;
  if (!IsProcessCritical(process, &critical) || critical) return false;
  static const User self(GetCurrentProcess());
  const User target(process);
  return self.sid && target.sid && self.session == target.session &&
         EqualSid(self.sid, target.sid);
}

Reply TaskCommand(HWND owner, const std::string& method, const Value& args) {
  if (method == "taskBrowse") return Browse(owner);
  if (method == "taskRun") {
    const auto path = Program(PathArgument(args));
    if (path.empty()) return Reply::Fail("program");
    return OpenLocalFile(owner, path);
  }
  const bool info = method == "taskInfo";
  const bool ending = method == "taskEnd";
  const bool priority = method == "taskPriority";
  if (!info && !ending && !priority && method != "taskSwitch" && method != "taskClose") {
    return Reply::Fail("unsupported");
  }
  const auto* values = std::get_if<List>(&args);
  if (!values || values->size() != (priority ? 3u : 2u)) return Reply::Fail("identity");
  const auto id = values->at(0).TryGetLongValue();
  const auto start = values->at(1).TryGetLongValue();
  if (!id || *id <= 4 || *id > MAXDWORD || !start || *start <= 0) return Reply::Fail("identity");
  const DWORD pid = static_cast<DWORD>(*id);
  DWORD access = PROCESS_QUERY_LIMITED_INFORMATION | SYNCHRONIZE;
  if (ending) access |= PROCESS_TERMINATE;
  if (priority) access |= PROCESS_SET_INFORMATION;
  const Handle process(OpenProcess(access, FALSE, pid), CloseHandle);
  if (!process) {
    const DWORD error = GetLastError();
    return Reply::Fail(error == ERROR_INVALID_PARAMETER ? "gone" : "protected", error);
  }
  // Hold this exact kernel object through the action. Re-opening by PID after
  // a confirmation or acting on a previous sample could target a new process.
  FILETIME created{}, exit{}, kernel{}, user{};
  if (!GetProcessTimes(process.get(), &created, &exit, &kernel, &user) ||
      Stamp(created) != *start || WaitForSingleObject(process.get(), 0) != WAIT_TIMEOUT) {
    return Reply::Fail("gone");
  }
  if (info) {
    const auto path = ImageName(process.get());
    if (path.empty()) return Reply::Fail("image", GetLastError());
    const auto level = GetPriorityClass(process.get());
    const auto match = std::find(std::begin(kPriorities), std::end(kPriorities), level);
    const int index = match == std::end(kPriorities) ? -1 : static_cast<int>(match - kPriorities);
    return {Value(List{Value(Utf8(path.c_str())), Value(index)})};
  }
  if (!CanManage(process.get(), pid)) return Reply::Fail("protected");
  if (ending) {
    if (!TerminateProcess(process.get(), 1)) return Reply::Fail("end", GetLastError());
    if (WaitForSingleObject(process.get(), 2500) != WAIT_OBJECT_0) return Reply::Fail("exiting");
    return Done();
  }
  if (priority) {
    const auto index = values->at(2).TryGetLongValue();
    if (!index || *index < 0 || *index >= static_cast<int64_t>(std::size(kPriorities))) {
      return Reply::Fail("priority");
    }
    if (!SetPriorityClass(process.get(), kPriorities[*index])) return Reply::Fail("priority", GetLastError());
    return Done();
  }
  return WindowAction(pid, method == "taskClose");
}

}  // namespace host
