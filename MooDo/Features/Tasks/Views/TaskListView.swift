import SwiftUI
import SwiftData

struct TaskListView: View {
    @Environment(\.modelContext) private var modelContext
    
    // Items list
    @Query private var tasks: [Task]
    private var sortedTasks: [Task] {
        tasks.sorted { first, second in
            if first.isCompleted != second.isCompleted {
                return !first.isCompleted
            }
            
            return first.sortOrder < second.sortOrder
        }
    }
    
    // Keyboard focus
    @FocusState private var focusedField: TaskFocusField?
    
    // New task
    private let minListRowHeight: CGFloat = 48
    @State private var newTaskTitle: String = ""

    private var newTaskAction: NewTaskAction? {
        guard !isShowingSaveError else { return nil }
        return NewTaskAction(
            canUseReturn: editTaskId == nil && (focusedField == nil || focusedField == .taskList)
        ) {
            // Update task if in edit mode
            if let task = tasks.first(where: { $0.persistentModelID == editTaskId }) {
                updateTaskTitle(task)
                // Prevent new task text field focus if update error
                guard editTaskId == nil else { return }
            }
            // Then focus new task field
            focusField(.newTask)
        }
    }
    
    // Save error handling
    @State private var isShowingSaveError: Bool = false
    @State private var saveErrorMessage: String = ""
    
    // Hover and selection
    @State private var hoveredTaskId: PersistentIdentifier?
    @State private var selectedTaskId: PersistentIdentifier?
    
    // Edit task
    @State private var editTaskId: PersistentIdentifier?
    @State private var editTaskTitle: String = ""
    @State private var editTaskToRefocus: PersistentIdentifier?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                // Tagline & title
                VStack(alignment: .leading, spacing: 5) {
                    // Tagline
                    Text("A little less to do".uppercased())
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(1.7)
                        .foregroundStyle(.pastureMuted)
                    
                    // Title
                    Text("MooDo\(Text(".").foregroundStyle(.pastureGreen))")
                        .font(.system(size: 44, weight: .semibold))
                        .tracking(-2.3)
                        .foregroundStyle(.pastureText)
                }
                
                // Some space
                Spacer()

                // Logo
                Image("CowHead")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 84, height: 79)
                    .accessibilityHidden(true)
            }
            .padding(EdgeInsets(top: 4, leading: 4, bottom: 31, trailing: 4))
            
            // List count
            HStack {
                Text("My list")
                    .font(.system(size: 14, weight: .semibold))
                Spacer() // Some space
                
                // Not completed tasks count
                Text("\(tasks.filter { !$0.isCompleted }.count) left")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(.pastureMuted)
            }
            .padding(.bottom, 8)
            
            // Items list
            GeometryReader { geometry in
                ScrollViewReader { proxy in
                    ReorderableTaskList(
                        tasks: sortedTasks,
                        isEnabled: editTaskId == nil && !isShowingSaveError,
                        editingTaskID: editTaskId,
                        hoveredTaskID: $hoveredTaskId,
                        selectedTaskID: $selectedTaskId,
                        focusedField: $focusedField,
                        onMove: moveTask,
                        onKeyPress: handleTaskKeyPress,
                        onCancel: cancelEditingOrClearSelection
                    ) { task in
                        TaskRowView(
                            task: task,
                            isSelected: selectedTaskId == task.persistentModelID,
                            editTaskId: $editTaskId,
                            editTaskTitle: $editTaskTitle,
                            hoveredTaskId: $hoveredTaskId,
                            focusedField: $focusedField,
                            onSave: { updateTaskTitle(task) },
                            onEdit: { editTask(task) },
                            onCancel: cancelEditingOrClearSelection,
                            onDelete: { deleteItem(task) },
                            onToggleCompletion: { toggleCompletion(task) }
                        )
                    }
                    // Keep the grip in the margin and the checkbox aligned with "My list".
                    .padding(.leading, -(TaskRowView.dragHandleGutterWidth + TaskRowView.selectionLeadingInset))
                    .padding(.trailing, -TaskRowView.selectionTrailingInset)
                    .onChange(of: tasks.count) { previousCount, newCount in
                        guard newCount > previousCount,
                              let newTask = sortedTasks.last(where: {
                                  !$0.isCompleted
                              })
                        else { return }
                        
                        // Scroll to new task + bottom margin showing the completed task below
                        let peekHeight = minListRowHeight / 2
                        let listHeight = geometry.size.height
                        let hasCompletedTasks = tasks.contains {
                            $0.isCompleted
                        }
                        
                        // Bottom of new task
                        var anchor = UnitPoint.bottom
                        
                        // Update anchor to half of first completed task height
                        if hasCompletedTasks, listHeight > minListRowHeight + peekHeight {
                            anchor = UnitPoint(
                                x: 0.5,
                                y: 1 - peekHeight / (listHeight - minListRowHeight)
                            )
                        }
                        
                        // Scroll to new task
                        withAnimation {
                            proxy.scrollTo(
                                newTask.persistentModelID,
                                anchor: anchor
                            )
                        }
                    }
                }
            }
            

            // New task text field
            HStack(spacing: 10) {
                // Leading plus icon
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .regular))
                    .frame(width: 17, height: 17)
                    .foregroundStyle(.pastureGreen)
                    .accessibilityHidden(true)
                
                // Text field
                TextField(
                    "new_item_placeholder",
                    text: $newTaskTitle,
                    prompt: Text("What needs doing?")
                        .font(.system(size: 14))
                        .foregroundStyle(.pastureMuted)
                )
                .textFieldStyle(.plain)
                .accessibilityIdentifier("new-task-field")
                .foregroundStyle(.pastureText)
                .focused(
                    $focusedField,
                    equals: .newTask
                )
                // Submit new task
                .onSubmit {
                    onSubmit()
                }
                .onExitCommand {
                    focusTaskList()
                }
                
                // Trailing return icon
                Button {
                    onSubmit()
                } label: {
                    Image(systemName: "return")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.pastureMuted)
                        .frame(width: 28, height: 28)
                        .background(
                            .pastureBackground,
                            in: RoundedRectangle(cornerRadius: 5)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 5)
                                .strokeBorder(.pastureBorder, lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add task")
            }
            .padding(EdgeInsets(top: 8, leading: 13, bottom: 8, trailing: 10))
            .background(
                .pastureField,
                in: RoundedRectangle(cornerRadius: 9)
            )
            // Normal border, always visible
            .overlay {
                RoundedRectangle(cornerRadius: 9)
                    .strokeBorder(.pastureBorder, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            // Outer focus ring
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .strokeBorder(.pastureGreen, lineWidth: 2)
                    .padding(-4)
                    .opacity(focusedField == .newTask ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .padding(.top, 24) // Margin between list and textfield
            
            // Footer
            HStack(spacing: 7) {
                Circle()
                    .fill(.pastureGreen)
                    .opacity(0.7)
                    .frame(width: 5, height: 5)
                    .accessibilityHidden(true)

                Text("One thing at a time.")
                    .font(.system(size: 11))
                    .foregroundStyle(.pastureMuted)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 22) // Margin between text field and footer
        }
        .padding(EdgeInsets(top: 30, leading: 30, bottom: 21, trailing: 30))
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .topLeading
        )
        .font(.system(size: 14)) // Default text size
        .foregroundStyle(.pastureText)
        .background(.pastureBackground)
        // Focus
        .onAppear { focusTaskList() }
        .focusedSceneValue(\.focusNewTask, newTaskAction)
        // Save error dialog
        .alert(
            "Couldn't save your changes",
            isPresented: $isShowingSaveError,
            actions: {
                Button("OK", role: .cancel) {}
            },
            message: {
                Text("Your latest changes haven't been saved.\n\n\(saveErrorMessage)")
            }
        )
        .onChange(of: isShowingSaveError) { _, isPresented in
            // Refocus edit textfield after alert is dismissed
            guard !isPresented else { return }
            
            let taskID = editTaskToRefocus
            editTaskToRefocus = nil
            
            guard let taskID,
                  editTaskId == taskID
            else { return }
            
            focusField(.editTask(taskID))
        }
    }

    private func focusField(_ field: TaskFocusField) {
        // Let the key/menu event and any inserted editor finish updating the focus tree.
        DispatchQueue.main.async {
            focusedField = field
        }
    }

    private func focusTaskList() {
        focusField(.taskList)
    }

    private func handleTaskKeyPress(_ press: TaskKeyPress) -> KeyPress.Result {
        // This handler is scoped to the list. Escape can clear SwiftUI's focus value
        // while the native responder still sends keys here; an active editor takes priority.
        // Ignore layout-related flags (such as Caps Lock and the arrow keys' numeric-pad flag).
        guard !isShowingSaveError, focusedField != .newTask else { return .ignored }
        
        // Pressed modifiers
        let modifiers = press.modifiers.intersection([.command, .control, .option, .shift])
        
        // Handle escape
        if press.key == .escape, modifiers.isEmpty {
            cancelEditingOrClearSelection()
            return .handled
        }
        
        // Skip if is editing
        guard editTaskId == nil else { return .ignored }
        
        // Handle moving task
        if press.key == .upArrow || press.key == .downArrow {
            let direction = press.key == .upArrow ? -1 : 1
            if modifiers == .option {
                moveSelectedTask(by: direction)
            } else if modifiers.isEmpty {
                selectTask(by: direction)
            } else {
                return .ignored
            }
            return .handled
        }

        // Skip if have modifiers, following actions don't allow modifiers
        guard modifiers.isEmpty else { return .ignored }
        
        // Handle task completion, edition and deletion
        switch press.key {
        // Accept the named delete keys and the ASCII DEL representation.
        case .space, "e", .delete, .deleteForward, "\u{7f}":
            // Consume repeats without performing another destructive action or toggle.
            guard !press.isRepeat,
                  let task = sortedTasks.first(where: { $0.persistentModelID == selectedTaskId })
            else { return .handled }

            switch press.key {
            case .space: toggleCompletion(task)
            case "e": editTask(task)
            default: deleteItem(task)
            }
            return .handled
        default:
            return .ignored
        }
    }

    private func selectTask(by direction: Int) {
        let ordered = sortedTasks
        guard !ordered.isEmpty else { return }
        if let index = ordered.firstIndex(where: { $0.persistentModelID == selectedTaskId }) {
            let next = min(ordered.count - 1, max(0, index + direction))
            selectedTaskId = ordered[next].persistentModelID
        } else {
            selectedTaskId = (direction > 0 ? ordered.first : ordered.last)?.persistentModelID
        }
    }

    private func moveSelectedTask(by direction: Int) {
        let ordered = sortedTasks
        guard let source = ordered.firstIndex(where: { $0.persistentModelID == selectedTaskId }),
              ordered.indices.contains(source + direction),
              ordered[source].isCompleted == ordered[source + direction].isCompleted
        else { return }
        
        moveTask(
            source: IndexSet(integer: source),
            // +2 when moving down because it will be inserted before the given index
            destination: direction < 0 ? source - 1 : source + 2
        )
    }

    private func editTask(_ task: Task) {
        guard editTaskId == nil, !isShowingSaveError else { return }
        selectedTaskId = task.persistentModelID
        editTaskTitle = task.title
        editTaskId = task.persistentModelID
    }

    private func toggleCompletion(_ task: Task) {
        guard editTaskId == nil, !isShowingSaveError else { return }
        selectedTaskId = task.persistentModelID
        focusTaskList()
        task.isCompleted.toggle()
        if !saveChanges() {
            task.isCompleted.toggle()
        }
    }
    
    private func getHighestSortOrder() -> Int {
        tasks.map(\.sortOrder).max() ?? -1
    }
    
    private func onSubmit() {
        let title = newTaskTitle
            .trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Prevent empty new task
        guard !title.isEmpty else { return }
        
        let newTask = Task(
            title: title,
            position: getHighestSortOrder() + 1
        )
        
        withAnimation {
            modelContext.insert(newTask)
        }
        
        // Try saving
        if saveChanges() {
            newTaskTitle = ""
        } else {
            withAnimation {
                modelContext.delete(newTask)
            }
        }
    }

    private func resetEditTextField() {
        focusedField = nil
        editTaskId = nil
        editTaskTitle = ""
        focusTaskList()
    }

    private func cancelEditingOrClearSelection() {
        if editTaskId != nil {
            resetEditTextField()
        } else {
            selectedTaskId = nil
            focusTaskList()
        }
    }
    
    private func updateTaskTitle(_ task: Task) {
        let title = editTaskTitle
            .trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Prevent new task with empty title
        guard !title.isEmpty else { return }
        
        // Save previous title for restoration if saving fails
        let previousTitle = task.title
        
        // Edits model in memory
        task.title = title
        
        // Try saving
        if saveChanges() {
            resetEditTextField()
        } else {
            // Restore previous title in memory
            task.title = previousTitle
            // Refocus edit textfield after alert is dismissed
            editTaskToRefocus = task.persistentModelID
        }
    }

    private func deleteItem(_ task: Task) {
        let taskID = task.persistentModelID
        let remaining = sortedTasks.filter { $0.persistentModelID != taskID }
        let index = sortedTasks.firstIndex(where: { $0.persistentModelID == taskID }) ?? 0
        let nextID = remaining.isEmpty ? nil : remaining[min(index, remaining.count - 1)].persistentModelID

        withAnimation {
            modelContext.delete(task)
        }
        if saveChanges() {
            if selectedTaskId == taskID {
                selectedTaskId = nextID
            }
            if editTaskId == taskID {
                resetEditTextField()
            }
            if editTaskId == nil {
                focusTaskList()
            }
        } else {
            modelContext.rollback()
        }
    }

    private func moveTask(source: IndexSet, destination: Int) {
        guard editTaskId == nil,
              let firstIndex = source.first
        else { return }
        
        let original = sortedTasks
        let isCompleted = original[firstIndex].isCompleted
        let boundary = original.firstIndex(where: {
            $0.isCompleted
        }) ?? original.count
        
        let allowedDestination = isCompleted
            ? boundary...original.count
            : 0...boundary
        
        // Only move tasks within the same completion group
        guard allowedDestination.contains(destination),
              source.allSatisfy({
                  original[$0].isCompleted == isCompleted
              })
        else { return }
        
        var reordered = original
        reordered.move(fromOffsets: source, toOffset: destination)
        
        let groupBefore = original.filter {
            $0.isCompleted == isCompleted
        }
        let groupAfter = reordered.filter {
            $0.isCompleted == isCompleted
        }
        let previousOrders = groupBefore.map(\.sortOrder)
        
        // Reuse this group's positions; leave the other group untouched
        for (task, position) in zip(groupAfter, previousOrders) {
            task.sortOrder = position
        }
        
        if !saveChanges() {
            for (task, position) in zip(groupBefore, previousOrders) {
                task.sortOrder = position
            }
        }
    }
    
    @discardableResult
    private func saveChanges() -> Bool {
        guard modelContext.hasChanges else { return true }
        
        do {
            try modelContext.save()
            return true
        } catch {
            saveErrorMessage = error.localizedDescription
            isShowingSaveError = true
            return false
        }
    }
}

#Preview {
    TaskListView()
        .modelContainer(for: Task.self, inMemory: true)
}
