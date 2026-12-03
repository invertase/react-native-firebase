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
    guard let window, !keyWindowReported, keyWindowObserver == nil else {
      return
    }
    if window.isKeyWindow {
      reportKeyWindow(for: scene)
      return
    }
    keyWindowObserver = NotificationCenter.default.addObserver(
      forName: UIWindow.didBecomeKeyNotification,
      object: window,
      queue: .main
    ) { [weak self, weak scene] _ in
      guard let self, let scene else {
        return
      }
      if let observer = self.keyWindowObserver {
        NotificationCenter.default.removeObserver(observer)
        self.keyWindowObserver = nil
      }
      self.reportKeyWindow(for: scene)
    }
  }

  // The CI launch smoke (simctl launch --stderr) reads this line instead of
  // UIKit's own log lines, which the unified log does not always keep.
  private func reportKeyWindow(for scene: UIScene) {
    guard !keyWindowReported else {
      return
    }
    keyWindowReported = true
    let line =
      "RNFB_SMOKE_KEY_WINDOW connectedScenes=\(UIApplication.shared.connectedScenes.count) "
      + "sceneRole=\(scene.session.role.rawValue)\n"
    FileHandle.standardError.write(Data(line.utf8))
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    RCTLinkingManager.scene(scene, openURLContexts: URLContexts)
  }

  func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    RCTLinkingManager.scene(scene, continue: userActivity)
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
