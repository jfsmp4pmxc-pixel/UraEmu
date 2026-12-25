import SwiftUI
import UIKit

/// Hiển thị framebuffer của VM + nhận phím (mềm và cứng).
struct FramebufferView: UIViewRepresentable {
    var frame: CGImage?
    var integerScaling: Bool
    var keyboardVisible: Bool
    var onKey: (UInt8, Bool) -> Void

    func makeUIView(context: Context) -> DisplayView {
        let v = DisplayView()
        v.onKey = onKey
        return v
    }

    func updateUIView(_ view: DisplayView, context: Context) {
        view.onKey = onKey
        view.setFrame(frame, integerScaling: integerScaling)
        if keyboardVisible {
            if !view.isFirstResponder { _ = view.becomeFirstResponder() }
        } else if view.isFirstResponder {
            _ = view.resignFirstResponder()
        }
    }
}

final class DisplayView: UIView, UIKeyInput {
    var onKey: ((UInt8, Bool) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        layer.contentsGravity = .resizeAspect
        isMultipleTouchEnabled = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setFrame(_ image: CGImage?, integerScaling: Bool) {
        layer.contents = image
        layer.magnificationFilter = integerScaling ? .nearest : .linear
    }

    // MARK: UIKeyInput (bàn phím mềm)

    override var canBecomeFirstResponder: Bool { true }
    var hasText: Bool { true }

    func insertText(_ text: String) {
        for ch in text {
            guard let (code, needShift) = Scancodes.code(for: ch) else { continue }
            if needShift { onKey?(Scancodes.shift, true) }
            onKey?(code, true)
            onKey?(code, false)
            if needShift { onKey?(Scancodes.shift, false) }
        }
    }

    func deleteBackward() {
        onKey?(Scancodes.backspace, true)
        onKey?(Scancodes.backspace, false)
    }

    var autocorrectionType: UITextAutocorrectionType { get { .no } set {} }
    var autocapitalizationType: UITextAutocapitalizationType { get { .none } set {} }
    var spellCheckingType: UITextSpellCheckingType { get { .no } set {} }
    var smartQuotesType: UITextSmartQuotesType { get { .no } set {} }
    var smartDashesType: UITextSmartDashesType { get { .no } set {} }
    var keyboardType: UIKeyboardType { get { .asciiCapable } set {} }

    // MARK: Bàn phím cứng

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        forward(presses, pressed: true, fallback: { super.pressesBegan(presses, with: event) })
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        forward(presses, pressed: false, fallback: { super.pressesEnded(presses, with: event) })
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        forward(presses, pressed: false, fallback: { super.pressesCancelled(presses, with: event) })
    }

    private func forward(_ presses: Set<UIPress>, pressed: Bool, fallback: () -> Void) {
        var handled = false
        for press in presses {
            guard let key = press.key,
                  let code = Scancodes.code(forHID: key.keyCode) else { continue }
            onKey?(code, pressed)
            handled = true
        }
        if !handled { fallback() }
    }
}
