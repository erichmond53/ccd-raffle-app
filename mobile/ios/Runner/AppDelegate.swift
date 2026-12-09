import CoreLocation
import Flutter
import ProximityReader
import SquareMobilePaymentsSDK
import UIKit

// PRODUCTION application ID for "CCD Raffle Mobile App" (switched 2026-12-03, Eric approved).
// Must match the server: wp-config CCD_SQUARE_ENV=production. Sandbox ID is in docs/credentials.local.md.
private let squareApplicationId = "sq0idp-QCJY5KtC2kTdkdzkjfXmPQ"

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  // Square refuses payments ("payment_location_permission_needed") until the app
  // has When-In-Use location access, and the SDK never asks for it itself.
  // Ask once at launch; iOS only shows the prompt while the status is undetermined.
  private let locationManager = CLLocationManager()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    MobilePaymentsSDK.initialize(squareApplicationID: squareApplicationId)
    if locationManager.authorizationStatus == .notDetermined {
      locationManager.requestWhenInUseAuthorization()
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // Apple's own Tap to Pay on iPhone merchant education
    // (ProximityReaderDiscovery, iOS 18+). Apple keeps the content current
    // and localized. Called from lib/core/tap_to_pay_service.dart.
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CcdTapToPay") else { return }
    let channel = FlutterMethodChannel(name: "ccd_raffle/tap_to_pay", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "showHowToTap" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard #available(iOS 18.0, *) else {
        result(false)
        return
      }
      Task { @MainActor in
        guard let presenter = Self.topViewController() else {
          result(false)
          return
        }
        do {
          let discovery = ProximityReaderDiscovery()
          let content = try await discovery.content(for: .payment(.howToTap))
          try await discovery.presentContent(content, from: presenter)
          result(true)
        } catch {
          result(false)
        }
      }
    }
  }

  @MainActor
  private static func topViewController() -> UIViewController? {
    let scene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
    var top = scene?.windows.first { $0.isKeyWindow }?.rootViewController
    while let presented = top?.presentedViewController { top = presented }
    return top
  }
}
