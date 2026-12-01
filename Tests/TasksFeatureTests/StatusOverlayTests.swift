import Testing
@testable import TasksFeature

/// Die Sperre fürs Ankreuzen gilt je Aufgabe, nicht für alle (Issue #23).
@MainActor @Suite struct StatusOverlayTests {
    @Test func tickingLocksOnlyItsOwnTask() {
        let overlay = StatusOverlay()

        #expect(overlay.beginTick(1))
        #expect(!overlay.beginTick(1))
        #expect(overlay.beginTick(2))
        overlay.finishTick(1)
        #expect(!overlay.isTicking(1))
        #expect(overlay.isTicking(2))
        #expect(overlay.beginTick(1))
    }

    /// Angelegte Unteraufgaben gelten nur für ihre Aufgabe und nur für Antworten, deren Anfrage
    /// vor dem Anlegen begann (Issue #37).
    @Test func addedSubtasksFollowParentAndMark() {
        let overlay = StatusOverlay()
        let before = overlay.mark
        overlay.markAdded(task(27), to: 24)
        overlay.markAdded(task(30), to: 1)
        let between = overlay.mark
        overlay.markAdded(task(28), to: 24)

        #expect(overlay.added(to: 24, since: before).map(\.id) == [27, 28])
        #expect(overlay.added(to: 24, since: between).map(\.id) == [28])
        #expect(overlay.added(to: 1, since: before).map(\.id) == [30])
        #expect(overlay.added(to: 24, since: overlay.mark).isEmpty)
    }
}
