#include "flutter_window.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <windows.h>

#include <optional>

#include "flutter/generated_plugin_registrant.h"

namespace {
void SetAudioPerformanceBoost(bool active) {
  PROCESS_POWER_THROTTLING_STATE power_state{};
  power_state.Version = PROCESS_POWER_THROTTLING_CURRENT_VERSION;
  power_state.ControlMask = PROCESS_POWER_THROTTLING_EXECUTION_SPEED;
  power_state.StateMask = active ? 0 : PROCESS_POWER_THROTTLING_EXECUTION_SPEED;
  ::SetProcessInformation(::GetCurrentProcess(), ProcessPowerThrottling,
                          &power_state, sizeof(power_state));

  static HMODULE avrt = ::LoadLibraryW(L"avrt.dll");
  if (avrt != nullptr) {
    using AvSetMmThreadFn = HANDLE(WINAPI*)(LPCWSTR, LPDWORD);
    static auto av_set_fn = reinterpret_cast<AvSetMmThreadFn>(
        ::GetProcAddress(avrt, "AvSetMmThreadCharacteristicsW"));
    if (active && av_set_fn != nullptr) {
      DWORD task_index = 0;
      av_set_fn(L"Audio", &task_index);
    }
  }
}
}  // namespace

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

  auto audio_channel =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "spindle/windows_audio",
          &flutter::StandardMethodCodec::GetInstance());
  audio_channel->SetMethodCallHandler([](const auto& call, auto result) {
    if (call.method_name() == "setAudioActive") {
      bool active = false;
      if (const auto* val = std::get_if<bool>(call.arguments())) {
        active = *val;
      }
      SetAudioPerformanceBoost(active);
      result->Success();
    } else {
      result->NotImplemented();
    }
  });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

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
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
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
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
