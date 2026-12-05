import Foundation

/// "Split with friends": an expense the person paid in full, where friends owe part of it back.
///
/// The rule (chosen by Anar): spending counts the full amount until a friend pays back.
/// Each payback lowers the expense; at the end the record shows only the person's own share.
/// A forgiven friend's part stays as the person's spending. Paybacks are never income.
///
/// The expense's own amount is always `countedMinor`, so reports, limits and wallet balances
/// need nothing special: a payback into the same wallet simply makes the expense smaller.
public struct SplitBill: Codable, Equatable, Sendable {
    public enum Status: String, Codable, Sendable {
        case owed = "o", paid = "p", forgiven = "f"

        public init(from decoder: Decoder) throws {
            let raw = try decoder.singleValueContainer().decode(String.self)
            self = Status(rawValue: raw) ?? .owed
        }
    }

    public struct Friend: Codable, Equatable, Sendable {
        public var name: String
        public var amountMinor: Int
        public var status: Status

        public init(name: String, amountMinor: Int, status: Status = .owed) {
            self.name = name
            self.amountMinor = amountMinor
            self.status = status
        }

        enum CodingKeys: String, CodingKey { case name = "n", amountMinor = "a", status = "s" }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            name = (try? c.decode(String.self, forKey: .name)) ?? ""
            amountMinor = (try? c.decode(Int.self, forKey: .amountMinor)) ?? 0
            status = (try? c.decode(Status.self, forKey: .status)) ?? .owed
        }
    }

    /// Everything the person paid at the place, in qəpik.
    public var paidMinor: Int
    public var friends: [Friend]

    enum CodingKeys: String, CodingKey { case paidMinor = "paid", friends = "f" }

    public init(paidMinor: Int, friends: [Friend]) {
        self.paidMinor = paidMinor
        self.friends = friends
    }

    private func total(_ s: Status) -> Int { friends.filter { $0.status == s }.reduce(0) { $0 + $1.amountMinor } }

    /// Still waiting to come back.
    public var owedMinor: Int { total(.owed) }
    /// Already paid back by friends.
    public var paidBackMinor: Int { total(.paid) }
    public var forgivenMinor: Int { total(.forgiven) }
    /// The person's own share once everyone has paid: what the record ends at.
    public var myShareMinor: Int { paidMinor - friends.reduce(0) { $0 + $1.amountMinor } }
    /// What counts as spending now: the full amount minus what came back.
    public var countedMinor: Int { max(0, paidMinor - paidBackMinor) }

    /// Every friend has an amount above zero, and together they owe no more than was paid.
    public var isValid: Bool {
        !friends.isEmpty && paidMinor > 0 && friends.allSatisfy { $0.amountMinor > 0 } && myShareMinor >= 0
    }

    /// Splitting evenly between the person and `friends` others: each friend's part.
    /// Rounds down to the qəpik, so any leftover stays with the person (10.00 / 3 → 3.33 each, 3.34 mine).
    public static func evenShare(totalMinor: Int, friends: Int) -> Int {
        guard friends > 0, totalMinor > 0 else { return 0 }
        return totalMinor / (friends + 1)
    }

    // MARK: Stored as text on the entry and in sync

    public init?(text: String) {
        guard !text.isEmpty, let data = text.data(using: .utf8),
              let s = try? JSONDecoder().decode(SplitBill.self, from: data), !s.friends.isEmpty else { return nil }
        self = s
    }

    public var text: String {
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        return (try? enc.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }
}
