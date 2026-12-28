#ifndef WIN_EXAMPLE_HOST_TRANSFER_H_
#define WIN_EXAMPLE_HOST_TRANSFER_H_

#include <vector>

#include "commands.h"

namespace host {

constexpr size_t kTransferLimit = 4096;

// Re-read metadata at each boundary, not just when the user first selected a
// row. File times stay in 100 ns units; never reconstruct them from UI dates.
struct FileRef {
  std::wstring path;
  int64_t created = 0;
  DWORD attributes = 0;

  bool folder() const { return (attributes & FILE_ATTRIBUTE_DIRECTORY) != 0; }
  DWORD Check(bool change);
  Value Encode() const { return Value(List{Value(Utf8(path.c_str())), Value(created)}); }
};

using Files = std::vector<FileRef>;
enum class Operation { copy, move, recycle };

Reply Transfer(HWND owner, const Files& files, const std::wstring& destination,
               Operation operation);
Reply Restore(HWND owner, int64_t ticket);
Reply PutFiles(HWND owner, const Files& files, bool cut);
Reply InspectPaste();
Reply Paste(HWND owner, const std::wstring& destination, int64_t sequence);

// These two functions only handle memory; tests don't replace the clipboard.
HGLOBAL EncodeDrop(const Files& files);
bool DecodeDrop(HGLOBAL drop, Files* files);

}  // namespace host

#endif  // WIN_EXAMPLE_HOST_TRANSFER_H_
