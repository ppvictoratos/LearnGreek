import UIKit

// Procedural marble, as pure functions of (u, v) on the unit torus.
//
//     sample : (u, v ∈ [0,1)) → (cloud, vein, second, hairline)
//
// Every noise lattice wraps with its own period and every vein phase uses
// integer frequencies, so the texture tiles seamlessly in both directions and
// can be used as a repeating background colour with no visible seams.

// MARK: - Hash & noise

enum Hash {
    /// Integer lattice hash → [0, 1).
    @inline(__always) static func unit(_ x: Int, _ y: Int, seed: UInt32) -> Float {
        var h = UInt32(truncatingIfNeeded: x) &* 374_761_393
            &+ UInt32(truncatingIfNeeded: y) &* 668_265_263
            &+ seed &* 2_246_822_519
        h = (h ^ (h >> 13)) &* 1_274_126_177
        h ^= h >> 16
        return Float(h & 0xFF_FFFF) / Float(0x100_0000)
    }
}

enum Noise {
    /// Perlin's quintic fade: C² continuous, so the value noise has no visible grid.
    @inline(__always) static func quintic(_ t: Float) -> Float { t * t * t * (t * (t * 6 - 15) + 10) }

    @inline(__always) static func wrap(_ i: Int, _ period: Int) -> Int { ((i % period) + period) % period }

    /// Value noise in [0,1] that repeats every `period` lattice cells across the unit square.
    static func value(_ u: Float, _ v: Float, period: Int, seed: UInt32) -> Float {
        let x = u * Float(period), y = v * Float(period)
        let x0 = Int(x.rounded(.down)), y0 = Int(y.rounded(.down))
        let fx = quintic(x - Float(x0)), fy = quintic(y - Float(y0))
        @inline(__always) func corner(_ i: Int, _ j: Int) -> Float {
            Hash.unit(wrap(x0 + i, period), wrap(y0 + j, period), seed: seed)
        }
        let top = Num.lerp(corner(0, 0), corner(1, 0), fx)
        let bottom = Num.lerp(corner(0, 1), corner(1, 1), fx)
        return Num.lerp(top, bottom, fy)
    }

    /// Fractal sum of octaves: the period doubles and the amplitude halves each
    /// octave, and the result is normalised back into [0,1].
    static func fbm(_ u: Float, _ v: Float, octaves: Int, basePeriod: Int, seed: UInt32) -> Float {
        var sum: Float = 0, amplitude: Float = 0.5, norm: Float = 0, period = basePeriod
        for octave in 0..<octaves {
            sum += amplitude * value(u, v, period: period, seed: seed &+ UInt32(octave) &* 977)
            norm += amplitude
            amplitude *= 0.5
            period *= 2
        }
        return sum / norm
    }
}

// MARK: - Vein field

enum MarbleField {
    struct Sample {
        let cloud: Float      // soft tonal variation, 0…1
        let vein: Float       // main veins, 0…1
        let second: Float     // finer, secondary veins, 0…1
        let hairline: Float   // hairline cracks, 0…1
    }

    /// A thin bright ridge where sin(phase/2) crosses zero. Half the phase
    /// keeps |sin| periodic for any integer lattice frequency.
    @inline(__always) static func ridge(_ phase: Float, power: Int) -> Float {
        var r = 1 - abs(sin(phase * 0.5))
        var out: Float = 1
        var p = power
        while p > 0 {            // r^power by repeated squaring
            if p & 1 == 1 { out *= r }
            r *= r
            p >>= 1
        }
        return out
    }

    static func sample(_ u: Float, _ v: Float, seed: UInt32) -> Sample {
        let twoPi = 2 * Float.pi
        let cloud = Noise.fbm(u, v, octaves: 4, basePeriod: 3, seed: seed)
        // The warp field bends the veins; this is what makes straight stripes
        // read as stone instead of wallpaper.
        let warp = Noise.fbm(u, v, octaves: 5, basePeriod: 2, seed: seed &+ 101) - 0.5
        let presence = Num.smoothstep(0.30, 0.70, Noise.fbm(u, v, octaves: 3, basePeriod: 2, seed: seed &+ 202))

        let main = ridge(twoPi * (2 * u + v) + 14 * warp, power: 18) * presence
        let second = ridge(twoPi * (-3 * u + 5 * v) + 9 * warp, power: 40) * (0.35 + 0.65 * (1 - presence))
        let hair = ridge(twoPi * (7 * u + 4 * v) + 5 * warp, power: 60)
        return Sample(cloud: cloud, vein: Num.clamp(main), second: Num.clamp(second), hairline: Num.clamp(hair))
    }
}

// MARK: - Styles

struct MarbleStyle {
    let base: Gradient          // tone by `cloud`
    /// `base` sampled once into sRGB so the per-pixel work is a table lookup.
    let baseTable: [Vec3]
    let vein: Vec3              // main vein colour (sRGB)
    let veinStrength: Float
    let second: Vec3            // secondary vein colour (sRGB)
    let secondStrength: Float
    let hairline: Vec3
    let hairlineStrength: Float
    let seed: UInt32

    init(base: Gradient, vein: Vec3, veinStrength: Float, second: Vec3, secondStrength: Float,
         hairline: Vec3, hairlineStrength: Float, seed: UInt32) {
        self.base = base
        self.baseTable = (0..<256).map { base.srgb(at: Float($0) / 255) }
        self.vein = vein; self.veinStrength = veinStrength
        self.second = second; self.secondStrength = secondStrength
        self.hairline = hairline; self.hairlineStrength = hairlineStrength
        self.seed = seed
    }

    /// Grecian white marble: warm milky white, grey-blue veins, faint warm cracks.
    static let white = MarbleStyle(
        base: Gradient(srgbStops: [
            (0.0, OKLab.hex(0xE7E4DD)),
            (0.5, OKLab.hex(0xF5F3EE)),
            (1.0, OKLab.hex(0xFFFFFF)),
        ]),
        vein: OKLab.hex(0x8E98A8), veinStrength: 0.62,
        second: OKLab.hex(0x9FB4CC), secondStrength: 0.34,
        hairline: OKLab.hex(0xB8B0A2), hairlineStrength: 0.30,
        seed: 7)

    /// Greek black marble: near-black with cool white veins and a second set of
    /// veins that glow Umbreon blue.
    static let black = MarbleStyle(
        base: Gradient(srgbStops: [
            (0.0, OKLab.hex(0x030406)),
            (0.5, OKLab.hex(0x0A0D12)),
            (1.0, OKLab.hex(0x161C26)),
        ]),
        vein: OKLab.hex(0xD3DDEC), veinStrength: 0.42,
        second: OKLab.hex(0x3D9BFF), secondStrength: 0.34,
        hairline: OKLab.hex(0x7C8CA6), hairlineStrength: 0.16,
        seed: 19)

    func color(u: Float, v: Float) -> Vec3 {
        let s = MarbleField.sample(u, v, seed: seed)
        var c = baseTable[Int(Num.clamp(s.cloud) * 255 + 0.5)]
        c = c + (vein - c) * (s.vein * veinStrength)
        c = c + (second - c) * (s.second * secondStrength)
        c = c + (hairline - c) * (s.hairline * hairlineStrength)
        return c
    }
}

// MARK: - Rasteriser

enum MarbleRenderer {
    /// Opaque RGBA bytes for a `size × size` seamless tile.
    static func pixels(style: MarbleStyle, size: Int) -> [UInt8] {
        var out = [UInt8](repeating: 255, count: 4 * size * size)
        out.withUnsafeMutableBufferPointer { buffer in
            for y in 0..<size {
                let v = (Float(y) + 0.5) / Float(size)
                for x in 0..<size {
                    let u = (Float(x) + 0.5) / Float(size)
                    let c = style.color(u: u, v: v)
                    let o = 4 * (y * size + x)
                    buffer[o] = UInt8(Num.clamp(c.x) * 255 + 0.5)
                    buffer[o + 1] = UInt8(Num.clamp(c.y) * 255 + 0.5)
                    buffer[o + 2] = UInt8(Num.clamp(c.z) * 255 + 0.5)
                }
            }
        }
        return out
    }

    static func cgImage(style: MarbleStyle, size: Int) -> CGImage? {
        var bytes = pixels(style: style, size: size)
        return bytes.withUnsafeMutableBytes { raw -> CGImage? in
            CGContext(data: raw.baseAddress, width: size, height: size, bitsPerComponent: 8,
                      bytesPerRow: 4 * size, space: CGColorSpaceCreateDeviceRGB(),
                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?.makeImage()
        }
    }
}

// MARK: - Texture cache & Objective-C bridge

/// Marble backgrounds for the whole app.
@objc(LGMarble)
public final class MarbleTextures: NSObject {
    static let tilePixels = 640
    static let tileScale: CGFloat = 1.5

    private static let lock = NSLock()
    private static var cache: [Bool: UIImage] = [:]

    static func style(dark: Bool) -> MarbleStyle { dark ? .black : .white }

    /// The seamless tile for a theme (rendered once, then cached).
    @objc(textureImageForDark:)
    public class func textureImage(dark: Bool) -> UIImage {
        lock.lock(); defer { lock.unlock() }
        if let cached = cache[dark] { return cached }
        let cg = MarbleRenderer.cgImage(style: style(dark: dark), size: tilePixels)
        let image = cg.map { UIImage(cgImage: $0, scale: tileScale, orientation: .up) } ?? UIImage()
        cache[dark] = image
        return image
    }

    /// A repeating colour that paints the marble wherever a background colour is expected.
    @objc(backgroundColorForDark:)
    public class func backgroundColor(dark: Bool) -> UIColor {
        UIColor(patternImage: textureImage(dark: dark))
    }

    /// A flat colour close to the marble's average, for bars that cannot tile.
    @objc(averageColorForDark:)
    public class func averageColor(dark: Bool) -> UIColor {
        dark ? UIColor(red: 0.04, green: 0.05, blue: 0.07, alpha: 1)
             : UIColor(red: 0.95, green: 0.94, blue: 0.92, alpha: 1)
    }

    /// Renders both themes off the main thread so switching theme never stalls.
    @objc public class func prewarm() {
        DispatchQueue.global(qos: .utility).async {
            _ = textureImage(dark: false)
            _ = textureImage(dark: true)
        }
    }
}
