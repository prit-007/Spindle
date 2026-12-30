import AVFoundation
import AVKit
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var audioSessionChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    configureAudioSession()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "spindle/ios_audio_session",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    audioSessionChannel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      if call.method == "showAirPlayPicker" {
        DispatchQueue.main.async {
          self?.triggerAirPlayPicker()
        }
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func configureAudioSession() {
    let session = AVAudioSession.sharedInstance()
    do {
      try session.setCategory(.playback, mode: .default, options: [])
      try session.setActive(true)
    } catch {
      // Ignore simulator/session configuration failures.
    }
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleRouteChange(_:)),
      name: AVAudioSession.routeChangeNotification,
      object: session
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleInterruption(_:)),
      name: AVAudioSession.interruptionNotification,
      object: session
    )
  }

  @objc private func handleRouteChange(_ notification: Notification) {
    guard
      let userInfo = notification.userInfo,
      let reasonRaw = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
      let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw)
    else { return }
    if reason == .oldDeviceUnavailable {
      audioSessionChannel?.invokeMethod("pauseOnBecomingNoisy", arguments: nil)
    }
  }

  @objc private func handleInterruption(_ notification: Notification) {
    guard
      let userInfo = notification.userInfo,
      let typeRaw = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
      let type = AVAudioSession.InterruptionType(rawValue: typeRaw)
    else { return }
    switch type {
    case .began:
      audioSessionChannel?.invokeMethod("interruptionBegan", arguments: nil)
    case .ended:
      let optionsRaw = (userInfo[AVAudioSessionInterruptionOptionKey] as? UInt) ?? 0
      let shouldResume = AVAudioSession.InterruptionOptions(rawValue: optionsRaw).contains(.shouldResume)
      audioSessionChannel?.invokeMethod("interruptionEnded", arguments: ["shouldResume": shouldResume])
    @unknown default:
      break
    }
  }

  private func triggerAirPlayPicker() {
    guard let root = window?.rootViewController?.view else { return }
    let picker = AVRoutePickerView(frame: .zero)
    picker.isHidden = true
    root.addSubview(picker)
    for subview in picker.subviews {
      if let button = subview as? UIButton {
        button.sendActions(for: .touchUpInside)
        break
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
      picker.removeFromSuperview()
    }
  }
}
