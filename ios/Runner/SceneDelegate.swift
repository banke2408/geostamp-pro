import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  private var curtain: UIView?

  override init() {
    super.init()
    NotificationCenter.default.addObserver(self, selector: #selector(cover(_:)),
      name: UIScene.willDeactivateNotification, object: nil)
    NotificationCenter.default.addObserver(self, selector: #selector(reveal(_:)),
      name: UIScene.didActivateNotification, object: nil)
  }

  @objc private func cover(_ event: Notification) {
    guard let scene = event.object as? UIWindowScene, scene.delegate === self,
          let window = scene.windows.first(where: { $0.isKeyWindow }) else { return }
    let shield = UIView(frame: window.bounds)
    shield.backgroundColor = .black
    shield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    curtain?.removeFromSuperview()
    window.addSubview(shield)
    curtain = shield
  }

  @objc private func reveal(_ event: Notification) {
    guard let scene = event.object as? UIWindowScene, scene.delegate === self else { return }
    curtain?.removeFromSuperview()
    curtain = nil
  }
}
