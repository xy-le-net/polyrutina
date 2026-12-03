#include "flutter_window.h"

#include <optional>
#include <stdexcept>
#include <string>

#include <flutter/standard_method_codec.h>
#include <wincred.h>

#include "flutter/generated_plugin_registrant.h"

namespace {

constexpr wchar_t kOriginCredentialTarget[] =
    L"polyrutina/journal_origin/v1";

std::string NewOriginKey() {
  GUID guid{};
  const HRESULT status = CoCreateGuid(&guid);
  if (FAILED(status)) {
    throw std::runtime_error("Could not generate a journal origin UUID.");
  }

  wchar_t buffer[39]{};
  if (StringFromGUID2(guid, buffer, ARRAYSIZE(buffer)) == 0) {
    throw std::runtime_error("Could not format a journal origin UUID.");
  }
  std::string value;
  value.reserve(36);
  for (int index = 1; index < 37; index++) {
    value.push_back(static_cast<char>(buffer[index]));
  }
  return value;
}

std::optional<std::string> ReadOriginKey() {
  PCREDENTIALW credential = nullptr;
  if (!CredReadW(kOriginCredentialTarget, CRED_TYPE_GENERIC, 0,
                 &credential)) {
    if (GetLastError() == ERROR_NOT_FOUND) {
      return std::nullopt;
    }
    throw std::runtime_error("Could not read the Windows identity credential.");
  }

  const std::string value(
      reinterpret_cast<const char*>(credential->CredentialBlob),
      credential->CredentialBlobSize);
  CredFree(credential);
  return value;
}

void WriteOriginKey(const std::string& value) {
  CREDENTIALW credential{};
  credential.Type = CRED_TYPE_GENERIC;
  credential.TargetName = const_cast<LPWSTR>(kOriginCredentialTarget);
  credential.Persist = CRED_PERSIST_LOCAL_MACHINE;
  credential.UserName = const_cast<LPWSTR>(L"polyrutina");
  credential.CredentialBlobSize = static_cast<DWORD>(value.size());
  credential.CredentialBlob =
      reinterpret_cast<LPBYTE>(const_cast<char*>(value.data()));
  if (!CredWriteW(&credential, 0)) {
    throw std::runtime_error("Could not write the Windows identity credential.");
  }
}

std::string GetOrCreateOriginKey() {
  const auto existing = ReadOriginKey();
  if (existing.has_value()) {
    return *existing;
  }
  const std::string value = NewOriginKey();
  WriteOriginKey(value);
  return value;
}

std::string ReplaceOriginKey() {
  const std::string value = NewOriginKey();
  WriteOriginKey(value);
  return value;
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
  identity_channel_ = std::make_unique<flutter::MethodChannel<>>(
      flutter_controller_->engine()->messenger(),
      "polyrutina/installation_identity",
      &flutter::StandardMethodCodec::GetInstance());
  identity_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<>& call,
         std::unique_ptr<flutter::MethodResult<>> result) {
        try {
          if (call.method_name() == "getOrCreateOriginKey") {
            result->Success(flutter::EncodableValue(GetOrCreateOriginKey()));
          } else if (call.method_name() == "replaceOriginKey") {
            result->Success(flutter::EncodableValue(ReplaceOriginKey()));
          } else {
            result->NotImplemented();
          }
        } catch (const std::exception& error) {
          result->Error("identity_store_failed", error.what());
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
  identity_channel_.reset();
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
