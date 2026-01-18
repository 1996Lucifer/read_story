import UIKit
import Flutter

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    let controller = window?.rootViewController as! FlutterViewController

    let eventChannel = FlutterEventChannel(
      name: "read_along/events",
      binaryMessenger: controller.binaryMessenger
    )

    let methodChannel = FlutterMethodChannel(
      name: "read_along/methods",
      binaryMessenger: controller.binaryMessenger
    )

    let asr = StreamingASR()

    eventChannel.setStreamHandler(asr)
    methodChannel.setMethodCallHandler(asr.handle)

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}