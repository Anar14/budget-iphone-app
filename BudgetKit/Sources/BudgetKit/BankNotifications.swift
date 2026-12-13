import Foundation

/// Reads bank push notifications (Birbank) from the text of a screenshot.
///
/// The text comes from on-device OCR as pieces with their place on the picture. Pieces on the same row are joined,
/// rows are split into notifications, and each notification becomes a payment:
///
///     Purchase                      Yesterday, 23:40
///     PAN: 416973******3865
///     Amount: 50.0 AZN
///     Azpetrol
///     Balance: 87.24 AZN
///
/// "Transport payment" (Bus No. 67, Fare: 0.60 AZN, Payment date: 12.12.2026 13:14), "Card to Card"
/// (Transfer from • 7603) and refunds, cash withdrawals and top-ups are read too. Bonus notes are skipped.
/// A card that is half hidden behind another one in the stack is counted, so the app can say so.
public enum BankNotificationParser {
    /// One piece of recognised text. `x`, `y`, `width`, `height` are fractions of the picture, `y` from the top.
    public struct TextPiece: Equatable, Sendable {
        public var text: String
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double

        public init(text: String, x: Double, y: Double, width: Double, height: Double) {
            self.text = text
            self.x = x
            self.y = y
            self.width = width
            self.height = height
        }
    }

    public struct Result: Equatable, Sendable {
        /// The payments found, top of the screenshot first.
        public var payments: [BankPayment]
        /// Bonus and cashback notes that were left out.
        public var skippedBonuses: Int
        /// Notifications that were too hidden to read an amount from.
        public var hidden: Int
    }

    // MARK: Reading

    /// Joins pieces that sit on the same row, left to right, and returns the rows from top to bottom.
    public static func rows(from pieces: [TextPiece]) -> [String] {
        let sorted = pieces
            .filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
            .sorted { ($0.y + $0.height / 2) < ($1.y + $1.height / 2) }
        var rows: [[TextPiece]] = []
        for p in sorted {
            let mid = p.y + p.height / 2
            if let last = rows.last, let first = last.first {
                let lastMid = last.map { $0.y + $0.height / 2 }.reduce(0, +) / Double(last.count)
                let h = min(p.height, first.height)
                if abs(mid - lastMid) < h * 0.5 {
                    rows[rows.count - 1].append(p)
                    continue
                }
            }
            rows.append([p])
        }
        return rows.map { row in
            row.sorted { $0.x < $1.x }.map { $0.text.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
        }
    }

    public static func parse(pieces: [TextPiece], reference: Date, calendar: Calendar = .budget()) -> Result {
        parse(lines: rows(from: pieces), reference: reference, calendar: calendar)
    }

    /// `reference` is when the screenshot was taken: "Yesterday, 23:40" is read against it.
    public static func parse(lines: [String], reference: Date, calendar: Calendar = .budget()) -> Result {
        var blocks: [Block] = []
        var current: Block?
        // A row outside any notification. When text comes without positions (Shortcuts "Extract Text"),
        // the title and the time can be on two lines: "Card to Card", then "Yesterday, 19:08".
        var loose: String?
        func close() {
            if let c = current { blocks.append(c) }
            current = nil
        }
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            if let f = field(line) {
                if current == nil { current = Block(title: loose ?? "", when: nil); loose = nil }
                current!.fields.append(f)
                if f.kind == .balance { close() }
            } else if let h = header(line) {
                close()
                current = Block(title: h.title.isEmpty ? (loose ?? "") : h.title, when: h.when)
                loose = nil
            } else if current != nil {
                current!.others.append(line)
            } else {
                loose = line
            }
        }
        close()

        var payments: [BankPayment] = []
        var bonuses = 0
        var hidden = 0
        for b in blocks {
            switch b.read(reference: reference, calendar: calendar) {
            case .payment(let p):
                if !payments.contains(where: { $0.reference == p.reference }) { payments.append(p) }
            case .bonus: bonuses += 1
            case .hidden: hidden += 1
            case .nothing: break
            }
        }
        return Result(payments: payments, skippedBonuses: bonuses, hidden: hidden)
    }

    // MARK: Lines

    enum FieldKind: Equatable { case amount, fare, balance, pan, date }

    struct Field: Equatable {
        var kind: FieldKind
        var value: String
    }

    /// Words compared without case and accents: "Məbləğ" → "mebleg".
    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
            .replacingOccurrences(of: "ə", with: "e")
            .replacingOccurrences(of: "ı", with: "i")
    }

    static let labels: [(FieldKind, [String])] = [
        (.balance, ["balance", "balans", "баланс", "qaliq", "остаток", "available"]),
        (.date, ["date", "tarix", "дата", "время"]),
        (.pan, ["pan", "kart", "card", "карта"]),
        (.fare, ["fare", "gedis", "проезд", "стоимость"]),
        (.amount, ["amount", "mebleg", "сумма", "summa"]),
    ]

    /// "Amount: 50.0 AZN" → amount "50.0 AZN". Lines with a colon but another label are not fields.
    static func field(_ line: String) -> Field? {
        guard let colon = line.firstIndex(of: ":") else { return nil }
        let label = fold(String(line[..<colon])).trimmingCharacters(in: .whitespaces)
        let value = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
        guard !label.isEmpty, label.split(separator: " ").count <= 3, !value.isEmpty else { return nil }
        // "Yesterday, 23:40" has a colon too, inside the time.
        if label.last?.isNumber == true { return nil }
        for (kind, words) in labels where words.contains(where: { label.contains($0) }) {
            return Field(kind: kind, value: value)
        }
        return nil
    }

    // MARK: Header times

    enum DaySpec: Equatable {
        case today, yesterday, weekday(Int), dayMonth(day: Int, month: Int)
    }

    enum When: Equatable {
        /// A day (or today) and a time of day.
        case clock(DaySpec, hour: Int, minute: Int)
        /// "now", "5m ago", "2h ago": minutes before the screenshot.
        case ago(minutes: Int)
    }

    struct Header: Equatable {
        var title: String
        var when: When
    }

    static let yesterdayWords = ["yesterday", "dunen", "вчера"]
    static let todayWords = ["today", "bu gun", "сегодня"]
    static let nowWords = ["now", "indi", "сейчас", "только что"]
    /// Calendar weekday numbers (Sunday = 1).
    static let weekdayWords: [(Int, [String])] = [
        (2, ["monday", "mon", "bazar ertesi", "понедельник", "пн"]),
        (3, ["tuesday", "tue", "cersenbe axsami", "вторник", "вт"]),
        (4, ["wednesday", "wed", "cersenbe", "среда", "ср"]),
        (5, ["thursday", "thu", "cume axsami", "четверг", "чт"]),
        (6, ["friday", "fri", "cume", "пятница", "пт"]),
        (7, ["saturday", "sat", "senbe", "суббота", "сб"]),
        (1, ["sunday", "sun", "bazar", "воскресенье", "вс"]),
    ]
    static let monthWords: [[String]] = [
        ["jan", "yan", "янв"], ["feb", "fev", "фев"], ["mar", "мар"], ["apr", "апр"], ["may", "mai", "мая", "май"], ["jun", "iyun", "июн"],
        ["jul", "iyul", "июл"], ["aug", "avq", "авг"], ["sep", "сен"], ["oct", "okt", "окт"], ["nov", "ноя"], ["dec", "dek", "дек"],
    ]

    static func match(_ pattern: String, _ text: String) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        guard let m = re.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (0..<m.numberOfRanges).map { i in
            let r = m.range(at: i)
            return r.location == NSNotFound ? "" : ns.substring(with: r)
        }
    }

    /// The notification's top row: a title and when it came, such as "Purchase Yesterday, 23:40".
    static func header(_ line: String) -> Header? {
        let text = fold(line).trimmingCharacters(in: .whitespaces)
        // "5m ago", "2h ago", "5 мин. назад", "2 saat evvel".
        if let m = match(#"^(.*?)\s*(\d{1,2})\s*(m|min|mins|minutes?|мин\.?|deq\.?|h|hr|hrs|hours?|ч\.?|час\.?|saat)\s*(ago|назад|evvel)$"#, text) {
            let n = Int(m[2]) ?? 0
            let isHour = ["h", "hr", "hrs", "hour", "hours", "ч", "ч.", "час", "час.", "saat"].contains(m[3])
            return Header(title: title(m[1], in: line), when: .ago(minutes: isHour ? n * 60 : n))
        }
        for w in nowWords where text == w || text.hasSuffix(" " + w) {
            return Header(title: title(String(text.dropLast(w.count)), in: line), when: .ago(minutes: 0))
        }
        // "... 23:40", "... 11:40 pm". Only with a colon: "for a 2.20" is an amount.
        guard let m = match(#"^(.*?)[\s,]*(\d{1,2}):(\d{2})\s*([ap])?\.?\s*m?\.?$"#, text),
              var hour = Int(m[2]), let minute = Int(m[3]), hour < 24, minute < 60 else { return nil }
        if m[4] == "p", hour < 12 { hour += 12 }
        if m[4] == "a", hour == 12 { hour = 0 }
        var before = m[1].trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
        // A full date in the row belongs to a field ("12.12.2026 13:14"), not to a header.
        if match(#"\d{1,2}[./]\d{1,2}[./]\d{2,4}$"#, before) != nil { return nil }
        var day: DaySpec = .today
        func strip(_ word: String) -> Bool {
            if before == word || before.hasSuffix(" " + word) {
                before = String(before.dropLast(word.count)).trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
                return true
            }
            return false
        }
        if yesterdayWords.contains(where: strip) {
            day = .yesterday
        } else if todayWords.contains(where: strip) {
            day = .today
        } else if let dm = match(#"^(.*?)\s*(\d{1,2})\s+([a-zа-я]{3,})\.?$"#, before),
                  let d = Int(dm[2]), let month = monthNumber(dm[3]) {
            day = .dayMonth(day: d, month: month)
            before = dm[1]
        } else if let dm = match(#"^(.*?)\s*([a-zа-я]{3,})\.?\s+(\d{1,2})$"#, before),
                  let d = Int(dm[3]), let month = monthNumber(dm[2]) {
            day = .dayMonth(day: d, month: month)
            before = dm[1]
        } else {
            outer: for (wd, words) in weekdayWords {
                for w in words.sorted(by: { $0.count > $1.count }) where strip(w) {
                    day = .weekday(wd)
                    break outer
                }
            }
        }
        return Header(title: title(before, in: line), when: .clock(day, hour: hour, minute: minute))
    }

    static func monthNumber(_ word: String) -> Int? {
        for (i, names) in monthWords.enumerated() where names.contains(where: { word.hasPrefix($0) }) { return i + 1 }
        return nil
    }

    /// The title as it was written (not folded), cut to the length of the folded title.
    static func title(_ folded: String, in line: String) -> String {
        let t = folded.trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
        guard !t.isEmpty else { return "" }
        return String(line.prefix(t.count)).trimmingCharacters(in: .whitespaces)
    }

    static func resolve(_ when: When, reference: Date, calendar: Calendar) -> Date {
        switch when {
        case .ago(let minutes):
            let d = reference.addingTimeInterval(-Double(minutes) * 60)
            return calendar.dateInterval(of: .minute, for: d)?.start ?? d
        case .clock(let spec, let hour, let minute):
            let today = calendar.startOfDay(for: reference)
            var day = today
            switch spec {
            case .today: break
            case .yesterday: day = calendar.date(byAdding: .day, value: -1, to: today)!
            case .weekday(let wd):
                let now = calendar.component(.weekday, from: today)
                var back = (now - wd + 7) % 7
                if back == 0 { back = 7 }
                day = calendar.date(byAdding: .day, value: -back, to: today)!
            case .dayMonth(let d, let m):
                var comps = calendar.dateComponents([.year], from: today)
                comps.month = m
                comps.day = d
                if let found = calendar.date(from: comps) {
                    day = found > today ? calendar.date(byAdding: .year, value: -1, to: found)! : found
                }
            }
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }
    }

    /// "12.12.2026 13:14" (or "12/12/2026 13:14", "2026-12-12 13:14").
    static func paymentDate(_ value: String, calendar: Calendar) -> Date? {
        var comps = DateComponents()
        if let m = match(#"(\d{1,2})[./](\d{1,2})[./](\d{2,4})\D+(\d{1,2})[:.](\d{2})"#, value) {
            comps.day = Int(m[1]); comps.month = Int(m[2])
            var y = Int(m[3]) ?? 0
            if y < 100 { y += 2000 }
            comps.year = y
            comps.hour = Int(m[4]); comps.minute = Int(m[5])
        } else if let m = match(#"(\d{4})-(\d{1,2})-(\d{1,2})\D+(\d{1,2})[:.](\d{2})"#, value) {
            comps.year = Int(m[1]); comps.month = Int(m[2]); comps.day = Int(m[3])
            comps.hour = Int(m[4]); comps.minute = Int(m[5])
        } else {
            return nil
        }
        guard let mo = comps.month, (1...12).contains(mo), let d = comps.day, (1...31).contains(d) else { return nil }
        return calendar.date(from: comps)
    }

    // MARK: Notifications

    enum Reading {
        case payment(BankPayment), bonus, hidden, nothing
    }

    struct Block {
        var title: String
        var when: When?
        var fields: [Field] = []
        var others: [String] = []

        func value(_ kind: FieldKind) -> String? { fields.first { $0.kind == kind }?.value }

        func read(reference: Date, calendar: Calendar) -> Reading {
            let t = fold(title)
            let body = others.map(fold)
            if ["bonus", "бонус", "cashback", "кешбэк", "кэшбэк"].contains(where: { t.contains($0) })
                || body.contains(where: { $0.contains("bonus") || $0.contains("бонус") }) && value(.amount) == nil && value(.fare) == nil {
                return .bonus
            }
            guard let amountText = value(.amount) ?? value(.fare),
                  let amount = AmountParser.parse(amountText), amount.minor > 0 else {
                // A card mostly behind another: its balance or date shows, but not the amount.
                return fields.isEmpty ? .nothing : .hidden
            }
            let kind = Self.kind(title: t, body: body, hasFare: value(.fare) != nil)
            let balance = value(.balance).flatMap { AmountParser.parse($0) }.map { $0.isNegative ? -$0.minor : $0.minor }

            var date: Date?
            var timeKnown = true
            if let d = value(.date).flatMap({ paymentDate($0, calendar: calendar) }) {
                date = d
            } else if let w = when {
                date = resolve(w, reference: reference, calendar: calendar)
            }
            if date == nil {
                timeKnown = false
                date = reference
            }

            let card = value(.pan).flatMap(Self.lastFour)
            var otherCard: String?
            var merchant = ""
            switch kind {
            case .transferIn, .transferOut:
                if let line = others.first(where: { Self.lastFour($0) != nil }) { otherCard = Self.lastFour(line) }
            case .transport:
                merchant = Self.transportName(others) ?? title
            default:
                merchant = others.first(where: Self.looksLikeName).map(Self.cleanName) ?? ""
            }

            let p = BankPayment(kind: kind, amountMinor: amount.minor, currency: amount.currency ?? Currency.main,
                                merchant: merchant, date: date!, timeKnown: timeKnown, balanceMinor: balance,
                                cardLast4: card, otherCardLast4: otherCard, title: title, calendar: calendar)
            return .payment(p)
        }

        static func kind(title t: String, body: [String], hasFare: Bool) -> BankPayment.Kind {
            func has(_ words: [String]) -> Bool { words.contains { t.contains($0) } }
            if hasFare || has(["transport", "neqliyyat", "транспорт", "metro", "bus", "avtobus", "автобус"]) { return .transport }
            if has(["refund", "return", "qaytar", "возврат"]) { return .refund }
            if has(["cash", "atm", "bankomat", "nagd", "снятие", "наличн"]) { return .cashWithdrawal }
            if has(["card to card", "kartdan karta", "с карты на карту", "transfer", "kocurme", "перевод"]) {
                let incoming = body.contains { line in
                    ["from", "-dan", "-den", " dan", " den", "от ", "с карты", "otpravitel", "отправител"].contains { line.contains($0) }
                }
                return incoming ? .transferIn : .transferOut
            }
            if has(["incoming", "top up", "top-up", "credit", "medaxil", "artirilma", "зачислен", "поступлен", "пополнен"]) { return .income }
            return .purchase
        }

        static func lastFour(_ s: String) -> String? {
            match(#"(\d{4})\D*$"#, s).map { $0[1] }
        }

        static func looksLikeName(_ s: String) -> Bool {
            s.filter(\.isLetter).count >= 2
        }

        static func cleanName(_ s: String) -> String {
            var n = s.trimmingCharacters(in: .whitespaces)
            while n.hasSuffix(".") || n.hasSuffix("…") { n.removeLast() }
            return n.trimmingCharacters(in: .whitespaces)
        }

        /// "Bus No. 67" → "Bus 67"; "Metro" stays.
        static func transportName(_ lines: [String]) -> String? {
            for line in lines {
                let f = fold(line)
                if let m = match(#"^(bus|avtobus|автобус|marshrut|маршрут)\D*(\d+\w*)"#, f) {
                    return String(line.prefix(m[1].count)) + " " + m[2].uppercased()
                }
                if f.contains("metro") || f.contains("метро") { return cleanName(line) }
            }
            return lines.first(where: looksLikeName).map(cleanName)
        }
    }
}

/// One payment read from a bank notification.
public struct BankPayment: Equatable, Sendable {
    public enum Kind: String, Sendable, CaseIterable {
        /// Card payment in a shop: spending.
        case purchase
        /// Bus or metro fare: spending, Public transport.
        case transport
        /// Money that came from another card: income, or a transfer from one of your own wallets.
        case transferIn
        /// Money sent to another card.
        case transferOut
        /// Money back from a shop: income.
        case refund
        /// Cash from an ATM: a transfer to Cash.
        case cashWithdrawal
        /// Other money in (salary, top-up).
        case income
    }

    public var kind: Kind
    /// Positive, in minor units of `currency`.
    public var amountMinor: Int
    public var currency: String
    public var merchant: String
    public var date: Date
    /// False when the notification's time could not be read and `date` is the screenshot time.
    public var timeKnown: Bool
    /// The card balance after this payment, when shown.
    public var balanceMinor: Int?
    public var cardLast4: String?
    /// For card-to-card transfers: the other card.
    public var otherCardLast4: String?
    /// The notification title, such as "Purchase".
    public var title: String
    /// A stable key, kept on the saved entry so the same notification is never added twice.
    public var reference: String

    public init(kind: Kind, amountMinor: Int, currency: String, merchant: String, date: Date, timeKnown: Bool,
                balanceMinor: Int?, cardLast4: String?, otherCardLast4: String?, title: String, calendar: Calendar = .budget()) {
        self.kind = kind
        self.amountMinor = amountMinor
        self.currency = currency
        self.merchant = merchant
        self.date = date
        self.timeKnown = timeKnown
        self.balanceMinor = balanceMinor
        self.cardLast4 = cardLast4
        self.otherCardLast4 = otherCardLast4
        self.title = title
        self.reference = BankReference(card: cardLast4 ?? "", amountMinor: amountMinor, currency: currency,
                                       balanceMinor: balanceMinor, date: date, calendar: calendar).text
    }

    /// Spending (purchase, fare, money sent) rather than money in.
    public var isOutgoing: Bool {
        switch kind {
        case .purchase, .transport, .transferOut, .cashWithdrawal: return true
        case .transferIn, .refund, .income: return false
        }
    }
}

/// The key stored on an imported entry: "bank1|3865|5000|AZN|8724|202612122340".
public struct BankReference: Equatable, Sendable {
    public var card: String
    public var amountMinor: Int
    public var currency: String
    public var balanceMinor: Int?
    /// Minutes since 2001, in the calendar's time zone.
    public var minute: Int

    public init(card: String, amountMinor: Int, currency: String, balanceMinor: Int?, date: Date, calendar: Calendar = .budget()) {
        self.card = card
        self.amountMinor = amountMinor
        self.currency = currency
        self.balanceMinor = balanceMinor
        self.minute = Int((date.timeIntervalSinceReferenceDate / 60).rounded(.down))
    }

    public init?(_ text: String) {
        let parts = text.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 6, parts[0] == "bank1", let amount = Int(parts[2]), let minute = Int(parts[5]) else { return nil }
        card = parts[1]
        amountMinor = amount
        currency = parts[3]
        balanceMinor = Int(parts[4])
        self.minute = minute
    }

    public var text: String {
        "bank1|\(card)|\(amountMinor)|\(currency)|\(balanceMinor.map(String.init) ?? "")|\(minute)"
    }

    /// The same notification, even when read again from another screenshot with a different "now":
    /// same card, amount and balance after it, within three days; without a balance, the same minute.
    public func sameNotification(as other: BankReference) -> Bool {
        guard card == other.card, amountMinor == other.amountMinor, currency == other.currency else { return false }
        if let a = balanceMinor, let b = other.balanceMinor {
            return a == b && abs(minute - other.minute) <= 3 * 24 * 60
        }
        return minute == other.minute
    }
}

/// Decides, for each payment read from a screenshot, whether it is new, was imported before,
/// or is already in the app from Apple Pay or typed in by hand.
public enum BankImportMatcher {
    public struct Existing: Sendable {
        public var id: UUID
        public var amountMinor: Int
        /// For payments in another currency, the original amount.
        public var originalMinor: Int?
        public var date: Date
        /// The bank reference saved on the entry, empty when it was not imported from the bank.
        public var bankRef: String

        public init(id: UUID, amountMinor: Int, originalMinor: Int? = nil, date: Date, bankRef: String = "") {
            self.id = id
            self.amountMinor = amountMinor
            self.originalMinor = originalMinor
            self.date = date
            self.bankRef = bankRef
        }
    }

    public enum Match: Equatable, Sendable {
        case new
        /// This notification was imported before.
        case imported(UUID)
        /// The same payment is already in the app (Apple Pay or added by hand).
        case recorded(UUID)

        public var existingID: UUID? {
            switch self {
            case .new: return nil
            case .imported(let id), .recorded(let id): return id
            }
        }
    }

    /// Apple Pay records the tap; the bank's time can be a few minutes off.
    public static let window: TimeInterval = 10 * 60

    public static func match(_ payments: [BankPayment], existing: [Existing]) -> [Match] {
        var claimed: Set<UUID> = []
        return payments.map { p in
            let ref = BankReference(p.reference)
            if let ref, let hit = existing.first(where: { e in
                !claimed.contains(e.id) && BankReference(e.bankRef).map { $0.sameNotification(as: ref) } == true
            }) {
                claimed.insert(hit.id)
                return .imported(hit.id)
            }
            let close = existing
                .filter { e in
                    !claimed.contains(e.id) && e.bankRef.isEmpty
                        && (e.amountMinor == p.amountMinor || e.originalMinor == p.amountMinor)
                        && abs(e.date.timeIntervalSince(p.date)) <= window
                }
                .min { abs($0.date.timeIntervalSince(p.date)) < abs($1.date.timeIntervalSince(p.date)) }
            if let close {
                claimed.insert(close.id)
                return .recorded(close.id)
            }
            return .new
        }
    }
}
