import CoreLocation
import Flutter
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
  }
}
