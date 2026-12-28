#include "bridge.h"
#include "commands.h"

#include <flutter/standard_method_codec.h>
#include <windows.h>

#include <condition_variable>
#include <deque>
#include <functional>
#include <mutex>
#include <thread>
#include <utility>

namespace host {

// Keep a directory cursor on the same thread for its entire lifetime. A slow
// volume or a Shell icon lookup must not delay painting or task sampling.
class Bridge::Worker {
 public:
  using Job = std::function<void(Reader&)>;

  explicit Worker(bool shell) : thread_([this, shell] { Run(shell); }) {}
  ~Worker() {
    {
      std::lock_guard<std::mutex> lock(mutex_);
      stopping_ = true;
      queue_.clear();
    }
    ready_.notify_one();
    thread_.join();
  }

  void Post(Job job) {
    {
      std::lock_guard<std::mutex> lock(mutex_);
      queue_.push_back(std::move(job));
    }
    ready_.notify_one();
  }

 private:
  void Run(bool shell) {
    // Empty removable drives must report an error instead of a modal prompt.
    SetThreadErrorMode(SEM_FAILCRITICALERRORS | SEM_NOOPENFILEERRORBOX, nullptr);
    const auto com = CoInitializeEx(nullptr, shell ? COINIT_APARTMENTTHREADED : COINIT_MULTITHREADED);
    Reader reader;
    for (;;) {
      Job job;
      {
        std::unique_lock<std::mutex> lock(mutex_);
        ready_.wait(lock, [this] { return stopping_ || !queue_.empty(); });
        if (stopping_) break;
        job = std::move(queue_.front());
        queue_.pop_front();
      }
      job(reader);
    }
    if (SUCCEEDED(com)) CoUninitialize();
  }

  std::mutex mutex_;
  std::condition_variable ready_;
  std::deque<Job> queue_;
  bool stopping_ = false;
  std::thread thread_;
};

Bridge::Bridge(flutter::FlutterEngine* engine, HWND owner)
    : channel_(engine->messenger(), "win_example/host",
               &flutter::StandardMethodCodec::GetInstance()) {
  channel_.SetMethodCallHandler(
      [this, engine, owner](const flutter::MethodCall<Value>& call,
                     std::unique_ptr<flutter::MethodResult<Value>> result) {
        const bool process_data =
            call.method_name() == "sample" || call.method_name() == "windowIcon";
        const bool task = call.method_name().rfind("task", 0) == 0;
        const bool edit = call.method_name().rfind("edit", 0) == 0;
        auto& worker = task ? tasks_ : edit ? edits_ : process_data ? metrics_ : files_;
        if (!worker) worker = std::make_unique<Worker>(task || edit);
        std::shared_ptr<flutter::MethodResult<Value>> response(std::move(result));
        std::weak_ptr<int> alive = lifetime_;
        worker->Post([engine, alive, response, owner, task, edit, method = call.method_name(),
                      args = call.arguments() ? *call.arguments() : Value()](Reader& reader) {
          auto reply = task ? TaskCommand(owner, method, args)
                            : edit ? FileCommand(owner, method, args)
                                   : reader.Read(method, args);
          engine->PostPlatformThreadTask([alive, response, reply = std::move(reply)] {
            if (alive.expired()) return;
            if (reply.error.empty()) {
              response->Success(reply.value);
            } else {
              response->Error(reply.error, "", Value(static_cast<int64_t>(reply.system_error)));
            }
          });
        });
      });
}

Bridge::~Bridge() {
  channel_.SetMethodCallHandler(nullptr);
  lifetime_.reset();
  // Workers are joined before the owning FlutterWindow releases the engine.
}

}  // namespace host
