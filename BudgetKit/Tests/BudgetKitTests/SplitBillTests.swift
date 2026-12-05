import XCTest
@testable import BudgetKit

/// Anar's example: 30 AZN at a restaurant, two friends owe 10 AZN each.
final class SplitBillTests: XCTestCase {
    func dinner() -> SplitBill {
        SplitBill(paidMinor: 3000, friends: [.init(name: "Rashad", amountMinor: 1000), .init(name: "Elvin", amountMinor: 1000)])
    }

    func testFullAmountCountsUntilFriendsPay() {
        var s = dinner()
        XCTAssertTrue(s.isValid)
        XCTAssertEqual(s.countedMinor, 3000)
        XCTAssertEqual(s.owedMinor, 2000)
        XCTAssertEqual(s.myShareMinor, 1000)

        s.friends[0].status = .paid
        XCTAssertEqual(s.countedMinor, 2000)
        XCTAssertEqual(s.owedMinor, 1000)

        s.friends[1].status = .paid
        XCTAssertEqual(s.countedMinor, 1000, "After both pay back the record shows only my 10 AZN")
        XCTAssertEqual(s.owedMinor, 0)
    }

    func testForgivenStaysMySpending() {
        var s = dinner()
        s.friends[0].status = .paid
        s.friends[1].status = .forgiven
        XCTAssertEqual(s.countedMinor, 2000)
        XCTAssertEqual(s.owedMinor, 0)
        XCTAssertEqual(s.forgivenMinor, 1000)
    }

    func testEvenShareLeavesTheRestWithMe() {
        XCTAssertEqual(SplitBill.evenShare(totalMinor: 3000, friends: 2), 1000)
        XCTAssertEqual(SplitBill.evenShare(totalMinor: 1000, friends: 2), 333)
        XCTAssertEqual(SplitBill.evenShare(totalMinor: 1000, friends: 0), 0)
    }

    func testValidation() {
        XCTAssertFalse(SplitBill(paidMinor: 3000, friends: []).isValid)
        XCTAssertFalse(SplitBill(paidMinor: 3000, friends: [.init(name: "", amountMinor: 0)]).isValid)
        XCTAssertFalse(SplitBill(paidMinor: 3000, friends: [.init(name: "", amountMinor: 3100)]).isValid)
        XCTAssertTrue(SplitBill(paidMinor: 3000, friends: [.init(name: "", amountMinor: 3000)]).isValid)
    }

    func testTextRoundTripMatchesTheWebsiteFormat() {
        var s = dinner()
        s.friends[1].status = .paid
        XCTAssertEqual(s.text, #"{"f":[{"a":1000,"n":"Rashad","s":"o"},{"a":1000,"n":"Elvin","s":"p"}],"paid":3000}"#)
        XCTAssertEqual(SplitBill(text: s.text), s)
        XCTAssertNil(SplitBill(text: ""))
        XCTAssertNil(SplitBill(text: "{}"))
        // Unknown status from a newer version reads as still owed.
        XCTAssertEqual(SplitBill(text: #"{"paid":500,"f":[{"n":"A","a":100,"s":"x"}]}"#)?.friends.first?.status, .owed)
    }
}
