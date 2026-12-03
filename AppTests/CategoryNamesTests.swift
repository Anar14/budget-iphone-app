import XCTest
@testable import Budget

/// Category names people type follow the app language when they are common ones.
final class CategoryNamesTests: XCTestCase {
    func testMatchingIgnoresCaseAndLetters() {
        XCTAssertEqual(CategoryNames.key(for: "İdman"), "sport")
        XCTAssertEqual(CategoryNames.key(for: "idman"), "sport")
        XCTAssertEqual(CategoryNames.key(for: "IDMAN"), "sport")
        XCTAssertEqual(CategoryNames.key(for: "  Тренажерный  зал "), "fitness")
        XCTAssertEqual(CategoryNames.key(for: "Meyve terevez"), "fruitVeg")
        XCTAssertNil(CategoryNames.key(for: "Anar's secret project"))
    }

    func testShownInCurrentLanguage() {
        XCTAssertEqual(CategoryNames.localized("Fitness", in: .az), "Fitnes")
        XCTAssertEqual(CategoryNames.localized("Fitness", in: .ru), "Фитнес")
        XCTAssertEqual(CategoryNames.localized("İdman zalı", in: .en), "Fitness")
        // Already in that language: kept exactly as typed.
        XCTAssertEqual(CategoryNames.localized("Gym", in: .en), "Gym")
        XCTAssertEqual(CategoryNames.localized("taksi", in: .az), "taksi")
        XCTAssertEqual(CategoryNames.localized("taksi", in: .ru), "Такси")
        // Unknown names never change.
        XCTAssertEqual(CategoryNames.localized("Azparking", in: .ru), "Azparking")
    }

    func testEveryDisplayNameIsFound() {
        XCTAssertGreaterThan(CategoryNameTable.display.count, 150)
        for (key, names) in CategoryNameTable.display {
            for name in [names.en, names.az, names.ru] {
                XCTAssertEqual(CategoryNames.key(for: name), key, "\(name) should find \(key)")
            }
        }
    }
}
