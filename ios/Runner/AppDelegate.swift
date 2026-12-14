import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let navRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "KiruxNavigationGlass") {
      navRegistrar.register(NavigationGlassFactory(), withId: "kirux/navigation-glass")
    }
    if let glassRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "KiruxLiquidGlass") {
      glassRegistrar.register(LiquidGlassFactory(), withId: "kirux/glass")
    }
  }
}

private final class NavigationGlassFactory: NSObject, FlutterPlatformViewFactory {
  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    let isDark: Bool
    let cornerRadius: CGFloat
    let interactive: Bool
    if let dict = args as? [String: Any] {
      isDark = dict["isDark"] as? Bool ?? false
      cornerRadius = CGFloat((dict["cornerRadius"] as? NSNumber)?.doubleValue ?? 0)
      interactive = dict["interactive"] as? Bool ?? false
    } else {
      isDark = args as? Bool ?? false
      cornerRadius = 0
      interactive = false
    }
    return KiruxGlassPlatformView(
      frame: frame,
      isDark: isDark,
      cornerRadius: cornerRadius,
      interactive: interactive
    )
  }
}

private final class LiquidGlassFactory: NSObject, FlutterPlatformViewFactory {
  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    let dict = args as? [String: Any]
    let isDark = dict?["isDark"] as? Bool ?? false
    let cornerRadius = CGFloat((dict?["cornerRadius"] as? NSNumber)?.doubleValue ?? 20)
    let interactive = dict?["interactive"] as? Bool ?? false
    return KiruxGlassPlatformView(
      frame: frame,
      isDark: isDark,
      cornerRadius: cornerRadius,
      interactive: interactive
    )
  }
}

private final class KiruxGlassPlatformView: NSObject, FlutterPlatformView {
  private let container: UIView

  init(frame: CGRect, isDark: Bool, cornerRadius: CGFloat, interactive: Bool) {
    if UIAccessibility.isReduceTransparencyEnabled {
      let solid = UIView(frame: frame)
      solid.backgroundColor = isDark
        ? UIColor(red: 0.05, green: 0.08, blue: 0.07, alpha: 0.98)
        : UIColor(red: 0.96, green: 0.99, blue: 0.97, alpha: 0.98)
      container = solid
    } else if #available(iOS 26.0, *) {
      let glass = UIGlassEffect(style: .regular)
      glass.isInteractive = interactive
      container = UIVisualEffectView(effect: glass)
    } else {
      container = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
    }
    super.init()
    container.frame = frame
    container.overrideUserInterfaceStyle = isDark ? .dark : .light
    container.isUserInteractionEnabled = false
    container.accessibilityElementsHidden = true
    if cornerRadius > 0 {
      container.layer.cornerRadius = cornerRadius
      container.layer.cornerCurve = .continuous
      container.clipsToBounds = true
    }
  }

  func view() -> UIView {
    container
  }
}
