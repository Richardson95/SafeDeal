import Flutter
import UIKit

/// SafeDeal's iOS host.
///
/// ## What iOS can and cannot do about screenshots
///
/// There is **no public API to prevent a screenshot on iOS.** Anything that
/// claims to is using a private API and will fail App Review. So this class
/// does the two things that *are* possible and genuinely useful:
///
/// 1. **Privacy cover.** When the app resigns active, iOS snapshots the window
///    for the app switcher and writes it to disk. We overlay an opaque brand
///    view first, so that snapshot never contains a wallet balance, a bank
///    reference, or an uploaded ID.
///
/// 2. **Screenshot detection.** `userDidTakeScreenshotNotification` fires after
///    the fact. We forward it to Dart so the event can be written to the deal's
///    audit trail. Forensics, not prevention.
///
/// Treat every iOS screen as photographable. A second phone pointed at the
/// display defeats every platform on earth, so no flow may depend on secrecy
/// of what is rendered.
@main
@objc class AppDelegate: FlutterAppDelegate {

  private static let channelName = "ng.safedeal/screen_guard"

  /// Opaque view shown over the window while the app is backgrounded.
  private var privacyCover: UIView?

  /// Mirrors Android's FLAG_SECURE state. On iOS it only decides whether the
  /// privacy cover is installed — it cannot block the screenshot itself.
  private var isGuarded = false

  private var channel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: AppDelegate.channelName,
        binaryMessenger: controller.binaryMessenger
      )
      channel.setMethodCallHandler { [weak self] call, result in
        switch call.method {
        case "enable":
          self?.isGuarded = true
          result(nil)
        case "disable":
          self?.isGuarded = false
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
      self.channel = channel
    }

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(screenshotTaken),
      name: UIApplication.userDidTakeScreenshotNotification,
      object: nil
    )

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  @objc private func screenshotTaken() {
    guard isGuarded else { return }
    channel?.invokeMethod("onScreenshot", arguments: nil)
  }

  // The snapshot for the app switcher is taken between `willResignActive` and
  // `didEnterBackground`, so the cover must be up by the former and can only
  // come down on `didBecomeActive`.
  override func applicationWillResignActive(_ application: UIApplication) {
    guard isGuarded, privacyCover == nil, let window = window else { return }

    let cover = UIView(frame: window.bounds)
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    // #0F3D91 — SafeDeal Deep Navy. Solid, not blurred: a blur of a balance is
    // still a legible order of magnitude.
    cover.backgroundColor = UIColor(
      red: 0x0F / 255.0, green: 0x3D / 255.0, blue: 0x91 / 255.0, alpha: 1.0
    )

    let label = UILabel()
    label.text = "SafeDeal"
    label.textColor = .white
    label.font = .systemFont(ofSize: 28, weight: .bold)
    label.translatesAutoresizingMaskIntoConstraints = false
    cover.addSubview(label)
    NSLayoutConstraint.activate([
      label.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
      label.centerYAnchor.constraint(equalTo: cover.centerYAnchor),
    ])

    window.addSubview(cover)
    privacyCover = cover
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    privacyCover?.removeFromSuperview()
    privacyCover = nil
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }
}
