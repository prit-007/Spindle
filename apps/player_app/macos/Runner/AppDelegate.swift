import Cocoa
import FlutterMacOS
import MediaPlayer

@main
class AppDelegate: FlutterAppDelegate {
  private var mediaChannel: FlutterMethodChannel?

  override func applicationDidFinishLaunching(_ notification: Notification) {
    super.applicationDidFinishLaunching(notification)
    if let controller = mainFlutterWindow?.contentViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "spindle/macos_media",
        binaryMessenger: controller.engine.binaryMessenger
      )
      mediaChannel = channel
      channel.setMethodCallHandler { call, result in
        if call.method == "updateNowPlaying", let args = call.arguments as? [String: Any] {
          var info = [String: Any]()
          if let title = args["title"] as? String {
            info[MPMediaItemPropertyTitle] = title
          }
          if let artist = args["artist"] as? String {
            info[MPMediaItemPropertyArtist] = artist
          }
          if let duration = args["durationSec"] as? Double {
            info[MPMediaItemPropertyPlaybackDuration] = duration
          }
          if let elapsed = args["positionSec"] as? Double {
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
          }
          if let playing = args["isPlaying"] as? Bool {
            info[MPNowPlayingInfoPropertyPlaybackRate] = playing ? 1.0 : 0.0
          }
          MPNowPlayingInfoCenter.default().nowPlayingInfo = info
          result(nil)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      let remote = MPRemoteCommandCenter.shared()
      remote.playCommand.addTarget { [weak self] _ in
        self?.mediaChannel?.invokeMethod("play", arguments: nil)
        return .success
      }
      remote.pauseCommand.addTarget { [weak self] _ in
        self?.mediaChannel?.invokeMethod("pause", arguments: nil)
        return .success
      }
      remote.nextTrackCommand.addTarget { [weak self] _ in
        self?.mediaChannel?.invokeMethod("next", arguments: nil)
        return .success
      }
      remote.previousTrackCommand.addTarget { [weak self] _ in
        self?.mediaChannel?.invokeMethod("previous", arguments: nil)
        return .success
      }
    }
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationShouldHandleReopen(
    _ sender: NSApplication,
    hasVisibleWindows flag: Bool
  ) -> Bool {
    if !flag {
      mainFlutterWindow?.makeKeyAndOrderFront(nil)
    }
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
