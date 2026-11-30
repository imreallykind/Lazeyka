#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>

#include "flutter_window.h"
#include "utils.h"

namespace {
// "Лазейка"
constexpr wchar_t kTitle[] = L"\u041B\u0430\u0437\u0435\u0439\u043A\u0430";
}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();
  // WIN-2: started with Windows: stay in the tray.
  const bool autostart =
      std::find(command_line_arguments.begin(), command_line_arguments.end(),
                "--autostart") != command_line_arguments.end();

  // One window per user session: a second start (a lazeyka:// link) hands its
  // link to the running window, brings it to the front and quits.
  ::CreateMutexW(nullptr, FALSE, L"Lazeyka.SingleInstance");
  if (::GetLastError() == ERROR_ALREADY_EXISTS) {
    HWND other = ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", kTitle);
    if (other && !autostart) {
      if (!command_line_arguments.empty()) {
        const std::string& link = command_line_arguments.front();
        COPYDATASTRUCT data{kDeeplinkCopyData, static_cast<DWORD>(link.size()),
                            const_cast<char*>(link.data())};
        ::SendMessageW(other, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&data));
      }
      // It may be hidden in the tray.
      ::ShowWindow(other, ::IsIconic(other) ? SW_RESTORE : SW_SHOW);
      ::SetForegroundWindow(other);
    }
    return EXIT_SUCCESS;
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project, autostart);
  // Phone-like window: the UI is a single narrow column.
  Win32Window::Point origin(80, 60);
  Win32Window::Size size(460, 860);
  if (!window.Create(kTitle, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
