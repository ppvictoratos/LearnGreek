import Foundation

// The flush is a pure function of (position, time):
//
//     shade : (p ∈ ℝ², t ∈ [0,1]) → (depth ∈ [0,1], alpha ∈ [0,1])
//
// Everything below is a small, side-effect-free function composed into that
// one. Nothing here touches UIKit, so every piece can be checked with
// properties (endpoints, monotonicity, invariants) rather than by eye.
//
// Coordinates are normalised so the screen's half-diagonal is 1: the centre
// is the drain (r = 0) and the farthest corner sits at r = 1.

typealias Vec2 = SIMD2<Float>
typealias Vec3 = SIMD3<Float>

// MARK: - Scalar helpers

enum Num {
    @inline(__always) static func clamp(_ x: Float, _ lo: Float = 0, _ hi: Float = 1) -> Float {
        min(max(x, lo), hi)
    }

    @inline(__always) static func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float {
        a + (b - a) * t
    }

    /// Hermite smoothstep: 0 below e0, 1 above e1, C¹-continuous between.
    /// Passing e0 > e1 flips it (1 below, 0 above).
    @inline(__always) static func smoothstep(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
        let t = clamp((x - e0) / (e1 - e0))
        return t * t * (3 - 2 * t)
    }

    /// Gaussian bump e^(−x²): 1 at the centre, falling off either side.
    @inline(__always) static func bump(_ x: Float) -> Float { exp(-x * x) }

    @inline(__always) static func length(_ p: Vec2) -> Float { (p.x * p.x + p.y * p.y).squareRoot() }

    @inline(__always) static func dot(_ a: Vec2, _ b: Vec2) -> Float { a.x * b.x + a.y * b.y }

    @inline(__always) static func rotate(_ p: Vec2, by angle: Float) -> Vec2 {
        let c = cos(angle), s = sin(angle)
        return Vec2(c * p.x - s * p.y, s * p.x + c * p.y)
    }
}

// MARK: - Easing

typealias Easing = (Float) -> Float

enum Ease {
    static let linear: Easing = { $0 }
    static let inCubic: Easing = { $0 * $0 * $0 }
    static let outCubic: Easing = { 1 - pow(1 - $0, 3) }
    static let inOutCubic: Easing = { $0 < 0.5 ? 4 * $0 * $0 * $0 : 1 - pow(-2 * $0 + 2, 3) / 2 }
    static let inOutSine: Easing = { 0.5 - 0.5 * cos(Float.pi * $0) }

    static let all: [Easing] = [linear, inCubic, outCubic, inOutCubic, inOutSine]
}

// MARK: - Timeline

/// A window of the global clock t ∈ [0,1] with its own easing.
struct Phase {
    let start: Float
    let end: Float
    let ease: Easing

    /// 0 before the window, 1 after it, eased in between.
    func progress(_ t: Float) -> Float { ease(Num.clamp((t - start) / (end - start))) }
}

enum Timeline {
    static let duration: TimeInterval = 3.8

    /// Water pours in from the edges and closes over the whole screen.
    static let flood = Phase(start: 0.00, end: 0.36, ease: Ease.inOutCubic)
    /// A hole opens at the drain and widens until nothing is left.
    static let drain = Phase(start: 0.58, end: 1.00, ease: Ease.inOutCubic)
    /// The old screen is pulled down while the water is rising.
    static let pull = Phase(start: 0.06, end: 0.55, ease: Ease.inCubic)

    /// Whirlpool angle (radians). Closed form of a spin that keeps speeding up:
    /// θ(t) = 2π (a·t + b·t²), so angular velocity grows linearly in t.
    static func whirlAngle(_ t: Float) -> Float { 2 * Float.pi * (0.8 * t + 5.5 * t * t) }

    static func snapshotAngle(_ t: Float) -> Float { -4 * Float.pi * pull.progress(t) }
    static func snapshotScale(_ t: Float) -> Float { Num.lerp(1, 0.02, pull.progress(t)) }
    static func snapshotAlpha(_ t: Float) -> Float { 1 - Num.smoothstep(0.38, 0.55, t) }
}

// MARK: - Colour (OKLab)

/// Interpolating in OKLab keeps lightness and hue steady between stops, so
/// deep blue → turquoise passes through believable seawater instead of the
/// muddy midpoint plain RGB mixing gives.
enum OKLab {
    @inline(__always) static func srgbToLinear(_ c: Float) -> Float {
        c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    @inline(__always) static func linearToSRGB(_ c: Float) -> Float {
        let x = Num.clamp(c)
        return x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1 / 2.4) - 0.055
    }

    static func fromLinear(_ c: Vec3) -> Vec3 {
        let l = cbrt(0.4122214708 * c.x + 0.5363325363 * c.y + 0.0514459929 * c.z)
        let m = cbrt(0.2119034982 * c.x + 0.6806995451 * c.y + 0.1073969566 * c.z)
        let s = cbrt(0.0883024619 * c.x + 0.2817188376 * c.y + 0.6299787005 * c.z)
        return Vec3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
    }

    static func toLinear(_ lab: Vec3) -> Vec3 {
        let l = pow(lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z, 3)
        let m = pow(lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z, 3)
        let s = pow(lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z, 3)
        return Vec3(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                    -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                    -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
    }

    static func fromSRGB(_ c: Vec3) -> Vec3 {
        fromLinear(Vec3(srgbToLinear(c.x), srgbToLinear(c.y), srgbToLinear(c.z)))
    }

    static func toSRGB(_ lab: Vec3) -> Vec3 {
        let c = toLinear(lab)
        return Vec3(linearToSRGB(c.x), linearToSRGB(c.y), linearToSRGB(c.z))
    }

    /// 0xRRGGBB → sRGB components in 0…1.
    static func hex(_ value: UInt32) -> Vec3 {
        Vec3(Float((value >> 16) & 0xFF), Float((value >> 8) & 0xFF), Float(value & 0xFF)) / 255
    }
}

/// Piecewise-linear gradient whose interpolation happens in OKLab.
struct Gradient {
    struct Stop {
        let position: Float
        let lab: Vec3
    }

    let stops: [Stop]

    init(srgbStops: [(position: Float, color: Vec3)]) {
        stops = srgbStops.map { Stop(position: $0.position, lab: OKLab.fromSRGB($0.color)) }
    }

    func lab(at x: Float) -> Vec3 {
        let x = Num.clamp(x, stops.first!.position, stops.last!.position)
        let upper = stops.firstIndex { $0.position >= x } ?? stops.count - 1
        guard upper > 0 else { return stops[0].lab }
        let a = stops[upper - 1], b = stops[upper]
        let t = (x - a.position) / (b.position - a.position)
        return a.lab + (b.lab - a.lab) * t
    }

    func srgb(at x: Float) -> Vec3 { OKLab.toSRGB(lab(at: x)) }

    /// `count` evenly spaced colours as packed 8-bit sRGB triplets.
    func lookupTable(count: Int) -> [UInt8] {
        (0..<count).flatMap { i -> [UInt8] in
            let c = srgb(at: Float(i) / Float(count - 1))
            return [UInt8(Num.clamp(c.x) * 255 + 0.5),
                    UInt8(Num.clamp(c.y) * 255 + 0.5),
                    UInt8(Num.clamp(c.z) * 255 + 0.5)]
        }
    }
}

enum Palette {
    /// Deep Aegean at the drain, rising through open-sea blue to the
    /// turquoise of Myrtos, then the pale white-cyan of foam on shallows.
    static let aegean = Gradient(srgbStops: [
        (0.00, OKLab.hex(0x031A4D)), // abyss
        (0.25, OKLab.hex(0x0A3D91)), // deep Aegean blue
        (0.50, OKLab.hex(0x0E7FC4)), // blue–cyan mix
        (0.75, OKLab.hex(0x19C2CF)), // Myrtos turquoise
        (1.00, OKLab.hex(0xE2FBFA)), // foam
    ])
}

// MARK: - Water surface

enum Surface {
    struct Wave {
        let direction: Vec2
        let k: Float          // wavenumber 2π/λ
        let omega: Float      // angular frequency
        let amplitude: Float
    }

    static let gravity: Float = 1.8
    static let goldenAngle: Float = 2.39996323

    /// Deep-water dispersion relation ω = √(g·k): short waves travel faster
    /// in time than long ones, which is what gives water its shimmer.
    static func omega(k: Float) -> Float { (gravity * k).squareRoot() }

    /// Five waves: golden-angle headings so no two line up, wavelengths in a
    /// geometric series, amplitudes decaying like a natural spectrum.
    static let waves: [Wave] = (0..<5).map { i in
        let n = Float(i)
        let k = 2 * Float.pi / (0.9 * pow(0.6, n))
        let heading = n * goldenAngle
        return Wave(direction: Vec2(cos(heading), sin(heading)),
                    k: k, omega: omega(k: k), amplitude: pow(0.62, n))
    }

    static let totalAmplitude: Float = waves.reduce(0) { $0 + $1.amplitude }

    /// Surface height in −1…1: a normalised sum of travelling sines.
    static func height(_ p: Vec2, time: Float) -> Float {
        waves.reduce(0) { sum, w in
            sum + w.amplitude * sin(w.k * Num.dot(w.direction, p) - w.omega * time)
        } / totalAmplitude
    }

    struct Ray {
        let direction: Vec2
        let k: Float
        let omega: Float
    }

    static let rays: [Ray] = (0..<4).map { i in
        let n = Float(i)
        let heading = 0.4 + 1.3 * n
        return Ray(direction: Vec2(cos(heading), sin(heading)),
                   k: 2 * Float.pi / (0.34 - 0.045 * n), omega: 0.9 * (1 + n))
    }

    /// One bright ridge where sin(phase) crosses zero, sharpened to the 8th power.
    @inline(__always) static func ridge(_ ray: Ray, _ p: Vec2, _ time: Float, _ warp: Float) -> Float {
        let phase = ray.k * Num.dot(ray.direction, p) + ray.omega * time + 2.2 * warp
        let r = 1 - abs(sin(phase))
        let r2 = r * r, r4 = r2 * r2
        return r4 * r4
    }

    /// Caustic network: the geometric mean of ridge pairs lights up only where
    /// two ridges cross, giving the drifting web of light on shallow water.
    static func caustic(_ p: Vec2, time: Float, warp: Float) -> Float {
        let a = (ridge(rays[0], p, time, warp) * ridge(rays[1], p, time, warp)).squareRoot()
        let b = (ridge(rays[2], p, time, warp) * ridge(rays[3], p, time, warp)).squareRoot()
        return Num.clamp(a + b)
    }
}

// MARK: - Coverage (where there is water)

enum Coverage {
    static let arms: Float = 3
    static let softness: Float = 0.06
    /// The front starts beyond the farthest corner (r = 1) and ends behind the centre.
    static let overshoot: Float = 1.45
    static let undershoot: Float = -0.45

    /// Bends the water's edge into `arms` spiral arms (Archimedean-style: the
    /// angular term sweeps outward as r grows).
    @inline(__always) static func wobble(r: Float, theta: Float, phase: Float) -> Float {
        0.22 * sin(arms * theta - 6 * r + phase)
    }

    /// Signed distance-like value: > 0 where the incoming water has arrived.
    static func floodEdge(r: Float, theta: Float, t: Float) -> Float {
        let front = Num.lerp(overshoot, undershoot, Timeline.flood.progress(t))
        return r - front + wobble(r: r, theta: theta, phase: Timeline.whirlAngle(t))
    }

    /// Signed distance-like value: > 0 inside the hole the drain has opened.
    static func holeEdge(r: Float, theta: Float, t: Float) -> Float {
        let radius = Num.lerp(undershoot, overshoot, Timeline.drain.progress(t))
        return radius - r + wobble(r: r, theta: theta, phase: 1.9 - 0.7 * Timeline.whirlAngle(t))
    }

    @inline(__always) static func edge(_ x: Float) -> Float { Num.smoothstep(-softness, softness, x) }

    /// 0 = no water, 1 = fully water. Clear at t = 0, solid mid-flush, clear at t = 1.
    static func covered(r: Float, theta: Float, t: Float) -> Float {
        edge(floodEdge(r: r, theta: theta, t: t)) * (1 - edge(holeEdge(r: r, theta: theta, t: t)))
    }

    /// Foam rides both moving edges: the rising front and the rim of the drain.
    static func foam(r: Float, theta: Float, t: Float) -> Float {
        let flood = floodEdge(r: r, theta: theta, t: t)
        let hole = holeEdge(r: r, theta: theta, t: t)
        let atFront = Num.bump(flood / 0.1) * (1 - edge(hole))
        let atRim = Num.bump(hole / 0.1) * edge(flood)
        return Num.clamp(atFront + atRim)
    }
}

// MARK: - The shader

struct Shade {
    let depth: Float   // palette coordinate, 0 = abyss … 1 = foam
    let alpha: Float
}

enum Water {
    static func shade(_ p: Vec2, t: Float) -> Shade {
        let r = Num.length(p)
        let theta = atan2(p.y, p.x)
        let cover = Coverage.covered(r: r, theta: theta, t: t)
        guard cover > 0.002 else { return Shade(depth: 0, alpha: 0) }

        let whirl = Timeline.whirlAngle(t)
        // Differential rotation: the closer to the drain, the faster the water
        // turns. Shearing the wave field this way is what draws the spiral.
        let q = Num.rotate(p, by: whirl / (1 + 5 * r))
        let time = t * Float(Timeline.duration)

        let height = Surface.height(q, time: time)
        let caustics = Surface.caustic(q, time: time, warp: height)
        let arms = 0.5 + 0.5 * sin(Coverage.arms * theta - 9 * r + whirl)

        let throat = 1 - Num.smoothstep(0, 1.1, r)                    // 1 at the drain
        let shallows = 0.35 + 0.65 * Num.smoothstep(0.05, 0.9, r)     // light plays on the edges
        let body = 0.62 - 0.46 * throat + 0.12 * height + 0.14 * (arms - 0.5)
        let lit = body + 0.30 * caustics * shallows
        let foam = Coverage.foam(r: r, theta: theta, t: t)

        return Shade(depth: Num.clamp(Num.lerp(lit, 1, 0.9 * foam)),
                     alpha: Num.clamp(cover * (0.94 + 0.06 * foam)))
    }
}

// MARK: - Rasteriser

struct WaterRenderer {
    static let lutSize = 512

    let width: Int
    let height: Int
    private let lut: [UInt8]

    init(width: Int, height: Int, gradient: Gradient = Palette.aegean) {
        self.width = width
        self.height = height
        self.lut = gradient.lookupTable(count: Self.lutSize)
    }

    /// Writes premultiplied RGBA for time `t` into `out` (4·width·height bytes).
    func fill(_ out: UnsafeMutablePointer<UInt8>, t: Float) {
        let halfDiagonal = (Float(width * width + height * height)).squareRoot() / 2
        let cx = Float(width) / 2, cy = Float(height) / 2
        for y in 0..<height {
            for x in 0..<width {
                let p = Vec2((Float(x) + 0.5 - cx) / halfDiagonal, (Float(y) + 0.5 - cy) / halfDiagonal)
                let shade = Water.shade(p, t: t)
                let c = Int(shade.depth * Float(Self.lutSize - 1) + 0.5) * 3
                let o = 4 * (y * width + x)
                out[o] = UInt8(Float(lut[c]) * shade.alpha)
                out[o + 1] = UInt8(Float(lut[c + 1]) * shade.alpha)
                out[o + 2] = UInt8(Float(lut[c + 2]) * shade.alpha)
                out[o + 3] = UInt8(shade.alpha * 255 + 0.5)
            }
        }
    }

    func pixels(t: Float) -> [UInt8] {
        var buffer = [UInt8](repeating: 0, count: 4 * width * height)
        buffer.withUnsafeMutableBufferPointer { fill($0.baseAddress!, t: t) }
        return buffer
    }
}
