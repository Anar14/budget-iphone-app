import XCTest
@testable import BudgetKit

/// Anar's Birbank lock screen from 13 December 2026, 09:50, as OCR reads it.
final class BankNotificationTests: XCTestCase {
    let cal = Calendar.budget(timeZone: TimeZone(identifier: "Asia/Baku")!)

    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    var reference: Date { date(2026, 12, 13, 9, 50) }

    let lockScreen = [
        "09:50",
        "37",
        "Purchase Yesterday, 23:40",
        "PAN: 416973******3865",
        "Amount: 50.0 AZN",
        "Azpetrol",
        "Balance: 87.24 AZN",
        "+0.01 bonuses 🎉 Yesterday, 20:03",
        "You earned 0.01 bonuses for a 2.20",
        "₼ payment.",
        "Purchase Yesterday, 20:03",
        "PAN: 416973******3865",
        "Amount: 2.2 AZN",
        "TURAN MARKET",
        "Balance: 137.24 AZN",
        "Card to Card Yesterday, 19:08",
        "PAN: 416973******3865",
        "Amount: 20.0 AZN",
        "Transfer from • 7603",
        "Balance: 148.44 AZN...",
        "Transport payment Yesterday, 13:19",
        "Bus No. 67",
        "Fare: 0.60 AZN",
        "Payment date: 12.12.2026 13:14",
        "Balance: 128.44 AZN",
        "Payment date: 12.12.2026 11:25",
        "Balance: 129.04 AZN",
        "6°",
        "Mostly Sunny",
        "↑10° ↓6°",
    ]

    func testReadsTheLockScreen() {
        let r = BankNotificationParser.parse(lines: lockScreen, reference: reference, calendar: cal)
        XCTAssertEqual(r.payments.count, 4)
        XCTAssertEqual(r.skippedBonuses, 1)
        XCTAssertEqual(r.hidden, 1, "The fare half hidden behind the others")

        let fuel = r.payments[0]
        XCTAssertEqual(fuel.kind, .purchase)
        XCTAssertEqual(fuel.amountMinor, 5000)
        XCTAssertEqual(fuel.currency, "AZN")
        XCTAssertEqual(fuel.merchant, "Azpetrol")
        XCTAssertEqual(fuel.date, date(2026, 12, 12, 23, 40))
        XCTAssertEqual(fuel.balanceMinor, 8724)
        XCTAssertEqual(fuel.cardLast4, "3865")
        XCTAssertTrue(fuel.timeKnown)

        let shop = r.payments[1]
        XCTAssertEqual(shop.merchant, "TURAN MARKET")
        XCTAssertEqual(shop.amountMinor, 220)
        XCTAssertEqual(shop.date, date(2026, 12, 12, 20, 3))

        let transfer = r.payments[2]
        XCTAssertEqual(transfer.kind, .transferIn)
        XCTAssertFalse(transfer.isOutgoing)
        XCTAssertEqual(transfer.amountMinor, 2000)
        XCTAssertEqual(transfer.otherCardLast4, "7603")
        XCTAssertEqual(transfer.balanceMinor, 14844)

        let bus = r.payments[3]
        XCTAssertEqual(bus.kind, .transport)
        XCTAssertEqual(bus.merchant, "Bus 67")
        XCTAssertEqual(bus.amountMinor, 60)
        XCTAssertEqual(bus.date, date(2026, 12, 12, 13, 14), "Payment date wins over the notification time")
    }

    func testJoinsPiecesOnTheSameRow() {
        let pieces = [
            BankNotificationParser.TextPiece(text: "Yesterday, 23:40", x: 0.65, y: 0.080, width: 0.27, height: 0.012),
            BankNotificationParser.TextPiece(text: "Purchase", x: 0.19, y: 0.078, width: 0.17, height: 0.014),
            BankNotificationParser.TextPiece(text: "PAN: 416973******3865", x: 0.19, y: 0.098, width: 0.43, height: 0.014),
            BankNotificationParser.TextPiece(text: "Amount: 50.0 AZN", x: 0.19, y: 0.118, width: 0.33, height: 0.014),
            BankNotificationParser.TextPiece(text: "Azpetrol", x: 0.19, y: 0.138, width: 0.15, height: 0.014),
            BankNotificationParser.TextPiece(text: "Balance: 87.24 AZN", x: 0.19, y: 0.158, width: 0.35, height: 0.014),
        ]
        XCTAssertEqual(BankNotificationParser.rows(from: pieces).first, "Purchase Yesterday, 23:40")
        let r = BankNotificationParser.parse(pieces: pieces, reference: reference, calendar: cal)
        XCTAssertEqual(r.payments.map(\.merchant), ["Azpetrol"])
    }

    func testTitleAndTimeOnSeparateLines() {
        let lines = [
            "Purchase", "Yesterday, 23:40", "PAN: 416973******3865", "Amount: 50.0 AZN", "Azpetrol", "Balance: 87.24 AZN",
            "Card to Card", "Yesterday, 19:08", "PAN: 416973******3865", "Amount: 20.0 AZN", "Transfer from • 7603", "Balance: 148.44 AZN",
        ]
        let r = BankNotificationParser.parse(lines: lines, reference: reference, calendar: cal)
        XCTAssertEqual(r.payments.map(\.kind), [.purchase, .transferIn])
        XCTAssertEqual(r.payments.map(\.date), [date(2026, 12, 12, 23, 40), date(2026, 12, 12, 19, 8)])
        XCTAssertEqual(r.payments[0].merchant, "Azpetrol")
    }

    func testHeaderTimes() {
        func when(_ s: String) -> Date? {
            BankNotificationParser.header(s).map { BankNotificationParser.resolve($0.when, reference: reference, calendar: cal) }
        }
        XCTAssertEqual(when("Purchase 09:12"), date(2026, 12, 13, 9, 12))
        XCTAssertEqual(when("Purchase now"), date(2026, 12, 13, 9, 50))
        XCTAssertEqual(when("Purchase 5m ago"), date(2026, 12, 13, 9, 45))
        XCTAssertEqual(when("Purchase 2h ago"), date(2026, 12, 13, 7, 50))
        XCTAssertEqual(when("Purchase Yesterday 11:40 PM"), date(2026, 12, 12, 23, 40))
        // 13 December 2026 is a Sunday.
        XCTAssertEqual(when("Purchase Thursday 18:05"), date(2026, 12, 10, 18, 5))
        XCTAssertEqual(when("Purchase 8 Dec 10:00"), date(2026, 12, 8, 10, 0))
        XCTAssertEqual(when("Покупка Вчера, 23:40"), date(2026, 12, 12, 23, 40))
        XCTAssertEqual(when("Alış Dünən, 23:40"), date(2026, 12, 12, 23, 40))
        XCTAssertEqual(BankNotificationParser.header("Purchase Yesterday, 23:40")?.title, "Purchase")
        XCTAssertNil(BankNotificationParser.header("Payment date: 12.12.2026 13:14"))
        XCTAssertNil(BankNotificationParser.field("Purchase Yesterday, 23:40"))
    }

    func testOtherKinds() {
        let lines = [
            "Card to Card 10:00", "PAN: 416973******3865", "Amount: 15 AZN", "Transfer to • 1234", "Balance: 72.24 AZN",
            "Refund 10:05", "PAN: 416973******3865", "Amount: 3.50 AZN", "Wolt", "Balance: 75.74 AZN",
            "Cash withdrawal 10:10", "Amount: 20 AZN", "ATM Nizami", "Balance: 55.74 AZN",
            "Purchase 10:20", "Amount: 9.99 USD", "NETFLIX.COM", "Balance: 38.74 AZN",
        ]
        let r = BankNotificationParser.parse(lines: lines, reference: reference, calendar: cal)
        XCTAssertEqual(r.payments.map(\.kind), [.transferOut, .refund, .cashWithdrawal, .purchase])
        XCTAssertEqual(r.payments[0].otherCardLast4, "1234")
        XCTAssertEqual(r.payments[3].currency, "USD")
        XCTAssertEqual(r.payments[3].amountMinor, 999)
        XCTAssertEqual(r.payments[3].merchant, "NETFLIX.COM")
    }

    func testUnknownTimeFallsBackToTheScreenshot() {
        let r = BankNotificationParser.parse(lines: ["Amount: 4 AZN", "Bravo", "Balance: 10 AZN"], reference: reference, calendar: cal)
        XCTAssertEqual(r.payments.count, 1)
        XCTAssertFalse(r.payments[0].timeKnown)
        XCTAssertEqual(r.payments[0].date, reference)
    }

    // MARK: Duplicates

    func testApplePayPaymentIsNotAddedTwice() {
        let r = BankNotificationParser.parse(lines: lockScreen, reference: reference, calendar: cal)
        let applePay = UUID()
        let other = UUID()
        let existing = [
            // Apple Pay saved the fuel a minute after the bank's time.
            BankImportMatcher.Existing(id: applePay, amountMinor: 5000, date: date(2026, 12, 12, 23, 41)),
            // Same amount, but hours away: another payment.
            BankImportMatcher.Existing(id: other, amountMinor: 220, date: date(2026, 12, 12, 15, 0)),
        ]
        let m = BankImportMatcher.match(r.payments, existing: existing)
        XCTAssertEqual(m, [.recorded(applePay), .new, .new, .new])
    }

    func testSameScreenshotTwiceIsSkipped() {
        let first = BankNotificationParser.parse(lines: lockScreen, reference: reference, calendar: cal)
        let saved = first.payments.map { BankImportMatcher.Existing(id: UUID(), amountMinor: $0.amountMinor, date: $0.date, bankRef: $0.reference) }
        // Read again, and even with the wrong day picked for the screenshot.
        for ref in [reference, date(2026, 12, 14, 9, 50)] {
            let again = BankNotificationParser.parse(lines: lockScreen, reference: ref, calendar: cal)
            let m = BankImportMatcher.match(again.payments, existing: saved)
            XCTAssertEqual(m.map(\.existingID), saved.map(\.id))
        }
    }

    func testTwoEqualFaresWithDifferentBalancesAreTwoPayments() {
        let lines = [
            "Transport payment 08:01", "Bus No. 5", "Fare: 0.60 AZN", "Payment date: 13.12.2026 08:01", "Balance: 10.00 AZN",
            "Transport payment 08:01", "Bus No. 5", "Fare: 0.60 AZN", "Payment date: 13.12.2026 08:01", "Balance: 10.60 AZN",
        ]
        let r = BankNotificationParser.parse(lines: lines, reference: reference, calendar: cal)
        XCTAssertEqual(r.payments.count, 2)
        let saved = [BankImportMatcher.Existing(id: UUID(), amountMinor: 60, date: r.payments[1].date, bankRef: r.payments[1].reference)]
        XCTAssertEqual(BankImportMatcher.match(r.payments, existing: saved), [.new, .imported(saved[0].id)])
    }

    func testReferenceRoundTrip() {
        let p = BankNotificationParser.parse(lines: lockScreen, reference: reference, calendar: cal).payments[0]
        let ref = BankReference(p.reference)
        XCTAssertEqual(ref?.text, p.reference)
        XCTAssertEqual(ref?.balanceMinor, 8724)
        XCTAssertNil(BankReference("hello"))
    }
}
