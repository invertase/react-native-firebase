import UIKit
import React
import React_RCTAppDelegate
import ReactAppDependencyProvider

@objc(SceneDelegate)
class SceneDelegate: ReactNativeDelegate, UIWindowSceneDelegate {
  var window: UIWindow?

  private var reactNativeFactory: RCTReactNativeFactory?
  private var keyWindowObserver: NSObjectProtocol?
  private var keyWindowReported = false
  private var sceneActiveReported = false

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    guard let windowScene = scene as? UIWindowScene else {
      return
    }

    dependencyProvider = RCTAppDependencyProvider()
    let factory = RCTReactNativeFactory(delegate: self)
    reactNativeFactory = factory

    let window = UIWindow(windowScene: windowScene)
    self.window = window
    (UIApplication.shared.delegate as? AppDelegate)?.window = window

    factory.startReactNative(
      withModuleName: "testrnbare",
      in: window,
      connectionOptions: connectionOptions
    )
  }

  func sceneDidBecomeActive(_ scene: UIScene) {
    guard let windowScene = scene as? UIWindowScene else {
      return
    }
    if !sceneActiveReported {
      sceneActiveReported = true
      rnfbWriteSmokeLine(
        "RNFB_SMOKE_SCENE_ACTIVE connectedScenes=\(UIApplication.shared.connectedScenes.count) "
          + "keyWindow=\(windowScene.keyWindow == nil ? 0 : 1)")
    }
    guard !keyWindowReported, keyWindowObserver == nil else {
      return
    }
    if windowScene.keyWindow != nil {
      reportKeyWindow(for: windowScene)
      return
    }
    keyWindowObserver = NotificationCenter.default.addObserver(
      forName: UIWindow.didBecomeKeyNotification,
      object: nil,
      queue: .main
    ) { [weak self, weak windowScene] notification in
      guard let self, let windowScene,
        (notification.object as? UIWindow)?.windowScene === windowScene
      else {
        return
      }
      if let observer = self.keyWindowObserver {
        NotificationCenter.default.removeObserver(observer)
        self.keyWindowObserver = nil
      }
      self.reportKeyWindow(for: windowScene)
    }
  }

  // The CI launch smoke reads these lines from tmp/rnfb-smoke-report.txt in the
  // app's data container instead of UIKit's own log lines, which the unified
  // log does not always keep.
  private func reportKeyWindow(for scene: UIScene) {
    guard !keyWindowReported else {
      return
    }
    keyWindowReported = true
    rnfbWriteSmokeLine(
      "RNFB_SMOKE_KEY_WINDOW connectedScenes=\(UIApplication.shared.connectedScenes.count) "
        + "sceneRole=\(scene.session.role.rawValue)")
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    RCTLinkingManager.scene(scene, openURLContexts: URLContexts)
  }

  func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    RCTLinkingManager.scene(scene, continue: userActivity)
  }
}

// Appends one line to tmp/rnfb-smoke-report.txt in the app's data container,
// which the CI launch smoke reads after launch.
func rnfbWriteSmokeLine(_ line: String) {
  let data = Data((line + "\n").utf8)
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(
    "rnfb-smoke-report.txt")
  if let handle = try? FileHandle(forWritingTo: url) {
    handle.seekToEndOfFile()
    handle.write(data)
    try? handle.close()
  } else {
    try? data.write(to: url)
  }
}

class ReactNativeDelegate: RCTDefaultReactNativeFactoryDelegate {
  override func sourceURL(for bridge: RCTBridge) -> URL? {
    self.bundleURL()
  }

  override func bundleURL() -> URL? {
#if DEBUG
    RCTBundleURLProvider.sharedSettings().jsBundleURL(forBundleRoot: "index")
#else
    Bundle.main.url(forResource: "main", withExtension: "jsbundle")
#endif
  }
}
