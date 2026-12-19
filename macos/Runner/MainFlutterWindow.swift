import AVFoundation
import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private let sfxPlayer = MacSfxPlayer()

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    let channel = FlutterMethodChannel(
      name: "liuyao/sfx",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    sfxPlayer.attach(to: channel)

    super.awakeFromNib()
  }
}

private final class MacSfxPlayer {
  private var cache: [String: Data] = [:]
  private var activePlayers: [AVAudioPlayer] = []

  func attach(to channel: FlutterMethodChannel) {
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      if call.method == "play", let args = call.arguments as? [String: Any],
        let id = args["id"] as? String
      {
        if let typed = args["bytes"] as? FlutterStandardTypedData {
          self.cache[id] = typed.data
        }
        guard let data = self.cache[id] else {
          result("need_bytes")
          return
        }
        let rate = Float((args["rate"] as? Double) ?? 1.0)
        let volume = Float((args["volume"] as? Double) ?? 1.0)
        self.play(data: data, rate: rate, volume: volume)
        result("ok")
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func play(data: Data, rate: Float, volume: Float) {
    activePlayers.removeAll { !$0.isPlaying }
    if activePlayers.count > 8 {
      activePlayers.removeFirst()
    }
    do {
      let player = try AVAudioPlayer(data: data)
      player.enableRate = true
      player.rate = max(0.5, min(2.0, rate))
      player.volume = max(0.0, min(1.0, volume))
      player.prepareToPlay()
      player.play()
      activePlayers.append(player)
    } catch {
      // 忽略异常
    }
  }
}
