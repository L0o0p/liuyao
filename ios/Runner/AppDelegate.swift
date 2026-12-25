import AVFoundation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let sfxPlayer = NativeSfxPlayer()
  private let foldRegions = FoldRegionBridge()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LiuyaoSfxPlugin") {
      let channel = FlutterMethodChannel(
        name: "liuyao/sfx",
        binaryMessenger: registrar.messenger()
      )
      sfxPlayer.attach(to: channel)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LiuyaoFoldPlugin") {
      let channel = FlutterMethodChannel(
        name: "liuyao/fold",
        binaryMessenger: registrar.messenger()
      )
      foldRegions.attach(to: channel)
    }
  }
}

/// 把 iPhone Duo 的 division / occlusion 区域送给 Flutter。
/// 布局只看 reservedRegions；铰链回调只用来在窗口尺寸不变时重新读取区域。
private final class FoldRegionBridge {
  private var channel: FlutterMethodChannel?
  private weak var probe: FoldProbeView?
  private var lastPayload = ""
  private var installAttempts = 0

  func attach(to channel: FlutterMethodChannel) {
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result([])
        return
      }
      if call.method == "current" {
        self.installProbeIfNeeded()
        result(self.snapshot())
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    installProbeIfNeeded()
  }

  private func installProbeIfNeeded() {
    guard probe == nil, let host = flutterView() else {
      if probe == nil, installAttempts < 20 {
        installAttempts += 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
          self?.installProbeIfNeeded()
        }
      }
      return
    }
    let probe = FoldProbeView(frame: host.bounds)
    probe.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    probe.isUserInteractionEnabled = false
    probe.onChange = { [weak self] in self?.publish() }
    host.addSubview(probe)
    self.probe = probe
    publish()
  }

  private func flutterView() -> UIView? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    for scene in scenes {
      for window in scene.windows {
        if let view = window.rootViewController?.view, view.bounds.width > 0 {
          return view
        }
      }
    }
    return nil
  }

  private func snapshot() -> [[String: Any]] {
    probe?.regions() ?? []
  }

  private func publish() {
    let payload = snapshot()
    let signature = payload.map { "\($0)" }.joined(separator: "|")
    guard signature != lastPayload else { return }
    lastPayload = signature
    channel?.invokeMethod("regions", arguments: payload)
  }
}

private final class FoldProbeView: UIView {
  var onChange: (() -> Void)?
  private var hingeInstalled = false

  override func didMoveToWindow() {
    super.didMoveToWindow()
    installHingeIfNeeded()
    onChange?()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    onChange?()
  }

  private func installHingeIfNeeded() {
    guard !hingeInstalled, window != nil else { return }
    hingeInstalled = true
    if #available(iOS 27.1, *) {
      // 半开和展平可能不改变窗口尺寸，所以用铰链更新触发重新读取折痕区域。
      let interaction = UIHingeInteraction { [weak self] _, _ in
        self?.onChange?()
      }
      addInteraction(interaction)
    }
  }

  func regions() -> [[String: Any]] {
    guard #available(iOS 27.1, *) else { return [] }
    var result: [[String: Any]] = []
    append(kind: .division, name: "division", into: &result)
    append(kind: .occlusion, name: "occlusion", into: &result)
    return result
  }

  @available(iOS 27.1, *)
  private func append(
    kind: UIView.ReservedRegion.Kind,
    name: String,
    into result: inout [[String: Any]]
  ) {
    for region in reservedRegions(kind: kind) where region.isActive {
      let frame = region.frame
      result.append([
        "kind": name,
        "x": frame.origin.x,
        "y": frame.origin.y,
        "w": frame.size.width,
        "h": frame.size.height,
      ])
    }
  }
}

private final class NativeSfxPlayer {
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
      // 忽略解码或音频会话异常，不影响学习交互。
    }
  }
}
