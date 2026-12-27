#pragma once

#include <windows.h>

#include <cwchar>

// Only for the temporary Windows benchmark runner. Call before attaching a
// console, initializing Flutter, or creating any windows. Never switch desktops.
inline bool IsMountDesktop() {
  wchar_t expected[128] = {}, current[128] = {}, input[128] = {};
  const DWORD length = GetEnvironmentVariableW(L"MOUNT_DESKTOP", expected, 128);
  if (length == 0 || length >= 128 || std::wcsncmp(expected, L"Mount-", 6) != 0)
    return false;

  DWORD bytes = 0;
  const HDESK thread = GetThreadDesktop(GetCurrentThreadId());
  if (!thread || !GetUserObjectInformationW(thread, UOI_NAME, current,
                                             sizeof(current), &bytes) ||
      std::wcscmp(current, expected) != 0)
    return false;

  const HDESK active = OpenInputDesktop(0, FALSE, DESKTOP_READOBJECTS);
  if (!active) return false;
  const BOOL read = GetUserObjectInformationW(active, UOI_NAME, input,
                                               sizeof(input), &bytes);
  CloseDesktop(active);
  return read && _wcsicmp(input, expected) != 0;
}
