import CoreGraphics
import Foundation

// The Greek alphabet and the small bits of math the alphabet screen runs on.
// Everything here is pure: the pager's wraparound, the dot index's geometry and
// its fisheye magnification are all plain functions of their inputs.

struct GreekLetter: Equatable {
    let upper: String
    let lower: String
    let nameGreek: String
    let nameLatin: String
    let sound: String
    let word: String
    let wordLatin: String
    let wordEnglish: String

    /// "Αα"
    var pair: String { upper + lower }
}

enum Alphabet {
    static let letters: [GreekLetter] = [
        GreekLetter(upper: "Α", lower: "α", nameGreek: "Άλφα", nameLatin: "Alfa", sound: "a as in father",
                    word: "αγάπη", wordLatin: "agápi", wordEnglish: "love"),
        GreekLetter(upper: "Β", lower: "β", nameGreek: "Βήτα", nameLatin: "Víta", sound: "v as in vase",
                    word: "βιβλίο", wordLatin: "vivlío", wordEnglish: "book"),
        GreekLetter(upper: "Γ", lower: "γ", nameGreek: "Γάμμα", nameLatin: "Gháma", sound: "a soft gh, like a gargled g",
                    word: "γάτα", wordLatin: "gháta", wordEnglish: "cat"),
        GreekLetter(upper: "Δ", lower: "δ", nameGreek: "Δέλτα", nameLatin: "Délta", sound: "th as in the",
                    word: "δέντρο", wordLatin: "déntro", wordEnglish: "tree"),
        GreekLetter(upper: "Ε", lower: "ε", nameGreek: "Έψιλον", nameLatin: "Épsilon", sound: "e as in bed",
                    word: "ελιά", wordLatin: "eliá", wordEnglish: "olive"),
        GreekLetter(upper: "Ζ", lower: "ζ", nameGreek: "Ζήτα", nameLatin: "Zíta", sound: "z as in zoo",
                    word: "ζωή", wordLatin: "zoí", wordEnglish: "life"),
        GreekLetter(upper: "Η", lower: "η", nameGreek: "Ήτα", nameLatin: "Íta", sound: "ee as in see",
                    word: "ήλιος", wordLatin: "ílios", wordEnglish: "sun"),
        GreekLetter(upper: "Θ", lower: "θ", nameGreek: "Θήτα", nameLatin: "Thíta", sound: "th as in think",
                    word: "θάλασσα", wordLatin: "thálassa", wordEnglish: "sea"),
        GreekLetter(upper: "Ι", lower: "ι", nameGreek: "Γιώτα", nameLatin: "Yóta", sound: "ee as in see",
                    word: "ιστορία", wordLatin: "istoría", wordEnglish: "story"),
        GreekLetter(upper: "Κ", lower: "κ", nameGreek: "Κάπα", nameLatin: "Kápa", sound: "k as in kite",
                    word: "καλημέρα", wordLatin: "kaliméra", wordEnglish: "good morning"),
        GreekLetter(upper: "Λ", lower: "λ", nameGreek: "Λάμδα", nameLatin: "Lámtha", sound: "l as in lamp",
                    word: "λουλούδι", wordLatin: "louloúdhi", wordEnglish: "flower"),
        GreekLetter(upper: "Μ", lower: "μ", nameGreek: "Μι", nameLatin: "Mi", sound: "m as in moon",
                    word: "μάτι", wordLatin: "máti", wordEnglish: "eye"),
        GreekLetter(upper: "Ν", lower: "ν", nameGreek: "Νι", nameLatin: "Ni", sound: "n as in night",
                    word: "νερό", wordLatin: "neró", wordEnglish: "water"),
        GreekLetter(upper: "Ξ", lower: "ξ", nameGreek: "Ξι", nameLatin: "Ksi", sound: "ks as in box",
                    word: "ξενοδοχείο", wordLatin: "ksenodhohío", wordEnglish: "hotel"),
        GreekLetter(upper: "Ο", lower: "ο", nameGreek: "Όμικρον", nameLatin: "Ómikron", sound: "o as in off",
                    word: "όνειρο", wordLatin: "óniro", wordEnglish: "dream"),
        GreekLetter(upper: "Π", lower: "π", nameGreek: "Πι", nameLatin: "Pi", sound: "p as in pie",
                    word: "παιδί", wordLatin: "pedhí", wordEnglish: "child"),
        GreekLetter(upper: "Ρ", lower: "ρ", nameGreek: "Ρο", nameLatin: "Ro", sound: "a rolled r, tongue on the ridge",
                    word: "ρόδι", wordLatin: "ródhi", wordEnglish: "pomegranate"),
        GreekLetter(upper: "Σ", lower: "σ ς", nameGreek: "Σίγμα", nameLatin: "Sígma", sound: "s as in sun (ς ends a word)",
                    word: "σπίτι", wordLatin: "spíti", wordEnglish: "house"),
        GreekLetter(upper: "Τ", lower: "τ", nameGreek: "Ταυ", nameLatin: "Taf", sound: "t as in tea",
                    word: "τραίνο", wordLatin: "tréno", wordEnglish: "train"),
        GreekLetter(upper: "Υ", lower: "υ", nameGreek: "Ύψιλον", nameLatin: "Ípsilon", sound: "ee as in see",
                    word: "ύπνος", wordLatin: "ípnos", wordEnglish: "sleep"),
        GreekLetter(upper: "Φ", lower: "φ", nameGreek: "Φι", nameLatin: "Fi", sound: "f as in fish",
                    word: "φως", wordLatin: "fos", wordEnglish: "light"),
        GreekLetter(upper: "Χ", lower: "χ", nameGreek: "Χι", nameLatin: "Hi", sound: "a breathy h, like loch",
                    word: "χαρά", wordLatin: "hará", wordEnglish: "joy"),
        GreekLetter(upper: "Ψ", lower: "ψ", nameGreek: "Ψι", nameLatin: "Psi", sound: "ps as in lapse",
                    word: "ψωμί", wordLatin: "psomí", wordEnglish: "bread"),
        GreekLetter(upper: "Ω", lower: "ω", nameGreek: "Ωμέγα", nameLatin: "Oméga", sound: "o as in off",
                    word: "ωκεανός", wordLatin: "okeanós", wordEnglish: "ocean"),
    ]

    static var count: Int { letters.count }
}

// MARK: - Wraparound

/// The pager is a virtually endless strip: item k shows letter k mod 24.
enum Wrap {
    /// Mathematical modulo: always in 0..<count, even for negative input.
    static func index(_ i: Int, count: Int) -> Int { ((i % count) + count) % count }

    /// Continuous version for fractional positions (e.g. mid-swipe).
    static func position(_ x: CGFloat, count: Int) -> CGFloat {
        let c = CGFloat(count)
        let m = x.truncatingRemainder(dividingBy: c)
        return m < 0 ? m + c : m
    }

    /// The strip item showing `letter` that is closest to `current`, so jumping
    /// from Ω to Α travels one page forward, not twenty-three back.
    static func nearestItem(letter: Int, to current: Int, count: Int) -> Int {
        let base = current - index(current, count: count)
        return [base + letter - count, base + letter, base + letter + count]
            .min { abs($0 - current) < abs($1 - current) }!
    }

    /// Shortest distance between a dot and a (fractional) position on the circle of letters.
    static func circularDistance(_ i: Int, _ position: CGFloat, count: Int) -> CGFloat {
        let d = abs(CGFloat(i) - Wrap.position(position, count: count))
        return min(d, CGFloat(count) - d)
    }
}

// MARK: - Dot index geometry

struct IndexGeometry {
    let count: Int
    let width: CGFloat
    let inset: CGFloat

    var step: CGFloat { (width - 2 * inset) / CGFloat(count - 1) }

    func x(of index: Int) -> CGFloat { inset + CGFloat(index) * step }

    /// The nearest dot to a touch at `x`, clamped to the ends.
    func index(at x: CGFloat) -> Int {
        let raw = ((x - inset) / step).rounded()
        return Int(min(max(raw, 0), CGFloat(count - 1)))
    }
}

/// Dock-style magnification: the dot under the finger swells and its
/// neighbours follow a Gaussian falloff.
enum Fisheye {
    static func scale(distance d: CGFloat, peak: CGFloat, sigma: CGFloat = 2.2) -> CGFloat {
        1 + (peak - 1) * exp(-(d / sigma) * (d / sigma))
    }
}
