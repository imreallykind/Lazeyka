#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <windows.h>
#include <shellapi.h>

#include <memory>
#include <string>
#include <vector>

#include "win32_window.h"

// WM_COPYDATA tag: a second app start hands its lazeyka:// link (UTF-8) to this window.
constexpr ULONG_PTR kDeeplinkCopyData = 0x4C5A;

// Tray icon callbacks (Shell_NotifyIcon).
constexpr UINT kTrayMessage = WM_APP + 1;

// A window that hosts a Flutter view, plus the tray icon (1.0-TZ WIN-1):
// closing the window hides it to the tray while the tray is on.
class FlutterWindow : public Win32Window {
 public:
  // |start_hidden|: autostart with Windows (WIN-2), the window waits in the tray.
  FlutterWindow(const flutter::DartProject& project, bool start_hidden);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  struct MenuItem {
    std::string id;
    std::wstring label;
    bool enabled;
    bool separator;
  };

  void HandleMethod(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  void UpdateTray(const flutter::EncodableMap& args);
  void AddTrayIcon();
  void ShowTrayMenu();
  void ShowFromTray();

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // "lazeyka/win": deeplinks from later app starts, tray and window control.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;

  bool start_hidden_;
  bool quitting_ = false;
  bool tray_added_ = false;
  NOTIFYICONDATAW tray_ = {};
  HICON tray_icon_ = nullptr;
  std::wstring tray_icon_name_;
  std::vector<MenuItem> menu_;
  // Explorer restarted: the tray icon has to be added again.
  UINT taskbar_created_ = 0;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
