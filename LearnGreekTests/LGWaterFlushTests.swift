import XCTest
@testable import LearnGreek

/// The flush is a composition of pure functions, so most of it can be pinned
/// down with properties: endpoints, monotonicity, invariants, round trips.
final class LGWaterFlushTests: XCTestCase {

    /// n evenly spaced points covering [0, 1] inclusive.
    private func unitSamples(_ n: Int = 101) -> [Float] { (0..<n).map { Float($0) / Float(n - 1) } }

    /// A polar sample grid over the unit disk (the whole normalised screen).
    private var diskSamples: [(r: Float, theta: Float)] {
        stride(from: Float(0), through: 1, by: 0.1).flatMap { r in
            stride(from: Float(0), to: 2 * .pi, by: .pi / 6).map { (r: r, theta: $0) }
        }
    }

    // MARK: Scalars & easing

    func testSmoothstepFixesItsEndpointsAndNeverDecreases() {
        XCTAssertEqual(Num.smoothstep(0.2, 0.8, 0.1), 0)
        XCTAssertEqual(Num.smoothstep(0.2, 0.8, 0.9), 1)
        let values = unitSamples().map { Num.smoothstep(0.2, 0.8, $0) }
        XCTAssertEqual(values.first, 0)
        XCTAssertEqual(values.last, 1)
        XCTAssertTrue(zip(values, values.dropFirst()).allSatisfy { $0 <= $1 })
    }

    func testReversedSmoothstepFlips() {
        XCTAssertEqual(Num.smoothstep(0.8, 0.2, 0.1), 1)
        XCTAssertEqual(Num.smoothstep(0.8, 0.2, 0.9), 0)
    }

    func testEveryEasingStartsAtZeroEndsAtOneAndNeverGoesBackwards() {
        for ease in Ease.all {
            let values = unitSamples().map(ease)
            XCTAssertEqual(values.first!, 0, accuracy: 1e-6)
            XCTAssertEqual(values.last!, 1, accuracy: 1e-6)
            XCTAssertTrue(zip(values, values.dropFirst()).allSatisfy { $0 <= $1 + 1e-6 })
        }
    }

    func testRotationPreservesLengthAndComposes() {
        let p = Vec2(0.3, -0.7)
        XCTAssertEqual(Num.length(Num.rotate(p, by: 1.234)), Num.length(p), accuracy: 1e-5)
        let twice = Num.rotate(Num.rotate(p, by: 0.4), by: 0.9)
        let once = Num.rotate(p, by: 1.3)
        XCTAssertEqual(twice.x, once.x, accuracy: 1e-5)
        XCTAssertEqual(twice.y, once.y, accuracy: 1e-5)
    }

    // MARK: Colour

    func testOKLabRoundTripsSRGB() {
        for r in stride(from: Float(0), through: 1, by: 0.25) {
            for g in stride(from: Float(0), through: 1, by: 0.25) {
                for b in stride(from: Float(0), through: 1, by: 0.25) {
                    let c = Vec3(r, g, b)
                    let back = OKLab.toSRGB(OKLab.fromSRGB(c))
                    XCTAssertEqual(back.x, c.x, accuracy: 2e-3)
                    XCTAssertEqual(back.y, c.y, accuracy: 2e-3)
                    XCTAssertEqual(back.z, c.z, accuracy: 2e-3)
                }
            }
        }
    }

    func testOKLabPutsWhiteAtOneAndBlackAtZeroWithNoChroma() {
        let white = OKLab.fromSRGB(Vec3(1, 1, 1)), black = OKLab.fromSRGB(Vec3(0, 0, 0))
        XCTAssertEqual(white.x, 1, accuracy: 1e-3)
        XCTAssertEqual(white.y, 0, accuracy: 2e-3)
        XCTAssertEqual(white.z, 0, accuracy: 2e-3)
        XCTAssertEqual(black.x, 0, accuracy: 1e-3)
    }

    func testGradientHitsItsFirstAndLastStopsExactly() {
        let g = Palette.aegean
        XCTAssertEqual(g.lab(at: 0), g.stops.first!.lab)
        XCTAssertEqual(g.lab(at: 1), g.stops.last!.lab)
        XCTAssertEqual(g.lab(at: -5), g.stops.first!.lab)  // clamped
        XCTAssertEqual(g.lab(at: 9), g.stops.last!.lab)
    }

    func testPaletteGetsMonotonicallyLighterFromAbyssToFoam() {
        let lightness = unitSamples(257).map { Palette.aegean.lab(at: $0).x }
        XCTAssertTrue(zip(lightness, lightness.dropFirst()).allSatisfy { $0 <= $1 + 1e-6 })
    }

    func testPaletteIsDeepBlueThroughMyrtosTurquoise() {
        let deep = Palette.aegean.srgb(at: 0.25)
        XCTAssertGreaterThan(deep.z, deep.y)
        XCTAssertGreaterThan(deep.y, deep.x)          // blue-dominant, no red
        let myrtos = Palette.aegean.srgb(at: 0.75)
        XCTAssertGreaterThan(myrtos.y, myrtos.x + 0.4) // green and blue far above red: cyan
        XCTAssertGreaterThan(myrtos.z, myrtos.x + 0.4)
        XCTAssertEqual(myrtos.y, myrtos.z, accuracy: 0.12) // balanced: turquoise, not sky or lime
    }

    func testLookupTableMatchesTheGradient() {
        let lut = Palette.aegean.lookupTable(count: 64)
        XCTAssertEqual(lut.count, 64 * 3)
        let end = Palette.aegean.srgb(at: 1)
        XCTAssertEqual(Float(lut[63 * 3]) / 255, end.x, accuracy: 0.01)
        XCTAssertEqual(Float(lut[63 * 3 + 2]) / 255, end.z, accuracy: 0.01)
    }

    // MARK: Waves

    func testDeepWaterDispersionRelation() {
        // ω = √(g·k)  ⇒  quadrupling k doubles ω.
        let k: Float = 3.7
        XCTAssertEqual(Surface.omega(k: 4 * k) / Surface.omega(k: k), 2, accuracy: 1e-5)
    }

    func testWavelengthsShrinkGeometricallyAndHeadingsNeverRepeat() {
        let ks = Surface.waves.map(\.k)
        XCTAssertTrue(zip(ks, ks.dropFirst()).allSatisfy { $1 > $0 })
        let ratios = zip(ks, ks.dropFirst()).map { $1 / $0 }
        ratios.forEach { XCTAssertEqual($0, 1 / 0.6, accuracy: 1e-4) }
        for (i, a) in Surface.waves.enumerated() {
            for b in Surface.waves[(i + 1)...] {
                XCTAssertLessThan(abs(Num.dot(a.direction, b.direction)), 0.999)
            }
        }
    }

    func testSurfaceHeightStaysWithinUnitBounds() {
        for t in unitSamples(12) {
            for x in stride(from: Float(-1), through: 1, by: 0.25) {
                for y in stride(from: Float(-1), through: 1, by: 0.25) {
                    XCTAssertLessThanOrEqual(abs(Surface.height(Vec2(x, y), time: t * 3)), 1 + 1e-5)
                }
            }
        }
    }

    func testCausticsAreBounded() {
        for x in stride(from: Float(-1), through: 1, by: 0.1) {
            for y in stride(from: Float(-1), through: 1, by: 0.1) {
                let c = Surface.caustic(Vec2(x, y), time: 1.3, warp: 0.4)
                XCTAssertGreaterThanOrEqual(c, 0)
                XCTAssertLessThanOrEqual(c, 1)
            }
        }
    }

    // MARK: Timeline

    func testPhasesStartAtZeroAndEndAtOne() {
        for phase in [Timeline.flood, Timeline.drain, Timeline.pull] {
            XCTAssertEqual(phase.progress(phase.start - 0.1), 0)
            XCTAssertEqual(phase.progress(phase.end + 0.1), 1)
        }
    }

    func testSymmetricPhasesAreHalfwayAtTheirMidpoint() {
        // flood and drain ease in *and* out, so they are symmetric about the middle.
        for phase in [Timeline.flood, Timeline.drain] {
            XCTAssertEqual(phase.progress((phase.start + phase.end) / 2), 0.5, accuracy: 0.01)
        }
    }

    func testThePullAcceleratesLikeThingsFallingIn() {
        // ease-in: still slow at the midpoint (1/8 of the way), not halfway.
        let mid = Timeline.pull.progress((Timeline.pull.start + Timeline.pull.end) / 2)
        XCTAssertEqual(mid, 0.125, accuracy: 0.01)
    }

    func testFloodFinishesBeforeTheDrainBegins() {
        XCTAssertLessThan(Timeline.flood.end, Timeline.drain.start)
    }

    func testWhirlAccelerates() {
        let angle = unitSamples().map(Timeline.whirlAngle)
        let speed = zip(angle, angle.dropFirst()).map { $1 - $0 }
        XCTAssertTrue(zip(speed, speed.dropFirst()).allSatisfy { $1 > $0 })
    }

    func testOldScreenIsFullyGoneBeforeTheDrainOpens() {
        XCTAssertEqual(Timeline.snapshotAlpha(0), 1)
        XCTAssertEqual(Timeline.snapshotAlpha(Timeline.drain.start), 0)
        XCTAssertEqual(Timeline.snapshotScale(0), 1, accuracy: 1e-6)
        XCTAssertLessThan(Timeline.snapshotScale(Timeline.pull.end), 0.05)
    }

    // MARK: Coverage

    func testNoWaterAtTheStartAndNoWaterAtTheEnd() {
        for s in diskSamples {
            XCTAssertEqual(Coverage.covered(r: s.r, theta: s.theta, t: 0), 0, accuracy: 1e-6)
            XCTAssertEqual(Coverage.covered(r: s.r, theta: s.theta, t: 1), 0, accuracy: 1e-6)
        }
    }

    func testWaterCoversEveryPointOnceTheFloodIsComplete() {
        let t = (Timeline.flood.end + Timeline.drain.start) / 2
        for s in diskSamples {
            XCTAssertEqual(Coverage.covered(r: s.r, theta: s.theta, t: t), 1, accuracy: 1e-6)
        }
    }

    func testCoverageAndFoamStayInUnitRange() {
        for t in unitSamples(41) {
            for s in diskSamples {
                let c = Coverage.covered(r: s.r, theta: s.theta, t: t)
                let f = Coverage.foam(r: s.r, theta: s.theta, t: t)
                XCTAssertTrue((0...1).contains(c))
                XCTAssertTrue((0...1).contains(f))
            }
        }
    }

    func testTheFloodArrivesAtTheEdgesBeforeTheDrain() {
        // Water reaches the far corner earlier than it reaches the drain.
        func firstCovered(at r: Float) -> Float? {
            unitSamples(400).first { Coverage.covered(r: r, theta: 0, t: $0) > 0.5 }
        }
        XCTAssertLessThan(firstCovered(at: 1)!, firstCovered(at: 0.05)!)
    }

    func testTheDrainOpensAtTheCentreBeforeTheEdges() {
        func firstClear(at r: Float) -> Float? {
            let mid = (Timeline.flood.end + Timeline.drain.start) / 2
            return unitSamples(400).first { $0 > mid && Coverage.covered(r: r, theta: 0, t: $0) < 0.5 }
        }
        XCTAssertLessThan(firstClear(at: 0.05)!, firstClear(at: 1)!)
    }

    // MARK: Shader & rasteriser

    func testShadeIsTransparentWhereThereIsNoWater() {
        let s = Water.shade(Vec2(0.4, 0.2), t: 0)
        XCTAssertEqual(s.alpha, 0)
    }

    func testShadeStaysInRange() {
        for t in unitSamples(21) {
            for s in diskSamples {
                let p = Vec2(s.r * cos(s.theta), s.r * sin(s.theta))
                let shade = Water.shade(p, t: t)
                XCTAssertTrue((0...1).contains(shade.depth))
                XCTAssertTrue((0...1).contains(shade.alpha))
            }
        }
    }

    func testDrainIsDeeperThanTheShallowsWhenFlooded() {
        let t = (Timeline.flood.end + Timeline.drain.start) / 2
        let centre = Water.shade(Vec2(0.02, 0), t: t).depth
        let rim = Water.shade(Vec2(0.85, 0), t: t).depth
        XCTAssertLessThan(centre, rim)
    }

    func testRendererStartsAndEndsTransparentAndFloodsOpaque() {
        let renderer = WaterRenderer(width: 48, height: 104)
        let alphas: (Float) -> [UInt8] = { t in
            let px = renderer.pixels(t: t)
            return stride(from: 3, to: px.count, by: 4).map { px[$0] }
        }
        XCTAssertTrue(alphas(0).allSatisfy { $0 == 0 })
        XCTAssertTrue(alphas(1).allSatisfy { $0 == 0 })
        XCTAssertTrue(alphas((Timeline.flood.end + Timeline.drain.start) / 2).allSatisfy { $0 >= 215 })
    }

    func testPixelsArePremultiplied() {
        let renderer = WaterRenderer(width: 48, height: 104)
        for t in [Float(0.2), 0.45, 0.8] {
            let px = renderer.pixels(t: t)
            for i in stride(from: 0, to: px.count, by: 4) {
                XCTAssertLessThanOrEqual(px[i], px[i + 3])
                XCTAssertLessThanOrEqual(px[i + 1], px[i + 3])
                XCTAssertLessThanOrEqual(px[i + 2], px[i + 3])
            }
        }
    }

    func testRenderingIsDeterministic() {
        let renderer = WaterRenderer(width: 32, height: 64)
        XCTAssertEqual(renderer.pixels(t: 0.5), renderer.pixels(t: 0.5))
        XCTAssertNotEqual(renderer.pixels(t: 0.5), renderer.pixels(t: 0.51))  // and it moves
    }

    func testFloodedWaterReadsAsSeaNotAsPaint() {
        let renderer = WaterRenderer(width: 48, height: 104)
        let px = renderer.pixels(t: (Timeline.flood.end + Timeline.drain.start) / 2)
        var r = 0.0, g = 0.0, b = 0.0
        let n = Double(px.count / 4)
        for i in stride(from: 0, to: px.count, by: 4) {
            r += Double(px[i]); g += Double(px[i + 1]); b += Double(px[i + 2])
        }
        XCTAssertGreaterThan(b / n, r / n + 40)   // blue far above red
        XCTAssertGreaterThan(g / n, r / n + 15)   // and green above red: blue-cyan
    }

    func testOneFrameFitsInAFrameBudget() {
        let renderer = WaterRenderer(width: 96, height: 208)
        var buffer = [UInt8](repeating: 0, count: 4 * 96 * 208)
        let start = CFAbsoluteTimeGetCurrent()
        buffer.withUnsafeMutableBufferPointer { renderer.fill($0.baseAddress!, t: 0.45) }
        XCTAssertLessThan(CFAbsoluteTimeGetCurrent() - start, 0.08)
    }

    // MARK: Driver

    func testFlushAddsABlockingOverlayAndRemovesItWhenDone() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 375, height: 812))
        let root = UIViewController()
        window.rootViewController = root
        window.makeKeyAndVisible()
        let snapshot = UIView(frame: root.view.bounds)
        let done = expectation(description: "flush finished")

        FlushAnimator.flush(in: root.view, snapshot: snapshot) { done.fulfill() }

        let overlay = root.view.subviews.first { $0.accessibilityIdentifier == "sentenceBuilder.flushAnimation" }
        XCTAssertNotNil(overlay)
        XCTAssertTrue(overlay?.isUserInteractionEnabled ?? false, "taps are swallowed while it plays")
        XCTAssertTrue(snapshot.isDescendant(of: overlay!))

        wait(for: [done], timeout: FlushAnimator.totalDuration + 4)
        XCTAssertNil(overlay?.superview, "overlay is removed afterwards")
    }

    func testTotalDurationFeelsLikeAMomentNotATrap() {
        XCTAssertGreaterThanOrEqual(FlushAnimator.totalDuration, 2)
        XCTAssertLessThanOrEqual(FlushAnimator.totalDuration, 4.5)
    }
}
