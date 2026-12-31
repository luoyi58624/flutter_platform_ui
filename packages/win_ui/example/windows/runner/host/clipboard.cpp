#include "transfer.h"

#include <shlobj.h>

#include <algorithm>
#include <cstring>
#include <memory>
#include <set>

namespace host {
namespace {

constexpr size_t kMaxDropBytes = 16 * 1024 * 1024;

class Clipboard {
 public:
  explicit Clipboard(HWND owner) : opened_(OpenClipboard(owner) != FALSE) {}
  ~Clipboard() {
    if (opened_) CloseClipboard();
  }
  explicit operator bool() const { return opened_; }

 private:
  bool opened_;
};

struct Clip {
  DWORD sequence = 0;
  bool move = false;
  Files files;
};

// Both belong to the edit worker. Retain snapshots, not global memory handles.
// Inspecting a foreign clipboard happens only following an explicit Paste.
thread_local Clip published;
thread_local Clip preview;

UINT Effect() {
  static const UINT format = RegisterClipboardFormatW(CFSTR_PREFERREDDROPEFFECT);
  return format;
}

bool IsCut() {
  const auto handle = GetClipboardData(Effect());
  if (!handle || GlobalSize(handle) < sizeof(DWORD)) return false;
  const auto* effect = static_cast<const DWORD*>(GlobalLock(handle));
  if (!effect) return false;
  const bool cut = *effect == DROPEFFECT_MOVE;
  GlobalUnlock(handle);
  return cut;
}

}  // namespace

HGLOBAL EncodeDrop(const Files& files) {
  if (files.empty() || files.size() > kTransferLimit) return nullptr;
  size_t size = sizeof(DROPFILES) + sizeof(wchar_t);
  for (const auto& item : files) {
    size += (item.path.size() + 1) * sizeof(wchar_t);
    if (size > kMaxDropBytes) return nullptr;
  }
  HGLOBAL memory = GlobalAlloc(GHND, size);
  if (!memory) return nullptr;
  auto* header = static_cast<DROPFILES*>(GlobalLock(memory));
  if (!header) {
    GlobalFree(memory);
    return nullptr;
  }
  header->pFiles = sizeof(DROPFILES);
  header->fWide = TRUE;
  auto* target = reinterpret_cast<wchar_t*>(header + 1);
  for (const auto& item : files) {
    target = std::copy(item.path.begin(), item.path.end(), target);
    *target++ = L'\0';
  }
  *target = L'\0';
  GlobalUnlock(memory);
  return memory;
}

// Never trust offsets, counts or terminators from another application's drop.
bool DecodeDrop(HGLOBAL drop, Files* files) {
  if (!drop) return false;
  const size_t size = GlobalSize(drop);
  if (size < sizeof(DROPFILES) || size > kMaxDropBytes) return false;
  auto* header = static_cast<DROPFILES*>(GlobalLock(drop));
  if (!header) return false;
  const size_t offset = header->pFiles;
  bool valid = false;
  if (header->fWide && offset >= sizeof(DROPFILES) && offset < size && offset % 2 == 0) {
    const auto* begin = reinterpret_cast<wchar_t*>(reinterpret_cast<BYTE*>(header) + offset);
    const auto* end = begin + (size - offset) / sizeof(wchar_t);
    std::set<std::wstring> seen;
    while (begin < end && *begin && files->size() < kTransferLimit) {
      const auto* nul = std::find(begin, end, L'\0');
      if (nul == end || nul - begin > 32760) break;
      std::wstring path(begin, nul);
      if (!seen.insert(path).second) break;
      files->push_back({std::move(path)});
      begin = nul + 1;
    }
    valid = !files->empty() && begin < end && *begin == 0;
  }
  GlobalUnlock(drop);
  if (!valid) files->clear();
  return valid;
}

Reply PutFiles(HWND owner, const Files& files, bool cut) {
  if (!owner || !Effect()) return Reply::Fail("clipboard");
  using Block = std::unique_ptr<void, decltype(&GlobalFree)>;
  Block drop(EncodeDrop(files), GlobalFree);
  Block effect(GlobalAlloc(GHND, sizeof(DWORD)), GlobalFree);
  if (!drop || !effect) return Reply::Fail("limit");
  auto* data = static_cast<DWORD*>(GlobalLock(effect.get()));
  if (!data) return Reply::Fail("clipboard");
  *data = cut ? DROPEFFECT_MOVE : DROPEFFECT_COPY;
  GlobalUnlock(effect.get());
  Clipboard clipboard(owner);
  if (!clipboard || !EmptyClipboard() || !SetClipboardData(CF_HDROP, drop.get())) {
    return Reply::Fail("clipboard");
  }
  drop.release();  // ownership passed to Windows
  if (!SetClipboardData(Effect(), effect.get())) return Reply::Fail("clipboard");
  effect.release();
  published = {GetClipboardSequenceNumber(), cut, files};
  preview = {};
  return Done();
}

Reply InspectPaste() {
  Clip clip;
  {
    Clipboard clipboard(nullptr);
    if (!clipboard) return Reply::Fail("clipboard");
    if (!DecodeDrop(GetClipboardData(CF_HDROP), &clip.files)) return Reply::Fail("noFiles");
    clip.move = IsCut();
    clip.sequence = GetClipboardSequenceNumber();
  }
  if (!clip.sequence) return Reply::Fail("clipboard");
  if (clip.sequence == published.sequence) {
    clip = published;
  } else {
    published = {};
  }
  List names;
  for (auto& item : clip.files) {
    const auto error = item.Check(clip.move);
    if (error != ERROR_SUCCESS) return Reply::Fail("item", error);
    names.emplace_back(Utf8(item.path.c_str()));
  }
  preview = std::move(clip);
  return {Value(List{Value(static_cast<int64_t>(preview.sequence)), Value(preview.move),
                     Value(std::move(names))})};
}

Reply Paste(HWND owner, const std::wstring& destination, int64_t sequence) {
  if (sequence <= 0 || sequence != preview.sequence || sequence != GetClipboardSequenceNumber()) {
    return Reply::Fail("clipboardChanged");
  }
  Clip clip = std::move(preview);
  preview = {};
  auto reply = Transfer(owner, clip.files, destination, clip.move ? Operation::move : Operation::copy);
  if (clip.move && reply.error.empty()) {
    // Never clear a newer clipboard, even if another app changed it mid-copy.
    Clipboard clipboard(owner);
    if (clipboard && sequence == GetClipboardSequenceNumber()) EmptyClipboard();
    published = {};
  }
  return reply;
}

}  // namespace host
