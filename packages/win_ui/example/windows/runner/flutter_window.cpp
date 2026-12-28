#include "flutter_window.h"

#include <optional>

#include "flutter/generated_plugin_registrant.h"
#include "host/bridge.h"

namespace {
constexpr UINT kFullscreenCommand = 0x1020;
}

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  host_bridge_ = std::make_unique<host::Bridge>(flutter_controller_->engine(), GetHandle());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  if (auto menu = GetSystemMenu(GetHandle(), FALSE)) {
    AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
    AppendMenuW(menu, MF_STRING, kFullscreenCommand,
                L"\u5168\u5C4F\u663E\u793A(&F)\tF11");
  }

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  host_bridge_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

bool FlutterWindow::HandleFullscreenKey(const MSG& message) {
  if (message.wParam != VK_F11 ||
      (message.message != WM_KEYDOWN && message.message != WM_KEYUP) ||
      GetAncestor(message.hwnd, GA_ROOT) != GetHandle()) {
    return false;
  }
  if (message.message == WM_KEYUP) {
    const bool handled = f11_down_;
    f11_down_ = false;
    return handled;
  }
  // Swallow auto-repeat only when this window took the initial key down.
  if (message.lParam & (1L << 30)) return f11_down_;
  if ((GetKeyState(VK_CONTROL) | GetKeyState(VK_SHIFT) |
       GetKeyState(VK_LWIN) | GetKeyState(VK_RWIN)) & 0x8000) {
    return false;
  }
  f11_down_ = true;
  ToggleFullscreen();
  return true;
}

bool FlutterWindow::FitToMonitor() {
  const HWND hwnd = GetHandle();
  MONITORINFO monitor{};
  monitor.cbSize = sizeof(monitor);
  if (!GetMonitorInfo(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST),
                      &monitor)) {
    return false;
  }
  const RECT& bounds = monitor.rcMonitor;
  return SetWindowPos(hwnd, nullptr, bounds.left, bounds.top,
                      bounds.right - bounds.left, bounds.bottom - bounds.top,
                      SWP_NOZORDER | SWP_NOOWNERZORDER | SWP_FRAMECHANGED) != 0;
}

void FlutterWindow::ToggleFullscreen() {
  const HWND hwnd = GetHandle();
  const LONG_PTR style = GetWindowLongPtr(hwnd, GWL_STYLE);
  if (!fullscreen_) {
    placement_.length = sizeof(placement_);
    if (!GetWindowPlacement(hwnd, &placement_)) return;
    fullscreen_ = true;
    SetWindowLongPtr(hwnd, GWL_STYLE, style & ~WS_OVERLAPPEDWINDOW);
    if (FitToMonitor()) return;
  }
  // Recover the caption as well if the active display disappeared during F11.
  fullscreen_ = false;
  SetWindowLongPtr(hwnd, GWL_STYLE, style | WS_OVERLAPPEDWINDOW);
  SetWindowPlacement(hwnd, &placement_);
  SetWindowPos(hwnd, nullptr, 0, 0, 0, 0,
               SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER |
                   SWP_NOOWNERZORDER | SWP_FRAMECHANGED);
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_SYSCOMMAND:
      if ((wparam & 0xfff0) == kFullscreenCommand) {
        ToggleFullscreen();
        return 0;
      }
      break;
    case WM_DISPLAYCHANGE:
      if (fullscreen_) FitToMonitor();
      break;
    case WM_FONTCHANGE:
      if (flutter_controller_) flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
