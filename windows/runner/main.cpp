#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter_windows.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  // Fit the default window inside the primary monitor's work area and center it,
  // so the app is fully visible on small laptop screens (e.g. 1366x768).
  RECT work_area = {0, 0, 1280, 800};
  ::SystemParametersInfoW(SPI_GETWORKAREA, 0, &work_area, 0);
  const POINT anchor = {0, 0};
  HMONITOR monitor = ::MonitorFromPoint(anchor, MONITOR_DEFAULTTOPRIMARY);
  const UINT dpi = FlutterDesktopGetDpiForMonitor(monitor);
  const double scale = dpi > 0 ? dpi / 96.0 : 1.0;
  const int logical_w =
      static_cast<int>((work_area.right - work_area.left) / scale);
  const int logical_h =
      static_cast<int>((work_area.bottom - work_area.top) / scale);
  int width = 1320;
  int height = 860;
  if (logical_w > 320 && width > logical_w - 40) width = logical_w - 40;
  if (logical_h > 320 && height > logical_h - 40) height = logical_h - 40;
  int left = logical_w > width ? (logical_w - width) / 2 : 0;
  int top = logical_h > height ? (logical_h - height) / 2 : 0;
  if (left < 0) left = 0;
  if (top < 0) top = 0;
  Win32Window::Point origin(static_cast<unsigned int>(left),
                            static_cast<unsigned int>(top));
  Win32Window::Size size(static_cast<unsigned int>(width),
                         static_cast<unsigned int>(height));
  if (!window.Create(L"\u8BC1\u4EF6\u4E0E\u6750\u6599\u6863\u6848\u7BA1\u5BB6", origin, size)) {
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
