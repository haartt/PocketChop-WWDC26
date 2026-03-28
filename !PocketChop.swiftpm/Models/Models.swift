// ============================================================
// Models.swift

import SwiftUI

// MARK: ── Color Palette ───────────────────────────────────

extension Color {
    static let dtBG      = Color(red: 0.07, green: 0.07,  blue: 0.075)
    static let dtPanel   = Color(red: 0.10, green: 0.10,  blue: 0.108)
    static let dtSurf    = Color(red: 0.14, green: 0.14,  blue: 0.150)
    static let dtBorder  = Color(white: 1,  opacity: 0.07)
    static let dtOrange  = Color(red: 0.98, green: 0.58,  blue: 0.08)
    static let dtAmber   = Color(red: 1.00, green: 0.76,  blue: 0.00)
    static let dtCyan    = Color(red: 0.20, green: 0.85,  blue: 0.75)
    static let dtRed     = Color(red: 1.00, green: 0.25,  blue: 0.25)
    static let dtDim     = Color(white: 1,  opacity: 0.28)
    static let dtLabel   = Color(white: 1,  opacity: 0.55)
    static let dtFull    = Color(white: 1,  opacity: 0.90)
}

let chopPalette: [Color] = [
    Color(red:0.98,green:0.58,blue:0.08), Color(red:0.20,green:0.85,blue:0.75),
    Color(red:0.40,green:0.90,blue:0.40), Color(red:1.00,green:0.40,blue:0.60),
    Color(red:1.00,green:0.90,blue:0.20), Color(red:0.70,green:0.40,blue:1.00),
    Color(red:0.30,green:0.75,blue:1.00), Color(red:1.00,green:0.55,blue:0.20),
    Color(red:0.60,green:1.00,blue:0.60), Color(red:1.00,green:0.40,blue:0.40),
    Color(red:0.40,green:0.80,blue:1.00), Color(red:1.00,green:0.80,blue:0.40),
    Color(red:0.80,green:0.50,blue:1.00), Color(red:0.30,green:1.00,blue:0.80),
    Color(red:1.00,green:0.60,blue:0.80), Color(red:0.60,green:0.90,blue:0.30),
]

// MARK: ── Chop ────────────────────────────────────────────

struct Chop: Identifiable, Equatable {
    let id    = UUID()
    var startNorm: Double
    var endNorm:   Double
    var label:     String
}

// MARK: ── Pad ADSR ────────────────────────────────────────

struct PadADSR: Equatable {
    var attack:  Float = 0.005
    var decay:   Float = 0.0
    var sustain: Float = 1.0
    var release: Float = 0.0
}

// MARK: ── Pad FX ──────────────────────────────────────────

struct PadFX: Equatable {
    var delayMix:  Float = 0.00
    var reverbMix: Float = 0.00
    var pitch:     Float = 0.00   // semitones  –24 … +24
    var timeRate:  Float = 1.00   // stretch rate 0.25 … 2.0
}

// MARK: ── Pattern Step ────────────────────────────────────

struct PatternStep: Equatable {
    var pads:        Set<Int>   = []
    var noteLengths: [Int: Int] = [:]   // pad → length in steps

    func length(for pad: Int) -> Int { noteLengths[pad] ?? 1 }

    mutating func setLength(_ len: Int, for pad: Int) {
        noteLengths[pad] = max(1, len)
    }
    mutating func remove(pad: Int) {
        pads.remove(pad)
        noteLengths.removeValue(forKey: pad)
    }
    mutating func insert(pad: Int, length: Int = 1) {
        pads.insert(pad)
        noteLengths[pad] = max(1, length)
    }
}

// MARK: ── Saved Pattern ───────────────────────────────────

struct SavedPattern: Identifiable, Equatable {
    let id    = UUID()
    var name:  String
    var steps: [PatternStep]
}

// MARK: ── Audio Recording ──────────────────────────────────

struct AudioRecording: Identifiable, Equatable {
    let id       = UUID()
    var name:    String
    var url:     URL
    var created: Date
}

// MARK: ── Helpers ─────────────────────────────────────────

extension Array {
    /// Safe subscript — returns nil instead of crashing on out-of-bounds.
    subscript(safe i: Int) -> Element? {
        indices.contains(i) ? self[i] : nil
    }
}
