import SwiftData

enum TaskFocusField: Hashable {
    case taskList
    case newTask
    case editTask(PersistentIdentifier)
}
