import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene,
               willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let webViewController = WebViewController()
        let navigationController = UINavigationController(rootViewController: webViewController)
        navigationController.setToolbarHidden(false, animated: false)

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = navigationController
        window.makeKeyAndVisible()
        self.window = window

        AppLock.shared.presentIfNeeded(in: window)
    }

    func sceneWillResignActive(_ scene: UIScene) {
        AppLock.shared.presentIfNeeded(in: window)
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        AppLock.shared.presentIfNeeded(in: window)
    }
}
