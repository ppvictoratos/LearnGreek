import XCTest
@testable import LearnGreek

/// The marble is a pure function on a torus, so its guarantees are properties:
/// bounded, deterministic, seamlessly tileable, and the right colour for each theme.
final class LGMarbleTests: XCTestCase {

    private func luminance(_ c: Vec3) -> Float { 0.2126 * c.x + 0.7152 * c.y + 0.0722 * c.z }

    // MARK: Hash & noise

    func testHashIsDeterministicBoundedAndSeedSensitive() {
        for x in -3...3 {
            for y in -3...3 {
                let h = Hash.unit(x, y, seed: 7)
                XCTAssertTrue((0..<1).contains(h))
                XCTAssertEqual(h, Hash.unit(x, y, seed: 7))
            }
        }
        XCTAssertNotEqual(Hash.unit(1, 2, seed: 7), Hash.unit(1, 2, seed: 8))
    }

    func testHashLooksUniform() {
        let values = (0..<40).flatMap { x in (0..<40).map { y in Hash.unit(x, y, seed: 3) } }
        let mean = values.reduce(0, +) / Float(values.count)
        XCTAssertEqual(mean, 0.5, accuracy: 0.03)
    }

    func testValueNoiseStaysInUnitRangeAndRepeatsEveryPeriod() {
        for period in [2, 3, 8] {
            for u in stride(from: Float(0), to: 1, by: 0.137) {
                for v in stride(from: Float(0), to: 1, by: 0.171) {
                    let n = Noise.value(u, v, period: period, seed: 5)
                    XCTAssertTrue((0...1).contains(n))
                    XCTAssertEqual(n, Noise.value(u + 1, v, period: period, seed: 5), accuracy: 1e-4)
                    XCTAssertEqual(n, Noise.value(u, v + 1, period: period, seed: 5), accuracy: 1e-4)
                }
            }
        }
    }

    func testFractalNoiseIsNormalisedAndPeriodic() {
        for u in stride(from: Float(0), to: 1, by: 0.19) {
            for v in stride(from: Float(0), to: 1, by: 0.23) {
                let f = Noise.fbm(u, v, octaves: 5, basePeriod: 2, seed: 9)
                XCTAssertTrue((0...1).contains(f))
                XCTAssertEqual(f, Noise.fbm(u + 1, v + 1, octaves: 5, basePeriod: 2, seed: 9), accuracy: 1e-3)
            }
        }
    }

    // MARK: Veins

    func testRidgeIsOneOnTheVeinAndFallsAwayFromIt() {
        XCTAssertEqual(MarbleField.ridge(0, power: 18), 1, accuracy: 1e-6)
        XCTAssertLessThan(MarbleField.ridge(0.4, power: 18), MarbleField.ridge(0.1, power: 18))
        XCTAssertLessThan(MarbleField.ridge(Float.pi, power: 18), 1e-6)  // far from a vein
    }

    func testRidgePowerMatchesRepeatedMultiplication() {
        let phase: Float = 0.7
        let base = 1 - abs(sin(phase * 0.5))
        XCTAssertEqual(MarbleField.ridge(phase, power: 18), pow(base, 18), accuracy: 1e-6)
        XCTAssertEqual(MarbleField.ridge(phase, power: 60), pow(base, 60), accuracy: 1e-6)
    }

    func testFieldSamplesAreBoundedAndTile() {
        for u in stride(from: Float(0), to: 1, by: 0.11) {
            for v in stride(from: Float(0), to: 1, by: 0.13) {
                let a = MarbleField.sample(u, v, seed: 7)
                for x in [a.cloud, a.vein, a.second, a.hairline] { XCTAssertTrue((0...1).contains(x)) }
                let b = MarbleField.sample(u + 1, v + 1, seed: 7)
                XCTAssertEqual(a.vein, b.vein, accuracy: 1e-2)
                XCTAssertEqual(a.cloud, b.cloud, accuracy: 1e-3)
            }
        }
    }

    func testTextureWrapsExactlyAtTheEdgesSoTilesHaveNoSeam() {
        // u = 0 and u = 1 are the same point on the torus, so the colour must
        // match exactly (thin veins change a lot between neighbouring pixels,
        // so comparing nearby points would be the wrong test).
        for style in [MarbleStyle.white, MarbleStyle.black] {
            for t in stride(from: Float(0), to: 1, by: 0.05) {
                for (a, b) in [(style.color(u: 0, v: t), style.color(u: 1, v: t)),
                               (style.color(u: t, v: 0), style.color(u: t, v: 1))] {
                    XCTAssertEqual(a.x, b.x, accuracy: 5e-3)
                    XCTAssertEqual(a.y, b.y, accuracy: 5e-3)
                    XCTAssertEqual(a.z, b.z, accuracy: 5e-3)
                }
            }
        }
    }

    // MARK: Colour

    func testWhiteMarbleIsBrightAndBlackMarbleIsDark() {
        func mean(_ style: MarbleStyle) -> Float {
            let px = MarbleRenderer.pixels(style: style, size: 48)
            var sum: Float = 0
            for i in stride(from: 0, to: px.count, by: 4) {
                sum += luminance(Vec3(Float(px[i]), Float(px[i + 1]), Float(px[i + 2])) / 255)
            }
            return sum / Float(px.count / 4)
        }
        XCTAssertGreaterThan(mean(.white), 0.80)
        XCTAssertLessThan(mean(.black), 0.15)
    }

    func testBlackMarbleCarriesUmbreonBlueVeinsWhiteMarbleDoesNot() {
        func maxBlueLead(_ style: MarbleStyle) -> Float {
            let px = MarbleRenderer.pixels(style: style, size: 96)
            return stride(from: 0, to: px.count, by: 4).map { Float(px[$0 + 2]) / 255 - Float(px[$0]) / 255 }.max()!
        }
        XCTAssertGreaterThan(maxBlueLead(.black), 0.12)
        XCTAssertLessThan(maxBlueLead(.white), 0.15)
    }

    func testBlackMarbleHasBrightWhiteVeins() {
        let px = MarbleRenderer.pixels(style: .black, size: 96)
        let brightest = stride(from: 0, to: px.count, by: 4).map { px[$0] }.max()!
        XCTAssertGreaterThan(brightest, 70)
    }

    func testRenderedTilesAreOpaqueAndDeterministic() {
        let a = MarbleRenderer.pixels(style: .white, size: 32)
        XCTAssertEqual(a, MarbleRenderer.pixels(style: .white, size: 32))
        XCTAssertTrue(stride(from: 3, to: a.count, by: 4).allSatisfy { a[$0] == 255 })
        XCTAssertNotEqual(a, MarbleRenderer.pixels(style: .black, size: 32))
    }

    func testBarAverageColoursMatchTheRealMarble() {
        for dark in [false, true] {
            let px = MarbleRenderer.pixels(style: MarbleTextures.style(dark: dark), size: 96)
            var sum = Vec3(0, 0, 0)
            for i in stride(from: 0, to: px.count, by: 4) { sum += Vec3(Float(px[i]), Float(px[i + 1]), Float(px[i + 2])) / 255 }
            let mean = sum / Float(px.count / 4)
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            MarbleTextures.averageColor(dark: dark).getRed(&r, green: &g, blue: &b, alpha: &a)
            XCTAssertEqual(Float(r), mean.x, accuracy: 0.06)
            XCTAssertEqual(Float(g), mean.y, accuracy: 0.06)
            XCTAssertEqual(Float(b), mean.z, accuracy: 0.06)
        }
    }

    // MARK: Texture cache

    func testTexturesAreCachedAndSizedForSeamlessTiling() {
        let a = MarbleTextures.textureImage(dark: false)
        XCTAssertTrue(a === MarbleTextures.textureImage(dark: false), "rendered once, then cached")
        XCTAssertEqual(a.size.width, CGFloat(MarbleTextures.tilePixels) / MarbleTextures.tileScale, accuracy: 0.5)
        XCTAssertEqual(a.size.width, a.size.height)
        XCTAssertFalse(a === MarbleTextures.textureImage(dark: true))
    }
}
