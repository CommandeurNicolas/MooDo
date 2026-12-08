import SwiftUI

struct NewTaskAction {
    let canUseReturn: Bool
    let perform: () -> Void
}

private struct FocusNewTaskKey: FocusedValueKey {
    // The focus action callback
    typealias Value = NewTaskAction
}

extension FocusedValues {
    // Giving the action callback a readable name; allows \.focusNewTask
    var focusNewTask: NewTaskAction? {
        get { self[FocusNewTaskKey.self] }
        set { self[FocusNewTaskKey.self] = newValue }
    }
}

// Return shortcut
struct TaskFocusCommand: Commands {
    // Reads the action published by the active scene
    @FocusedValue(\.focusNewTask) private var focusNewTask
    
    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Task") {
                focusNewTask?.perform()
            }
            .keyboardShortcut("n", modifiers: .command)
            .disabled(focusNewTask == nil)
        }

        CommandGroup(after: .newItem) {
            Button("Focus new task") {
                // Execute the action
                focusNewTask?.perform()
            }
            // Reacts to return key
            .keyboardShortcut(.return, modifiers: [])
            .disabled(focusNewTask?.canUseReturn != true)
        }
    }
}
