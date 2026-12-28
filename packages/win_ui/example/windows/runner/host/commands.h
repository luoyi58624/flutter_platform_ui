#ifndef WIN_EXAMPLE_HOST_COMMANDS_H_
#define WIN_EXAMPLE_HOST_COMMANDS_H_

#include <windows.h>

#include "reader.h"

namespace host {

// Only the interactive Windows runner wires these up. Calls use an STA worker;
// neither slow Shell operations nor waiting for an exit blocks sampling.
Reply FileCommand(HWND owner, const std::string& method, const Value& args);
Reply TaskCommand(HWND owner, const std::string& method, const Value& args);

// One path, one default action. No verb, command line, working directory,
// handles or privilege flags are accepted from the Flutter side.
Reply OpenLocalFile(HWND owner, const std::wstring& path);
bool CanManage(HANDLE process, DWORD pid);

inline Reply Done() { return {Value(List{})}; }

inline std::wstring PathArgument(const Value& arg) {
  const auto* text = std::get_if<std::string>(&arg);
  return text ? WidePath(*text) : std::wstring();
}

inline int64_t Stamp(const FILETIME& time) {
  ULARGE_INTEGER ticks{};
  ticks.LowPart = time.dwLowDateTime;
  ticks.HighPart = time.dwHighDateTime;
  return static_cast<int64_t>(ticks.QuadPart);
}

}  // namespace host

#endif  // WIN_EXAMPLE_HOST_COMMANDS_H_
