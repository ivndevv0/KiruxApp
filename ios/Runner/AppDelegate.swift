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
    engineBridge.pluginRegistry.registrar(forPlugin: "KiruxNavigationGlass")?
      .register(NavigationGlassFactory(), withId: "kirux/navigation-glass")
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
    NavigationGlassView(frame: frame, isDark: args as? Bool ?? false)
  }
}

private final class NavigationGlassView: NSObject, FlutterPlatformView {
  private let material: UIView

  init(frame: CGRect, isDark: Bool) {
    if UIAccessibility.isReduceTransparencyEnabled {
      let solid = UIView(frame: frame)
      solid.backgroundColor = isDark
        ? UIColor(red: 0.06, green: 0.10, blue: 0.08, alpha: 1)
        : UIColor(red: 0.96, green: 0.99, blue: 0.97, alpha: 1)
      material = solid
    } else if #available(iOS 26.0, *) {
      material = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
    } else {
      material = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
    }
    super.init()
    material.frame = frame
    material.overrideUserInterfaceStyle = isDark ? .dark : .light
    material.isUserInteractionEnabled = false
    material.accessibilityElementsHidden = true
  }

  func view() -> UIView {
    material
  }
}
