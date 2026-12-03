import Flutter
import SquareMobilePaymentsSDK
import UIKit

// PRODUCTION application ID for "CCD Raffle Mobile App" (switched 2026-12-03, Eric approved).
// Must match the server: wp-config CCD_SQUARE_ENV=production. Sandbox ID is in docs/credentials.local.md.
private let squareApplicationId = "sq0idp-QCJY5KtC2kTdkdzkjfXmPQ"

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    MobilePaymentsSDK.initialize(squareApplicationID: squareApplicationId)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
