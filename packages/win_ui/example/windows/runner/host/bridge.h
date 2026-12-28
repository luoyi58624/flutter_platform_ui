#ifndef WIN_EXAMPLE_HOST_BRIDGE_H_
#define WIN_EXAMPLE_HOST_BRIDGE_H_

#include <flutter/flutter_engine.h>
#include <flutter/method_channel.h>

#include <memory>

#include "reader.h"

namespace host {

// Owned by the Windows example, not win_ui. Constructing the channel alone
// starts no worker and requests no host data.
class Bridge {
 public:
  explicit Bridge(flutter::FlutterEngine* engine, HWND owner = nullptr);
  ~Bridge();
  Bridge(const Bridge&) = delete;
  Bridge& operator=(const Bridge&) = delete;

 private:
  class Worker;
  flutter::MethodChannel<Value> channel_;
  std::shared_ptr<int> lifetime_ = std::make_shared<int>(0);
  std::unique_ptr<Worker> files_;
  std::unique_ptr<Worker> metrics_;
  std::unique_ptr<Worker> edits_;
  std::unique_ptr<Worker> tasks_;
};

}  // namespace host

#endif  // WIN_EXAMPLE_HOST_BRIDGE_H_
