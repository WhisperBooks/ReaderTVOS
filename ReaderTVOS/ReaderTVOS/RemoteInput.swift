// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI
import UIKit

/// The remote's buttons as the page wants them: UIKit's presses (SwiftUI's
/// onMoveCommand gives one event a press, nothing while a button is held).
/// A held Up or Down repeats - after 0.35 s, every 0.12 s - so holding it
/// keeps scrolling (owner 18:34: "I'd expect holding Down would continue
/// to scroll"). Left / Right, Select, Back (Menu) and Play / Pause come
/// once a press. The view takes the remote's focus itself: nothing else on
/// the page may be focusable.
struct RemoteInput: UIViewRepresentable {
    /// Told of each press (and each repeat of a held Up / Down).
    let onPress: (UIPress.PressType) -> Void

    /// The view that takes the presses.
    /// - Parameter context: SwiftUI's.
    /// - Returns: the view.
    func makeUIView(context: Context) -> PressView {
        let view = PressView()
        view.onPress = onPress
        return view
    }

    /// The handler again (the page's closure may have changed).
    /// - Parameters:
    ///   - uiView: the view.
    ///   - context: SwiftUI's.
    func updateUIView(_ uiView: PressView, context: Context) {
        uiView.onPress = onPress
    }

    /// The view goes: no repeat left running.
    /// - Parameters:
    ///   - uiView: the view.
    ///   - coordinator: none.
    static func dismantleUIView(_ uiView: PressView, coordinator: ()) {
        uiView.stopRepeat()
    }
}

/// A focusable view that hands on the remote's presses.
final class PressView: UIView {
    /// Told of each press.
    var onPress: ((UIPress.PressType) -> Void)?
    /// Repeats a held Up / Down.
    private var repeatTimer: Timer?
    /// The button being repeated.
    private var held: UIPress.PressType?

    /// How long a button is held before it repeats, seconds.
    private static let repeatDelay: TimeInterval = 0.35
    /// How often it repeats then, seconds.
    private static let repeatEvery: TimeInterval = 0.12

    /// It takes the focus (the page's only focusable view).
    override var canBecomeFocused: Bool { true }

    /// In the window: asks for the focus.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else {
            stopRepeat()
            return
        }
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self, let root = self.window?.rootViewController else { return }
                root.setNeedsFocusUpdate()
                root.updateFocusIfNeeded()
                debugLog("remote: the page " + (self.isFocused ? "has the focus" : "did NOT get the focus"))
            }
        }
    }

    /// Buttons pressed: the page's are handed on (Up / Down start
    /// repeating), the others go on as usual.
    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var others: Set<UIPress> = []
        for press in presses {
            switch press.type {
            case .upArrow, .downArrow:
                onPress?(press.type)
                startRepeat(press.type)
            case .leftArrow, .rightArrow, .select, .menu, .playPause:
                onPress?(press.type)
            default:
                others.insert(press)
            }
        }
        if !others.isEmpty {
            super.pressesBegan(others, with: event)
        }
    }

    /// Buttons let go: a repeat stops.
    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        endPresses(presses, with: event, cancelled: false)
    }

    /// Presses cancelled (the focus went): a repeat stops.
    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        endPresses(presses, with: event, cancelled: true)
    }

    /// Stops repeating.
    func stopRepeat() {
        repeatTimer?.invalidate()
        repeatTimer = nil
        held = nil
    }

    /// A held button's repeat begins after the delay.
    /// - Parameter type: Up or Down.
    private func startRepeat(_ type: UIPress.PressType) {
        stopRepeat()
        held = type
        repeatTimer = Timer.scheduledTimer(withTimeInterval: PressView.repeatDelay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.held == type else { return }
                self.repeatTimer = Timer.scheduledTimer(withTimeInterval: PressView.repeatEvery,
                                                        repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated {
                        guard let self, let held = self.held else { return }
                        self.onPress?(held)
                    }
                }
            }
        }
    }

    /// Presses ended or cancelled: the held one stops repeating; the
    /// others go on as usual.
    /// - Parameters:
    ///   - presses: the presses.
    ///   - event: UIKit's.
    ///   - cancelled: cancelled rather than let go.
    private func endPresses(_ presses: Set<UIPress>, with event: UIPressesEvent?, cancelled: Bool) {
        var others: Set<UIPress> = []
        for press in presses {
            switch press.type {
            case .upArrow, .downArrow, .leftArrow, .rightArrow, .select, .menu, .playPause:
                if press.type == held {
                    stopRepeat()
                }
            default:
                others.insert(press)
            }
        }
        if !others.isEmpty {
            if cancelled {
                super.pressesCancelled(others, with: event)
            } else {
                super.pressesEnded(others, with: event)
            }
        }
    }
}
