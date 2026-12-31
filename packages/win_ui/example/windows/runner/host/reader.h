#ifndef WIN_EXAMPLE_HOST_READER_H_
#define WIN_EXAMPLE_HOST_READER_H_

#include <flutter/encodable_value.h>

#include <cstdint>
#include <memory>
#include <string>

namespace host {

using Value = flutter::EncodableValue;
using List = flutter::EncodableList;

// The bridge exposes snapshots and enumeration cursors, never OS handles.
// Errors carry stable categories, not a user's file names or paths.
struct Reply {
  Value value;
  std::string error;
  uint32_t system_error = 0;

  static Reply Fail(const char* message, uint32_t code = 0) {
    return {Value(), message, code};
  }
};

// Each instance is owned by one worker. Directory reads cannot delay sampling.
// Reads and commands have separate dispatchers and worker lifetimes.
class Reader {
 public:
  Reader();
  ~Reader();
  Reader(const Reader&) = delete;
  Reader& operator=(const Reader&) = delete;

  Reply Read(const std::string& method, const Value& argument);

 private:
  struct State;
  std::unique_ptr<State> state_;
};

Reply SampleMachine();
Reply WindowIcon(int64_t token);
Reply FileType(const std::string& extension);
std::string Utf8(const wchar_t* value);
std::wstring WidePath(const std::string& utf8);
uint32_t CheckDirectory(const std::wstring& path);

}  // namespace host

#endif  // WIN_EXAMPLE_HOST_READER_H_
