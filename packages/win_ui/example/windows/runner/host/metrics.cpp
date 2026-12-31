#include "reader.h"

#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#include <dwmapi.h>
#include <iphlpapi.h>
#include <pdh.h>
#include <pdhmsg.h>
#include <psapi.h>
#include <tlhelp32.h>

#include <unordered_map>
#include <utility>

#include "commands.h"
#include "icon.h"

namespace host {
namespace {

int64_t Ticks(const FILETIME& time) {
  ULARGE_INTEGER ticks{};
  ticks.LowPart = time.dwLowDateTime;
  ticks.HighPart = time.dwHighDateTime;
  return static_cast<int64_t>(ticks.QuadPart);
}

// Keep the actual handles native. A token is meaningful only for an icon
// observed on a visible application window during the latest sample.
using IconMap = std::unordered_map<HICON, int64_t>;
using Windows = std::unordered_map<DWORD, HICON>;
thread_local IconMap active_icons;
thread_local int64_t next_icon = 0;

// Never send synchronous messages to a potentially hung application. Window
// class icons need neither application paths nor window titles.
BOOL CALLBACK CollectWindow(HWND window, LPARAM context) {
  if (!IsWindowVisible(window) || GetWindow(window, GW_OWNER) ||
      (GetWindowLongPtrW(window, GWL_EXSTYLE) & WS_EX_TOOLWINDOW)) {
    return TRUE;
  }
  DWORD cloaked = 0;
  DwmGetWindowAttribute(window, DWMWA_CLOAKED, &cloaked, sizeof(cloaked));
  DWORD pid = 0;
  if (!cloaked && GetWindowThreadProcessId(window, &pid)) {
    auto& icon = (*reinterpret_cast<Windows*>(context))[pid];
    if (!icon) {
      icon = reinterpret_cast<HICON>(GetClassLongPtrW(window, GCLP_HICONSM));
      if (!icon) {
        icon = reinterpret_cast<HICON>(GetClassLongPtrW(window, GCLP_HICON));
      }
    }
  }
  return TRUE;
}

// Missing fields are null, not 0. Creation time distinguishes reused PIDs
// when Dart computes the differences between two independent snapshots.
Value ProcessRow(const PROCESSENTRY32W& p, bool has_window, HICON icon) {
  Value start, cpu, memory, read, written, handles, session;
  bool can_manage = false;
  const HANDLE process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE,
                                     p.th32ProcessID);
  if (process) {
    FILETIME created{}, exited{}, kernel{}, user{};
    if (GetProcessTimes(process, &created, &exited, &kernel, &user)) {
      start = Value(Ticks(created));
      cpu = Value(Ticks(kernel) + Ticks(user));
      can_manage = CanManage(process, p.th32ProcessID);
    }
    DWORD count = 0;
    if (GetProcessHandleCount(process, &count)) handles = Value(static_cast<int64_t>(count));
    if (ProcessIdToSessionId(p.th32ProcessID, &count)) session = Value(static_cast<int64_t>(count));
    PROCESS_MEMORY_COUNTERS counters{};
    counters.cb = sizeof(counters);
    if (GetProcessMemoryInfo(process, &counters, sizeof(counters))) {
      memory = Value(static_cast<int64_t>(counters.WorkingSetSize));
    }
    IO_COUNTERS io{};
    if (GetProcessIoCounters(process, &io)) {
      read = Value(static_cast<int64_t>(io.ReadTransferCount));
      written = Value(static_cast<int64_t>(io.WriteTransferCount));
    }
    CloseHandle(process);
  }
  return Value(List{Value(static_cast<int64_t>(p.th32ProcessID)), start,
                    Value(Utf8(p.szExeFile)), Value(has_window),
                    Value(static_cast<int64_t>(p.cntThreads)), cpu, memory,
                    read, written, icon ? Value(active_icons.at(icon)) : Value(),
                    Value(can_manage), Value(static_cast<int64_t>(p.th32ParentProcessID)), handles, session});
}

// Per-process I/O is not physical disk I/O. Query the two system disk rates
// separately, using language-neutral counter names on localized Windows.
class DiskRates {
 public:
  DiskRates() {
    if (PdhOpenQueryW(nullptr, 0, &query_) != ERROR_SUCCESS) return;
    PdhAddEnglishCounterW(query_, L"\\PhysicalDisk(_Total)\\Disk Read Bytes/sec",
                          0, &read_);
    PdhAddEnglishCounterW(query_, L"\\PhysicalDisk(_Total)\\Disk Write Bytes/sec",
                          0, &written_);
  }
  ~DiskRates() {
    if (query_) PdhCloseQuery(query_);
  }

  void Append(List* values) {
    const bool ready = query_ && PdhCollectQueryData(query_) == ERROR_SUCCESS;
    for (const auto counter : {read_, written_}) {
      PDH_FMT_COUNTERVALUE rate{};
      if (ready && counter &&
          PdhGetFormattedCounterValue(counter, PDH_FMT_DOUBLE, nullptr,
                                      &rate) == ERROR_SUCCESS &&
          (rate.CStatus == PDH_CSTATUS_VALID_DATA ||
           rate.CStatus == PDH_CSTATUS_NEW_DATA)) {
        values->emplace_back(rate.doubleValue);
      } else {
        values->emplace_back();
      }
    }
  }

 private:
  PDH_HQUERY query_ = nullptr;
  PDH_HCOUNTER read_ = nullptr;
  PDH_HCOUNTER written_ = nullptr;
};

// Only local link byte counters are used. Drop the rate for a sampling
// interval when the set of active physical adapters changes.
void NetworkTotals(List* values) {
  MIB_IF_TABLE2* table = nullptr;
  if (GetIfTable2(&table) != NO_ERROR) {
    values->resize(values->size() + 3);
    return;
  }
  uint64_t identity = 0;
  uint64_t received = 0;
  uint64_t sent = 0;
  bool connected = false;
  for (ULONG i = 0; i < table->NumEntries; ++i) {
    const auto& row = table->Table[i];
    if (row.OperStatus != IfOperStatusUp ||
        !row.InterfaceAndOperStatusFlags.HardwareInterface ||
        (row.Type != IF_TYPE_ETHERNET_CSMACD && row.Type != IF_TYPE_IEEE80211)) {
      continue;
    }
    connected = true;
    identity ^= row.InterfaceLuid.Value;
    received += row.InOctets;
    sent += row.OutOctets;
  }
  FreeMibTable(table);
  if (!connected) {
    values->resize(values->size() + 3);
    return;
  }
  values->emplace_back(static_cast<int64_t>(identity));
  values->emplace_back(static_cast<int64_t>(received));
  values->emplace_back(static_cast<int64_t>(sent));
}

}  // namespace

Reply WindowIcon(int64_t token) {
  for (const auto& item : active_icons) {
    if (item.second != token) continue;
    const HICON copy = CopyIcon(item.first);
    if (!copy) break;
    Value image = IconPng(copy);
    DestroyIcon(copy);
    return {Value(List{std::move(image)})};
  }
  // Closed windows and stale tokens fall back to a generic UI icon.
  return {Value(List{Value()})};
}

Reply SampleMachine() {
  // The first PDH lookup can be slow. Do not count setup time as part of
  // the first interval between process snapshots.
  thread_local DiskRates disk;
  FILETIME idle{}, kernel{}, user{};
  MEMORYSTATUSEX memory{};
  memory.dwLength = sizeof(memory);
  if (!GetSystemTimes(&idle, &kernel, &user) || !GlobalMemoryStatusEx(&memory)) {
    return Reply::Fail("counters", GetLastError());
  }
  List values{Value(static_cast<int64_t>(GetTickCount64())),
              Value(Ticks(kernel) + Ticks(user)), Value(Ticks(idle)),
              Value(static_cast<int64_t>(memory.ullTotalPhys)),
              Value(static_cast<int64_t>(memory.ullAvailPhys)),
              Value(static_cast<int64_t>(GetActiveProcessorCount(ALL_PROCESSOR_GROUPS)))};
  disk.Append(&values);
  NetworkTotals(&values);

  Windows windows;
  EnumWindows(CollectWindow, reinterpret_cast<LPARAM>(&windows));
  IconMap current;
  for (const auto& entry : windows) {
    const HICON icon = entry.second;
    if (!icon || current.count(icon)) continue;
    const auto previous = active_icons.find(icon);
    current[icon] = previous == active_icons.end() ? ++next_icon : previous->second;
  }
  active_icons.swap(current);
  const HANDLE snapshot = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if (snapshot == INVALID_HANDLE_VALUE) return Reply::Fail("snapshot", GetLastError());
  PROCESSENTRY32W item{};
  item.dwSize = sizeof(item);
  List processes;
  if (Process32FirstW(snapshot, &item)) {
    do {
      if (item.th32ProcessID == 0) continue;  // idle time is not an application
      const auto window = windows.find(item.th32ProcessID);
      const bool app = window != windows.end();
      processes.emplace_back(ProcessRow(item, app, app ? window->second : nullptr));
    } while (Process32NextW(snapshot, &item));
  }
  const DWORD status = GetLastError();
  CloseHandle(snapshot);
  if (status != ERROR_NO_MORE_FILES) return Reply::Fail("snapshot", status);
  values.emplace_back(std::move(processes));
  return {Value(std::move(values))};
}

}  // namespace host
