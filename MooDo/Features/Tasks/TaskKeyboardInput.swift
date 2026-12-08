import AppKit
import SwiftUI

struct TaskKeyPress {
    let key: KeyEquivalent
    let modifiers: EventModifiers
    let isRepeat: Bool
}

/// Keeps list shortcuts available when AppKit clears the responder after an inline edit.
/// The monitor only receives events inside this app and only handles its own key window.
struct TaskKeyboardInput: NSViewRepresentable {
    let areTaskShortcutsDisabled: Bool
    let onKeyPress: (TaskKeyPress) -> KeyPress.Result

    func makeCoordinator() -> Coordinator {
        Coordinator(areTaskShortcutsDisabled: areTaskShortcutsDisabled, onKeyPress: onKeyPress)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        context.coordinator.install(in: view)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.areTaskShortcutsDisabled = areTaskShortcutsDisabled
        context.coordinator.onKeyPress = onKeyPress
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.stop()
    }

    final class Coordinator {
        var areTaskShortcutsDisabled: Bool
        var onKeyPress: (TaskKeyPress) -> KeyPress.Result
        private var monitor: Any?
        private var menuObservers: [NSObjectProtocol] = []
        private var menuTrackingDepth = 0

        init(areTaskShortcutsDisabled: Bool, onKeyPress: @escaping (TaskKeyPress) -> KeyPress.Result) {
            self.areTaskShortcutsDisabled = areTaskShortcutsDisabled
            self.onKeyPress = onKeyPress
        }

        func install(in view: NSView) {
            // Menu navigation keeps its standard arrow, Space, and Escape behavior.
            for (name, offset) in [(NSMenu.didBeginTrackingNotification, 1), (NSMenu.didEndTrackingNotification, -1)] {
                menuObservers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        self.menuTrackingDepth = max(0, self.menuTrackingDepth + offset)
                    }
                })
            }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak view] event in
                guard
                    // Avoid acting after removal or before attachment
                    let self, let window = view?.window,
                    // Preserve menu interaction
                    self.menuTrackingDepth == 0,
                    // Restrict handling to the window receiving keyboard input
                    window.isKeyWindow,
                    // Avoid another window’s events
                    (event.window ?? NSApp.keyWindow) === window,
                    // Preserve dialog interaction
                    NSApp.modalWindow == nil,
                    window.attachedSheet == nil,
                    // Preserve typing, editing, and save-error interaction
                    !self.areTaskShortcutsDisabled,
                    // Ensure there is a usable key value
                    let character = event.charactersIgnoringModifiers?.lowercased().first
                else { return event }

                // Preserve standalone text views; text fields are protected by areTaskShortcutsDisabled.
                if let editor = window.firstResponder as? NSTextView, !editor.isFieldEditor {
                    return event
                }

                var modifiers: EventModifiers = []
                if event.modifierFlags.contains(.command) { modifiers.insert(.command) }
                if event.modifierFlags.contains(.control) { modifiers.insert(.control) }
                if event.modifierFlags.contains(.option) { modifiers.insert(.option) }
                if event.modifierFlags.contains(.shift) { modifiers.insert(.shift) }

                let press = TaskKeyPress(
                    key: KeyEquivalent(character),
                    modifiers: modifiers,
                    isRepeat: event.isARepeat
                )
                switch self.onKeyPress(press) {
                case .handled: return nil
                case .ignored: return event
                @unknown default: return event
                }
            }
        }

        func stop() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
            menuObservers.forEach { NotificationCenter.default.removeObserver($0) }
            menuObservers.removeAll()
        }
    }
}
