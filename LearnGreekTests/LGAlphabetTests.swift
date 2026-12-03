import XCTest
@testable import LearnGreek

final class LGAlphabetTests: XCTestCase {

    // MARK: Data

    func testThereAreTwentyFourLettersFromAlphaToOmega() {
        XCTAssertEqual(Alphabet.count, 24)
        XCTAssertEqual(Alphabet.letters.first?.upper, "Α")
        XCTAssertEqual(Alphabet.letters.last?.upper, "Ω")
    }

    func testCapitalsRunThroughTheGreekBlockInOrder() {
        let scalars = Alphabet.letters.map { $0.upper.unicodeScalars.first!.value }
        XCTAssertTrue(zip(scalars, scalars.dropFirst()).allSatisfy { $0 < $1 })
        XCTAssertTrue(scalars.allSatisfy { (0x0391...0x03A9).contains($0) })
        XCTAssertFalse(scalars.contains(0x03A2), "there is no capital final sigma")
    }

    func testEveryLetterIsCompleteAndUnique() {
        for letter in Alphabet.letters {
            for field in [letter.upper, letter.lower, letter.nameGreek, letter.nameLatin,
                          letter.sound, letter.word, letter.wordLatin, letter.wordEnglish] {
                XCTAssertFalse(field.isEmpty)
            }
        }
        XCTAssertEqual(Set(Alphabet.letters.map(\.upper)).count, 24)
        XCTAssertEqual(Set(Alphabet.letters.map(\.nameGreek)).count, 24)
    }

    func testEveryExampleWordStartsWithItsLetter() {
        for letter in Alphabet.letters {
            let first = String(letter.word.first!)
                .folding(options: .diacriticInsensitive, locale: Locale(identifier: "el"))
                .lowercased()
            let expected = letter.lower.prefix(1).lowercased()
            XCTAssertEqual(first, expected, "\(letter.word) should start with \(letter.lower)")
        }
    }

    // MARK: Wraparound

    func testIndexWrapsInBothDirections() {
        XCTAssertEqual(Wrap.index(24, count: 24), 0)
        XCTAssertEqual(Wrap.index(-1, count: 24), 23)
        XCTAssertEqual(Wrap.index(-25, count: 24), 23)
        XCTAssertEqual(Wrap.index(49, count: 24), 1)
        for i in -100...100 { XCTAssertTrue((0..<24).contains(Wrap.index(i, count: 24))) }
    }

    func testFractionalPositionWraps() {
        XCTAssertEqual(Wrap.position(23.5, count: 24), 23.5, accuracy: 1e-5)
        XCTAssertEqual(Wrap.position(24.25, count: 24), 0.25, accuracy: 1e-5)
        XCTAssertEqual(Wrap.position(-0.5, count: 24), 23.5, accuracy: 1e-5)
    }

    func testJumpingFromOmegaToAlphaTravelsOnePageNotTwentyThree() {
        let current = 24 * 300 + 23  // showing Ω
        let target = Wrap.nearestItem(letter: 0, to: current, count: 24)
        XCTAssertEqual(target - current, 1)
        let back = Wrap.nearestItem(letter: 23, to: 24 * 300, count: 24)  // from Α to Ω
        XCTAssertEqual(back - 24 * 300, -1)
    }

    func testNearestItemShowsTheRightLetterAndNeverTravelsMoreThanHalfTheAlphabet() {
        for current in [0, 7, 11, 12, 13, 23, 24 * 300, 24 * 300 + 17] {
            for letter in 0..<24 {
                let item = Wrap.nearestItem(letter: letter, to: current, count: 24)
                XCTAssertEqual(Wrap.index(item, count: 24), letter)
                XCTAssertLessThanOrEqual(abs(item - current), 12)
            }
        }
    }

    func testCircularDistanceIsSymmetricBoundedAndWrapsAtTheEnds() {
        XCTAssertEqual(Wrap.circularDistance(0, 23.5, count: 24), 0.5, accuracy: 1e-5)
        XCTAssertEqual(Wrap.circularDistance(23, 0.5, count: 24), 1.5, accuracy: 1e-5)
        for i in 0..<24 {
            for p in stride(from: CGFloat(0), to: 24, by: 0.7) {
                XCTAssertLessThanOrEqual(Wrap.circularDistance(i, p, count: 24), 12 + 1e-5)
            }
        }
    }

    // MARK: Index geometry

    func testDotPositionsRoundTripThroughHitTesting() {
        let geometry = IndexGeometry(count: 24, width: 375, inset: 22)
        for i in 0..<24 { XCTAssertEqual(geometry.index(at: geometry.x(of: i)), i) }
    }

    func testTouchesOutsideTheEndsClampToTheFirstAndLastDot() {
        let geometry = IndexGeometry(count: 24, width: 375, inset: 22)
        XCTAssertEqual(geometry.index(at: -50), 0)
        XCTAssertEqual(geometry.index(at: 900), 23)
    }

    func testDotsAreEvenlySpacedAndFillTheWidth() {
        let g = IndexGeometry(count: 24, width: 375, inset: 22)
        XCTAssertEqual(g.x(of: 0), 22)
        XCTAssertEqual(g.x(of: 23), 375 - 22, accuracy: 1e-3)
        XCTAssertEqual(g.x(of: 5) - g.x(of: 4), g.step, accuracy: 1e-4)
    }

    func testAHalfStepTouchPicksTheNearerDot() {
        let g = IndexGeometry(count: 24, width: 375, inset: 22)
        XCTAssertEqual(g.index(at: g.x(of: 6) + g.step * 0.4), 6)
        XCTAssertEqual(g.index(at: g.x(of: 6) + g.step * 0.6), 7)
    }

    // MARK: Fisheye

    func testFisheyePeaksUnderTheFingerAndFallsOffSymmetricallyToOne() {
        XCTAssertEqual(Fisheye.scale(distance: 0, peak: 3), 3, accuracy: 1e-5)
        let samples = stride(from: CGFloat(0), through: 8, by: 0.5).map { Fisheye.scale(distance: $0, peak: 3) }
        XCTAssertTrue(zip(samples, samples.dropFirst()).allSatisfy { $0 > $1 })
        XCTAssertEqual(samples.last!, 1, accuracy: 0.01)
        XCTAssertGreaterThanOrEqual(samples.min()!, 1)
    }

    func testFisheyeNeverShrinksADot() {
        for d in stride(from: CGFloat(0), through: 24, by: 0.25) {
            XCTAssertGreaterThanOrEqual(Fisheye.scale(distance: d, peak: 2.3), 1 - 1e-6)
        }
    }
}
