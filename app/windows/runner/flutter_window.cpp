#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"

namespace {

std::wstring Widen(const std::string& utf8) {
  if (utf8.empty()) return std::wstring();
  int size = ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(),
                                   static_cast<int>(utf8.size()), nullptr, 0);
  std::wstring wide(size, L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()),
                        wide.data(), size);
  return wide;
}

const flutter::EncodableValue* Find(const flutter::EncodableMap& map,
                                    const char* key) {
  auto it = map.find(flutter::EncodableValue(key));
  return it == map.end() ? nullptr : &it->second;
}

std::string StringOf(const flutter::EncodableMap& map, const char* key) {
  const auto* value = Find(map, key);
  const auto* text = value ? std::get_if<std::string>(value) : nullptr;
  return text ? *text : std::string();
}

bool BoolOf(const flutter::EncodableMap& map, const char* key, bool fallback) {
  const auto* value = Find(map, key);
  const auto* flag = value ? std::get_if<bool>(value) : nullptr;
  return flag ? *flag : fallback;
}

// <exe dir>\data\flutter_assets\assets\tray\<name>.ico
std::wstring TrayIconPath(const std::wstring& name) {
  wchar_t exe[MAX_PATH];
  DWORD length = ::GetModuleFileNameW(nullptr, exe, MAX_PATH);
  std::wstring dir(exe, length);
  dir = dir.substr(0, dir.find_last_of(L'\\'));
  return dir + L"\\data\\flutter_assets\\assets\\tray\\" + name + L".ico";
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project,
                             bool start_hidden)
    : project_(project), start_hidden_(start_hidden) {}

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
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "lazeyka/win",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        HandleMethod(call, std::move(result));
      });
  taskbar_created_ = ::RegisterWindowMessageW(L"TaskbarCreated");
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    if (!start_hidden_) this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (tray_added_) {
    ::Shell_NotifyIconW(NIM_DELETE, &tray_);
    tray_added_ = false;
  }
  if (tray_icon_) {
    ::DestroyIcon(tray_icon_);
    tray_icon_ = nullptr;
  }
  channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

void FlutterWindow::HandleMethod(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();
  if (method == "tray") {
    const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
    if (args) UpdateTray(*args);
    result->Success();
  } else if (method == "show") {
    ShowFromTray();
    result->Success();
  } else if (method == "hide") {
    ::ShowWindow(GetHandle(), SW_HIDE);
    result->Success();
  } else if (method == "quit") {
    quitting_ = true;
    ::PostMessage(GetHandle(), WM_CLOSE, 0, 0);
    result->Success();
  } else {
    result->NotImplemented();
  }
}

// args: {icon: "on" | "off" | "connecting", tooltip, items: [{id, label, enabled, separator}]}
void FlutterWindow::UpdateTray(const flutter::EncodableMap& args) {
  std::wstring icon = Widen(StringOf(args, "icon"));
  if (icon != tray_icon_name_) {
    HICON loaded = static_cast<HICON>(::LoadImageW(
        nullptr, TrayIconPath(icon).c_str(), IMAGE_ICON,
        ::GetSystemMetrics(SM_CXSMICON), ::GetSystemMetrics(SM_CYSMICON),
        LR_LOADFROMFILE));
    if (loaded) {
      if (tray_icon_) ::DestroyIcon(tray_icon_);
      tray_icon_ = loaded;
      tray_icon_name_ = icon;
    }
  }

  menu_.clear();
  const auto* items = Find(args, "items");
  const auto* list = items ? std::get_if<flutter::EncodableList>(items) : nullptr;
  if (list) {
    for (const auto& value : *list) {
      const auto* item = std::get_if<flutter::EncodableMap>(&value);
      if (!item) continue;
      menu_.push_back({StringOf(*item, "id"), Widen(StringOf(*item, "label")),
                       BoolOf(*item, "enabled", true),
                       BoolOf(*item, "separator", false)});
    }
  }

  tray_.cbSize = sizeof(tray_);
  tray_.hWnd = GetHandle();
  tray_.uID = 1;
  tray_.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  tray_.uCallbackMessage = kTrayMessage;
  tray_.hIcon = tray_icon_;
  wcsncpy_s(tray_.szTip, Widen(StringOf(args, "tooltip")).c_str(), _TRUNCATE);
  if (tray_added_) {
    ::Shell_NotifyIconW(NIM_MODIFY, &tray_);
  } else {
    AddTrayIcon();
  }
}

void FlutterWindow::AddTrayIcon() {
  tray_added_ = ::Shell_NotifyIconW(NIM_ADD, &tray_) != FALSE;
}

void FlutterWindow::ShowTrayMenu() {
  HMENU menu = ::CreatePopupMenu();
  for (size_t i = 0; i < menu_.size(); i++) {
    const MenuItem& item = menu_[i];
    if (item.separator) {
      ::AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
    } else {
      ::AppendMenuW(menu, MF_STRING | (item.enabled ? 0 : MF_GRAYED),
                    static_cast<UINT_PTR>(i + 1), item.label.c_str());
    }
  }
  POINT cursor;
  ::GetCursorPos(&cursor);
  // Without the foreground window the menu would not close on an outside click.
  ::SetForegroundWindow(GetHandle());
  UINT chosen = ::TrackPopupMenu(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON,
                                 cursor.x, cursor.y, 0, GetHandle(), nullptr);
  ::PostMessage(GetHandle(), WM_NULL, 0, 0);
  ::DestroyMenu(menu);
  if (chosen > 0 && chosen <= menu_.size() && channel_) {
    channel_->InvokeMethod("trayMenu", std::make_unique<flutter::EncodableValue>(
                                           menu_[chosen - 1].id));
  }
}

void FlutterWindow::ShowFromTray() {
  HWND hwnd = GetHandle();
  ::ShowWindow(hwnd, ::IsIconic(hwnd) ? SW_RESTORE : SW_SHOW);
  ::SetForegroundWindow(hwnd);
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

  if (taskbar_created_ != 0 && message == taskbar_created_) {
    if (tray_added_) AddTrayIcon();
    return 0;
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
    case WM_CLOSE:
      // The ✕ button hides to the tray; "Quit" in the tray menu really closes.
      if (tray_added_ && !quitting_) {
        ::ShowWindow(hwnd, SW_HIDE);
        return 0;
      }
      break;
    case kTrayMessage:
      switch (LOWORD(lparam)) {
        case WM_LBUTTONUP:
          ShowFromTray();
          break;
        case WM_RBUTTONUP:
        case WM_CONTEXTMENU:
          ShowTrayMenu();
          break;
      }
      return 0;
    case WM_COPYDATA: {
      const auto* data = reinterpret_cast<const COPYDATASTRUCT*>(lparam);
      if (data && data->dwData == kDeeplinkCopyData && channel_) {
        std::string link(static_cast<const char*>(data->lpData), data->cbData);
        channel_->InvokeMethod(
            "deeplink", std::make_unique<flutter::EncodableValue>(link));
        return TRUE;
      }
      break;
    }
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
