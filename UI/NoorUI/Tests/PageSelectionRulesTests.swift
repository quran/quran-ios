import XCTest
@testable import NoorUI

final class PageSelectionRulesTests: XCTestCase {
    func test_newSelectionMovesThePager() {
        var rules = PageSelectionRules(visiblePage: 1)

        XCTAssertTrue(rules.select(2, isUserPaging: false))
        XCTAssertEqual(rules.destination, 2)

        XCTAssertTrue(rules.settle(on: 2))
        XCTAssertEqual(rules.visiblePage, 2)
        XCTAssertNil(rules.destination)
        XCTAssertFalse(rules.isSelectionStale)
    }

    func test_selectingTheVisiblePageOrTheDestinationDoesNothing() {
        var rules = PageSelectionRules(visiblePage: 1)
        XCTAssertFalse(rules.select(1, isUserPaging: false))
        XCTAssertFalse(rules.select(1, isUserPaging: true))
        XCTAssertFalse(rules.isSelectionStale)

        XCTAssertTrue(rules.select(2, isUserPaging: false))
        XCTAssertFalse(rules.select(2, isUserPaging: false))
        // Back to the page the pager is leaving.
        XCTAssertTrue(rules.select(1, isUserPaging: false))
    }

    func test_selectionDuringPagingIsDropped() {
        var rules = PageSelectionRules(visiblePage: 1)

        XCTAssertFalse(rules.select(5, isUserPaging: true))
        XCTAssertNil(rules.destination)

        XCTAssertFalse(rules.settle(on: 1))
        XCTAssertEqual(rules.visiblePage, 1)
        XCTAssertTrue(rules.isSelectionStale)
    }

    func test_outdatedSelectionCannotMoveThePagerUntilItIsUpdated() {
        var rules = PageSelectionRules(visiblePage: 1)
        XCTAssertTrue(rules.settle(on: 2))
        XCTAssertTrue(rules.isSelectionStale)

        XCTAssertFalse(rules.select(1, isUserPaging: false))

        rules.selectionUpdated()
        XCTAssertTrue(rules.select(1, isUserPaging: false))
    }

    func test_rejectedSelectionIsOutdatedAndKeepsTheMove() {
        var rules = PageSelectionRules(visiblePage: 1)
        XCTAssertTrue(rules.select(2, isUserPaging: false))

        rules.rejectSelection()

        XCTAssertEqual(rules.destination, 2)
        XCTAssertTrue(rules.settle(on: 2))
        XCTAssertTrue(rules.isSelectionStale)
    }

    func test_interruptedMoveLeavesTheSelectionOutdated() {
        var rules = PageSelectionRules(visiblePage: 1)
        XCTAssertTrue(rules.select(2, isUserPaging: false))

        rules.userInterruptedMove()
        XCTAssertNil(rules.destination)

        XCTAssertFalse(rules.settle(on: 1))
        XCTAssertTrue(rules.isSelectionStale)
    }

    func test_interruptionWithoutAMoveKeepsTheSelection() {
        var rules = PageSelectionRules(visiblePage: 1)

        rules.userInterruptedMove()

        XCTAssertFalse(rules.settle(on: 1))
        XCTAssertFalse(rules.isSelectionStale)
    }
}
