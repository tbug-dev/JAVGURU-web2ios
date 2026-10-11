import UIKit
import LocalAuthentication

/// 启动 / 回到前台时的隐私锁：用面容、指纹或锁屏密码解锁。
final class AppLock {

    static let shared = AppLock()

    private init() { }

    func presentIfNeeded(in window: UIWindow?) {
        guard Settings.shared.lockEnabled else { return }
        guard let window = window, let root = window.rootViewController else { return }
        if root.presentedViewController is LockViewController { return }
        if root is LockViewController { return }

        let lock = LockViewController()
        lock.modalPresentationStyle = .fullScreen
        root.present(lock, animated: false, completion: nil)
    }
}

final class LockViewController: UIViewController {

    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let unlockButton = UIButton(type: .system)
    private var isAuthenticating = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.04, green: 0.05, blue: 0.07, alpha: 1.0)
        configureUI()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        authenticate()
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { return .lightContent }

    private func configureUI() {
        blurView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(blurView)

        iconView.image = UIImage(systemName: "lock.shield.fill")
        iconView.tintColor = UIColor(red: 1.0, green: 0.23, blue: 0.36, alpha: 1.0)
        iconView.contentMode = .scaleAspectFit

        titleLabel.text = "已锁定"
        titleLabel.font = UIFont.systemFont(ofSize: 22, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center

        subtitleLabel.text = "解锁后继续浏览"
        subtitleLabel.font = UIFont.systemFont(ofSize: 14)
        subtitleLabel.textColor = UIColor.white.withAlphaComponent(0.6)
        subtitleLabel.textAlignment = .center

        unlockButton.setTitle("解锁", for: .normal)
        unlockButton.titleLabel?.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        unlockButton.setTitleColor(.white, for: .normal)
        unlockButton.backgroundColor = UIColor(red: 1.0, green: 0.23, blue: 0.36, alpha: 1.0)
        unlockButton.layer.cornerRadius = 24
        unlockButton.addTarget(self, action: #selector(authenticate), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [iconView, titleLabel, subtitleLabel, unlockButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 14
        stack.setCustomSpacing(28, after: subtitleLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            blurView.topAnchor.constraint(equalTo: view.topAnchor),
            blurView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            blurView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 40),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -40),

            iconView.widthAnchor.constraint(equalToConstant: 64),
            iconView.heightAnchor.constraint(equalToConstant: 64),
            unlockButton.widthAnchor.constraint(equalToConstant: 180),
            unlockButton.heightAnchor.constraint(equalToConstant: 48)
        ])
    }

    @objc func authenticate() {
        guard !isAuthenticating else { return }
        isAuthenticating = true

        let context = LAContext()
        context.localizedFallbackTitle = "使用密码解锁"
        context.localizedCancelTitle = "取消"

        var error: NSError?
        let policy = LAPolicy.deviceOwnerAuthentication

        guard context.canEvaluatePolicy(policy, error: &error) else {
            // 设备没有设置密码 / 生物识别：直接放行，避免把自己锁在外面。
            isAuthenticating = false
            finish()
            return
        }

        context.evaluatePolicy(policy, localizedReason: "解锁 JavGuru") { success, _ in
            DispatchQueue.main.async {
                self.isAuthenticating = false
                if success {
                    self.finish()
                } else {
                    self.subtitleLabel.text = "解锁失败，点下面重试"
                    self.unlockButton.setTitle("重试", for: .normal)
                }
            }
        }
    }

    private func finish() {
        dismiss(animated: false, completion: nil)
    }
}
