import SwiftUI
import SwiftData

struct TaskRowView: View {
    // Grip width plus the gap before the checkbox.
    static let dragHandleSpacing: CGFloat = 8
    static let dragHandleGutterWidth: CGFloat = 14 + dragHandleSpacing
    static let selectionLeadingInset: CGFloat = 4
    static let selectionTrailingInset: CGFloat = 10

    @Bindable var task: Task
    let isSelected: Bool
    
    @Binding var editTaskId: PersistentIdentifier?
    @Binding var editTaskTitle: String
    @Binding var hoveredTaskId: PersistentIdentifier?
    
    var focusedField: FocusState<TaskFocusField?>.Binding
    
    let onSave: () -> Void
    let onEdit: () -> Void
    let onCancel: () -> Void
    let onDelete: () -> Void
    let onToggleCompletion: () -> Void
    
    private var isEditing: Bool {
        editTaskId == task.persistentModelID
    }
    
    private var showEditButton: Bool {
        isEditing || isSelected || hoveredTaskId == task.persistentModelID
    }

    private var isEditorFocused: Bool {
        focusedField.wrappedValue == .editTask(task.persistentModelID)
    }
    
    private var canSave: Bool {
        !editTaskTitle
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty
    }
    
    var body: some View {
        HStack(spacing: 8) {
            if isEditing {
                HStack(spacing: 8) {
                    Image(systemName: "pencil")
                        .font(.system(size: 17))
                        .frame(width: 17, height: 17)
                        .foregroundStyle(.pastureGreen)
                        .accessibilityHidden(true)

                    TextField(
                        "edit_task_placeholder",
                        text: $editTaskTitle,
                        prompt: Text("What needs doing?")
                            .foregroundStyle(.pastureMuted)
                    )
                    .font(.system(size: 14))
                    .textFieldStyle(.plain)
                    .accessibilityIdentifier("edit-task-field")
                    .foregroundStyle(.pastureText)
                    .focused(
                        focusedField,
                        equals: .editTask(task.persistentModelID)
                    )
                    .onAppear {
                        // A reopened editor needs a new focus request, even for the same task.
                        focusedField.wrappedValue = nil
                        DispatchQueue.main.async {
                            guard editTaskId == task.persistentModelID else { return }
                            focusedField.wrappedValue = .editTask(task.persistentModelID)
                        }
                    }
                    .onSubmit {
                        onSave()
                    }
                    .onKeyPress(.escape, phases: .down) { _ in
                        onCancel()
                        return .handled
                    }
                    .onExitCommand {
                        onCancel()
                    }
                }
                .padding(.horizontal, 10)
                .frame(minHeight: 36)
                .background(
                    .pastureField,
                    in: RoundedRectangle(cornerRadius: 9)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 9)
                        .strokeBorder(
                            isEditorFocused ? Color.pastureGreen : Color.pastureBorder,
                            lineWidth: isEditorFocused ? 2 : 1
                        )
                        .allowsHitTesting(false)
                }
            } else {
                // Complete task
                Toggle(isOn: Binding(
                    get: { task.isCompleted },
                    set: { _ in onToggleCompletion() }
                )) {
                    Text(task.title)
                        .font(.system(size: 14))
                        .foregroundStyle(
                            task.isCompleted ? .pastureMuted: .pastureText
                        )
                        .strikethrough(
                            task.isCompleted,
                            color: .pastureStrikethrough
                        )
                }
                .toggleStyle(PastureCheckboxStyle())
                .disabled(editTaskId != nil)
            }
            
            // Some space
            if !isEditing {
                Spacer()
            }
            
            // Edit / Save
            Button {
                if isEditing {
                    onSave()
                } else {
                    onEdit()
                }
            } label: {
                Label(
                    isEditing ? "Save changes" : "Edit \(task.title)",
                    systemImage: isEditing ? "checkmark" : "pencil"
                )
                .labelStyle(.iconOnly)
                .font(.system(size: isEditing ? 12 : 14, weight: .medium))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
                .background(
                    isEditing ? Color.pastureChecked : Color.clear,
                    in: RoundedRectangle(cornerRadius: 5)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(
                            isEditing ? Color.pastureGreen.opacity(0.25) : Color.clear,
                            lineWidth: 1
                        )
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(isEditing ? Color.pastureGreen : Color.pastureMuted)
            .opacity(showEditButton ? 1.0 : 0.0)
            .opacity(isEditing && !canSave ? 0.4 : 1)
            .allowsHitTesting(showEditButton)
            .disabled(isEditing ? !canSave : editTaskId != nil)
            .help(isEditing ? "Save changes" : "Edit task")
            
            // Delete / Cancel
            Button {
                if isEditing {
                    onCancel()
                } else {
                    onDelete()
                }
            } label: {
                Label(
                    isEditing ? "Cancel editing" : "Delete \(task.title)",
                    systemImage: isEditing ? "xmark" : "trash"
                )
                .labelStyle(.iconOnly)
                .font(.system(size: isEditing ? 12 : 15, weight: .regular))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
                .if(isEditing) {
                    $0.background(
                        .pastureBackground,
                        in: RoundedRectangle(cornerRadius: 5)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(.pastureBorder, lineWidth: 1)
                    }
                }
                
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .foregroundStyle(.pastureMuted)
            .help(isEditing ? "Cancel editing" : "Delete task")
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}
