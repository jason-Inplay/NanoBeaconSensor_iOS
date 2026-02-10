import SwiftUI
import UIKit

struct FullScreenRootView<Content: View>: UIViewControllerRepresentable {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    func makeUIViewController(context: Context) -> UIViewController {
        FullScreenHostingController(rootView: content)
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        guard let hosting = uiViewController as? FullScreenHostingController<Content> else { return }
        hosting.rootView = content
    }
}

final class FullScreenHostingController<Content: View>: UIHostingController<Content> {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(AppStyle.background)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Ensure the hosting view always fills the window bounds.
        if let windowBounds = view.window?.bounds {
            view.frame = windowBounds
        } else {
            view.frame = UIScreen.main.bounds
        }
    }
}
