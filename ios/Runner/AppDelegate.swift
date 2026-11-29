import AVFoundation
import Flutter
import Security
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ItalianoNative") {
      ItalianoNative.register(with: registrar)
    }
  }
}

/// What only the phone does, for lib/data/device.dart: speaking, preparing a
/// photo and keeping the AI settings in the Keychain. Android answers the
/// same channel in MainActivity.kt.
final class ItalianoNative: NSObject, FlutterPlugin {
  private let synthesizer = AVSpeechSynthesizer()
  private var player: AVAudioPlayer?
  private let worker = DispatchQueue(label: "com.juanjuan.app.native", qos: .userInitiated)

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.ren.italianovivo/app",
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(ItalianoNative(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any] ?? [:]
    let rate = (arguments["rate"] as? NSNumber)?.floatValue ?? 1
    switch call.method {
    case "play":
      result(play(path: arguments["path"] as? String ?? "", rate: rate))
    case "say":
      result(
        say(
          text: arguments["text"] as? String ?? "",
          rate: rate,
          language: arguments["language"] as? String ?? "it-IT"
        )
      )
    case "stopSpeaking":
      stop()
      result(nil)
    case "prepareJpeg":
      let path = arguments["path"] as? String ?? ""
      worker.async {
        let jpeg = ItalianoNative.preparedJpeg(path: path)
        DispatchQueue.main.async {
          if let jpeg = jpeg {
            result(FlutterStandardTypedData(bytes: jpeg))
          } else {
            result(FlutterError(code: "native_error", message: "无法读取照片", details: nil))
          }
        }
      }
    case "readSettings":
      result(Keychain.read())
    case "writeSettings":
      if Keychain.write(arguments["value"] as? String ?? "") {
        result(nil)
      } else {
        result(FlutterError(code: "native_error", message: "AI 设置保存失败", details: nil))
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Plays the recording at [path]; false when it cannot be played.
  private func play(path: String, rate: Float) -> Bool {
    stop()
    guard let player = try? AVAudioPlayer(contentsOf: URL(fileURLWithPath: path)) else {
      return false
    }
    player.enableRate = true
    player.rate = min(max(rate, 0.5), 2)
    activateAudio()
    guard player.play() else {
      return false
    }
    self.player = player
    return true
  }

  /// Says [text] with the phone's own voice for [language], a BCP 47 tag
  /// such as de-DE; false when it has none.
  private func say(text: String, rate: Float, language: String) -> Bool {
    stop()
    guard let voice = AVSpeechSynthesisVoice(language: language) else {
      return false
    }
    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = voice
    utterance.rate = min(
      max(AVSpeechUtteranceDefaultSpeechRate * rate, AVSpeechUtteranceMinimumSpeechRate),
      AVSpeechUtteranceMaximumSpeechRate
    )
    activateAudio()
    synthesizer.speak(utterance)
    return true
  }

  private func stop() {
    player?.stop()
    player = nil
    if synthesizer.isSpeaking {
      synthesizer.stopSpeaking(at: .immediate)
    }
  }

  /// Heard with the ring switch on silent too, as a word asked for should
  /// be, and alongside whatever else is playing.
  private func activateAudio() {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers])
    try? session.setActive(true)
  }

  /// The photo at [path] upright, at most 1600 px on its long side, as a JPEG
  /// of at most about 1.5 MB.
  private static func preparedJpeg(path: String) -> Data? {
    guard let image = UIImage(contentsOfFile: path) else {
      return nil
    }
    let longest = max(image.size.width, image.size.height)
    guard longest > 0 else {
      return nil
    }
    let scale = min(1, 1600 / longest)
    let size = CGSize(
      width: max(1, (image.size.width * scale).rounded()),
      height: max(1, (image.size.height * scale).rounded())
    )
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    // Drawing turns the photo the way its orientation says.
    let upright = UIGraphicsImageRenderer(size: size, format: format).image { _ in
      image.draw(in: CGRect(origin: .zero, size: size))
    }
    var quality: CGFloat = 0.88
    var jpeg = upright.jpegData(compressionQuality: quality)
    while let data = jpeg, data.count > 1_500_000, quality > 0.6 {
      quality -= 0.1
      jpeg = upright.jpegData(compressionQuality: quality)
    }
    return jpeg
  }
}

/// The AI settings, API key included, in the Keychain: on this device only,
/// never in a backup.
enum Keychain {
  private static let item: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "com.juanjuan.app",
    kSecAttrAccount as String: "ai_settings",
  ]

  static func read() -> String? {
    var query = item
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var found: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess,
      let data = found as? Data
    else {
      return nil
    }
    return String(data: data, encoding: .utf8)
  }

  static func write(_ value: String) -> Bool {
    let data = Data(value.utf8)
    let status = SecItemUpdate(
      item as CFDictionary,
      [kSecValueData as String: data] as CFDictionary
    )
    guard status == errSecItemNotFound else {
      return status == errSecSuccess
    }
    var added = item
    added[kSecValueData as String] = data
    added[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    return SecItemAdd(added as CFDictionary, nil) == errSecSuccess
  }
}
