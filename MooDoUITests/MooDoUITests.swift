import XCTest

final class MooDoUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testReorderingFromGripPreservesCompletionGroups() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting"]
        app.launch()

        let input = app.textFields.firstMatch
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        for title in ["First task", "Second task", "Third task", "Completed task"] {
            input.click()
            input.typeText(title + "\n")
            XCTAssertTrue(app.checkBoxes[title].waitForExistence(timeout: 3))
        }
        app.checkBoxes["Completed task"].click()

        let first = app.checkBoxes["First task"]
        let second = app.checkBoxes["Second task"]
        let third = app.checkBoxes["Third task"]
        let completed = app.checkBoxes["Completed task"]
        let grip = first.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .withOffset(CGVector(dx: -15, dy: 0))
        let belowThird = third.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9))
        grip.press(forDuration: 0.1, thenDragTo: belowThird, withVelocity: .slow, thenHoldForDuration: 1)

        XCTAssertTrue(second.waitForExistence(timeout: 3))
        XCTAssertLessThan(second.frame.minY, third.frame.minY)
        XCTAssertLessThan(third.frame.minY, first.frame.minY)

        let completedGrip = completed.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .withOffset(CGVector(dx: -15, dy: 0))
        completedGrip.press(forDuration: 0.1, thenDragTo: second.coordinate(withNormalizedOffset: .zero))
        XCTAssertGreaterThan(completed.frame.minY, first.frame.minY)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Custom reorder result"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testKeyboardCompletionEditingAndDeletion() throws {
        let app = launchWithTasks(["First task", "Second task", "Third task"])
        app.pressShortcut(.downArrow, modifierFlags: [])
        app.pressShortcut(.upArrow, modifierFlags: []) // Stop at the first task.
        app.pressShortcut(.space, modifierFlags: [])

        let first = app.checkBoxes["First task"]
        let third = app.checkBoxes["Third task"]
        XCTAssertGreaterThan(first.frame.minY, third.frame.minY)

        // Selection follows the completed task to its new position.
        app.pressShortcut(.downArrow, modifierFlags: []) // Stop at the last task.
        app.pressShortcut("e", modifierFlags: [])
        let editor = app.textFields["edit-task-field"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        XCTAssertEqual(editor.value as? String, "First task")
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("Renamed task")
        app.pressShortcut(.return, modifierFlags: [])
        XCTAssertTrue(app.checkBoxes["Renamed task"].waitForExistence(timeout: 3))

        // Escape cancels an edit, then a second Escape clears selection.
        app.pressShortcut("e", modifierFlags: [])
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("Discard this")
        app.pressShortcut(.escape, modifierFlags: [])
        XCTAssertTrue(app.checkBoxes["Renamed task"].waitForExistence(timeout: 3))
        app.pressShortcut("e", modifierFlags: [])
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        XCTAssertEqual(editor.value as? String, "Renamed task")
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("Another discarded edit")
        app.pressShortcut(.escape, modifierFlags: [])
        XCTAssertTrue(app.checkBoxes["Renamed task"].waitForExistence(timeout: 3))
        app.pressShortcut(.escape, modifierFlags: [])
        app.pressShortcut(.delete, modifierFlags: [])
        XCTAssertEqual(app.checkBoxes.count, 3)

        // Up without a selection starts at the last task. Delete then selects its predecessor.
        app.pressShortcut(.upArrow, modifierFlags: [])
        app.pressShortcut(.delete, modifierFlags: [])
        XCTAssertTrue(app.checkBoxes["Renamed task"].waitForNonExistence(timeout: 3))
        app.pressShortcut(.forwardDelete, modifierFlags: [])
        XCTAssertTrue(third.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.checkBoxes["Second task"].exists)
    }

    @MainActor
    func testListShortcutsResumeAfterSavingAndCancellingEdits() throws {
        let app = launchWithTasks(["First task", "Second task", "Third task"])
        app.pressShortcut(.downArrow, modifierFlags: [])
        app.pressShortcut("e", modifierFlags: [])
        let editor = app.textFields["edit-task-field"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        app.pressShortcut("a", modifierFlags: .command)
        app.typeText("Renamed task")
        app.pressShortcut(.return, modifierFlags: [])
        XCTAssertTrue(app.checkBoxes["Renamed task"].waitForExistence(timeout: 3))

        // Navigate and complete without clicking to restore list focus after saving.
        app.pressShortcut(.downArrow, modifierFlags: [])
        app.pressShortcut(.space, modifierFlags: [])
        let second = app.checkBoxes["Second task"]
        let third = app.checkBoxes["Third task"]
        XCTAssertGreaterThan(second.frame.minY, third.frame.minY)

        // Cancel and reopen the same editor; typing must reach the new field instance.
        app.pressShortcut("e", modifierFlags: [])
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        app.pressShortcut("a", modifierFlags: .command)
        app.typeText("Discard this")
        app.pressShortcut(.escape, modifierFlags: [])
        XCTAssertTrue(second.waitForExistence(timeout: 3))
        app.pressShortcut("e", modifierFlags: [])
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        XCTAssertEqual(editor.value as? String, "Second task")
        app.pressShortcut("a", modifierFlags: .command)
        app.typeText("Discard this too")
        XCTAssertEqual(editor.value as? String, "Discard this too")
        app.pressShortcut(.escape, modifierFlags: [])
        XCTAssertTrue(second.waitForExistence(timeout: 3))

        // Navigation, movement, and deletion must also resume after cancellation.
        app.pressShortcut(.upArrow, modifierFlags: [])
        app.pressShortcut(.upArrow, modifierFlags: .option)
        XCTAssertLessThan(third.frame.minY, app.checkBoxes["Renamed task"].frame.minY)
        app.pressShortcut(.delete, modifierFlags: [])
        XCTAssertTrue(third.waitForNonExistence(timeout: 3))
        XCTAssertEqual(app.checkBoxes.count, 2)
    }

    @MainActor
    func testKeyboardReorderingRespectsCompletionGroups() throws {
        let app = launchWithTasks(["First task", "Second task", "Third task"])
        app.pressShortcut(.downArrow, modifierFlags: [])
        app.pressShortcut(.downArrow, modifierFlags: .option)
        let first = app.checkBoxes["First task"]
        let second = app.checkBoxes["Second task"]
        let third = app.checkBoxes["Third task"]
        XCTAssertLessThan(second.frame.minY, first.frame.minY)
        XCTAssertLessThan(first.frame.minY, third.frame.minY)

        app.pressShortcut(.upArrow, modifierFlags: .option)
        XCTAssertLessThan(first.frame.minY, second.frame.minY)
        app.pressShortcut(.space, modifierFlags: [])
        XCTAssertGreaterThan(first.frame.minY, third.frame.minY)

        app.pressShortcut(.upArrow, modifierFlags: .option)
        XCTAssertGreaterThan(first.frame.minY, third.frame.minY)
        app.pressShortcut(.space, modifierFlags: [])
        XCTAssertLessThan(first.frame.minY, second.frame.minY)
    }

    @MainActor
    func testNewTaskShortcutWorksWithAnEmptyList() throws {
        let app = launchWithTasks([])
        app.pressShortcut(.downArrow, modifierFlags: [])
        app.pressShortcut(.delete, modifierFlags: [])
        app.pressShortcut("n", modifierFlags: .command)
        app.textFields["new-task-field"].typeText("First task\n")
        XCTAssertTrue(app.checkBoxes["First task"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testTaskShortcutsPreserveTextEditingAndNewTaskDraft() throws {
        let app = launchWithTasks(["Existing task"])
        app.pressShortcut(.downArrow, modifierFlags: [])
        app.pressShortcut(.return, modifierFlags: [])
        let input = app.textFields["new-task-field"]
        input.typeText("e draft")
        app.pressShortcut(.delete, modifierFlags: [])
        app.pressShortcut(.upArrow, modifierFlags: .option)
        XCTAssertEqual(input.value as? String, "e draf")
        XCTAssertEqual(app.checkBoxes.count, 1)

        app.pressShortcut(.escape, modifierFlags: [])
        app.pressShortcut("n", modifierFlags: .command)
        XCTAssertEqual(input.value as? String, "e draf")
        input.typeKey("a", modifierFlags: .command)
        input.typeText("New task\n")
        XCTAssertTrue(app.checkBoxes["New task"].waitForExistence(timeout: 3))

        app.pressShortcut(.escape, modifierFlags: [])
        app.pressShortcut("e", modifierFlags: [])
        let editor = app.textFields["edit-task-field"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("Saved with Command N")
        app.pressShortcut("n", modifierFlags: .command)
        XCTAssertTrue(app.checkBoxes["Saved with Command N"].waitForExistence(timeout: 3))
        input.typeText("Another draft")
        XCTAssertEqual(input.value as? String, "Another draft")
    }

    @MainActor
    private func launchWithTasks(_ titles: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting"]
        app.launch()
        let input = app.textFields["new-task-field"]
        let inputAppeared = input.waitForExistence(timeout: 15)
        XCTAssertTrue(inputAppeared, app.debugDescription)
        // A click activates the test window before sending application-level key events.
        input.click()
        for title in titles {
            input.typeText(title + "\n")
            XCTAssertTrue(app.checkBoxes[title].waitForExistence(timeout: 3))
        }
        app.pressShortcut(.escape, modifierFlags: [])
        return app
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}

private extension XCUIApplication {
    func pressShortcut(_ key: String, modifierFlags: XCUIElement.KeyModifierFlags) {
        activate()
        typeKey(key, modifierFlags: modifierFlags)
    }

    func pressShortcut(_ key: XCUIKeyboardKey, modifierFlags: XCUIElement.KeyModifierFlags) {
        activate()
        typeKey(key, modifierFlags: modifierFlags)
    }
}
