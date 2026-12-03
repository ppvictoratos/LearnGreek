import SwiftUI
import Translation
import UIKit

/// Observable state shared between the Objective-C caller and the hidden SwiftUI host.
@available(iOS 18.0, *)
final class LGTranslationModel: ObservableObject {
    @Published var configuration: TranslationSession.Configuration?
    var text = ""
    var completion: ((String?, Error?) -> Void)?
}

/// Apple's Translation framework only hands out a session through SwiftUI's
/// `.translationTask`, so this invisible view exists purely to receive it.
@available(iOS 18.0, *)
private struct LGTranslationHost: View {
    @ObservedObject var model: LGTranslationModel

    var body: some View {
        Color.clear
            .translationTask(model.configuration) { session in
                let text = model.text
                do {
                    let response = try await session.translate(text)
                    await MainActor.run {
                        model.completion?(response.targetText, nil)
                        model.completion = nil
                    }
                } catch {
                    await MainActor.run {
                        model.completion?(nil, error)
                        model.completion = nil
                    }
                }
            }
    }
}

/// On-device English to Greek translation for Objective-C callers.
/// Attach it to a visible view controller first; the system may need to show
/// its one-time Greek language download prompt from that screen.
@available(iOS 18.0, *)
@objc(LGAppleTranslator)
public final class LGAppleTranslator: NSObject {
    private let model = LGTranslationModel()
    private var host: UIHostingController<LGTranslationHost>?

    @objc(attachToViewController:)
    public func attach(to parent: UIViewController) {
        guard host == nil else { return }
        let controller = UIHostingController(rootView: LGTranslationHost(model: model))
        controller.view.backgroundColor = .clear
        controller.view.isUserInteractionEnabled = false
        controller.view.translatesAutoresizingMaskIntoConstraints = false
        parent.addChild(controller)
        parent.view.addSubview(controller.view)
        NSLayoutConstraint.activate([
            controller.view.widthAnchor.constraint(equalToConstant: 1),
            controller.view.heightAnchor.constraint(equalToConstant: 1),
            controller.view.leadingAnchor.constraint(equalTo: parent.view.leadingAnchor),
            controller.view.bottomAnchor.constraint(equalTo: parent.view.bottomAnchor),
        ])
        controller.didMove(toParent: parent)
        host = controller
    }

    @objc(translatePhrase:completion:)
    public func translate(_ phrase: String, completion: @escaping (String?, Error?) -> Void) {
        model.text = phrase
        model.completion = completion
        if model.configuration == nil {
            model.configuration = TranslationSession.Configuration(
                source: Locale.Language(identifier: "en"),
                target: Locale.Language(identifier: "el"))
        } else {
            model.configuration?.invalidate()
        }
    }
}
