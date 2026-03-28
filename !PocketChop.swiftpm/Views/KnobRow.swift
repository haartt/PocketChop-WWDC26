// ============================================================
// KnobRow.swift
// Horizontal FX / ADSR knob strip.
// Targets either the selected pad or all pads simultaneously.
// ============================================================

import SwiftUI

struct KnobRow: View {
    @ObservedObject var engine: SamplerEngine
    @Binding var allFX:    PadFX
    @Binding var allADSR:  PadADSR
    @Binding var activeTab: KnobTab

    enum KnobTab: String, CaseIterable, Hashable {
        case fx   = "FX"
        case adsr = "ADSR"
    }

    // ── Effective values ──────────────────────────────────

    private var effFX: PadFX {
        engine.selectedPadIndex.map { engine.padFX[$0] } ?? allFX
    }
    private func commitFX(_ fx: PadFX) {
        if let t = engine.selectedPadIndex { engine.setFX(fx, pad: t) }
        else { allFX = fx; engine.setFXAll(fx) }
    }

    private var effADSR: PadADSR {
        engine.selectedPadIndex.map { engine.padADSR[$0] } ?? allADSR
    }
    private func commitADSR(_ a: PadADSR) {
        if let t = engine.selectedPadIndex { engine.setADSR(a, pad: t) }
        else { allADSR = a; engine.setADSRAll(a) }
    }

    // MARK: ── Body ────────────────────────────────────────

    var body: some View {
        HStack(spacing: 0) {
            sidePanel
                .frame(width: 72)
                .overlay(Rectangle().fill(Color.dtBorder).frame(width: 1), alignment: .trailing)

            knobArea
                .frame(maxWidth: .infinity)
                .background(Color.dtBG)
        }
        .background(Color.dtBG)
    }

    // MARK: ── Side panel ──────────────────────────────────

    private var sidePanel: some View {
        VStack(spacing: 0) {
            // FX / ADSR tabs
            HStack(spacing: 0) {
                ForEach(KnobTab.allCases, id: \.self) { tab in
                    let active = activeTab == tab
                    Button { activeTab = tab } label: {
                        Text(tab.rawValue)
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .kerning(1)
                            .foregroundColor(active ? .black : .dtLabel)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(active ? Color.dtOrange : Color.clear)
                    }
                    if tab == .fx {
                        Rectangle().fill(Color.dtBorder).frame(width: 1)
                    }
                }
            }
            .frame(height: 28)
            .background(Color.dtPanel)
            .overlay(Rectangle().fill(Color.dtBorder).frame(height: 1), alignment: .bottom)

            // Target selector
            VStack(spacing: 5) {
                Button { engine.selectedPadIndex = nil } label: {
                    Text("ALL")
                        .font(.system(size: 9, weight: .black, design: .monospaced)).kerning(1)
                        .foregroundColor(engine.selectedPadIndex == nil ? .black : .dtOrange)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(engine.selectedPadIndex == nil
                                    ? Color.dtOrange
                                    : Color.dtOrange.opacity(0.12))
                        .cornerRadius(3)
                        .overlay(RoundedRectangle(cornerRadius: 3)
                            .stroke(Color.dtOrange.opacity(engine.selectedPadIndex == nil ? 0 : 0.4),
                                    lineWidth: 0.75))
                }

                if let idx = engine.selectedPadIndex {
                    let c = chopPalette[idx % chopPalette.count]
                    Text("PAD \(idx + 1)")
                        .font(.system(size: 9, weight: .black, design: .monospaced)).kerning(0.5)
                        .foregroundColor(c)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(c.opacity(0.12)).cornerRadius(3)
                        .overlay(RoundedRectangle(cornerRadius: 3)
                            .stroke(c.opacity(0.40), lineWidth: 0.75))
                }
            }
            .padding(.horizontal, 7).padding(.vertical, 6)
            .frame(maxHeight: .infinity)
            .background(Color.dtPanel)
        }
    }

    // MARK: ── Knob area ───────────────────────────────────

    @ViewBuilder
    private var knobArea: some View {
        HStack(spacing: 0) {
            if activeTab == .fx {
                HorizontalKnob(
                    label: "DELAY", sub: "MIX",
                    val: Binding(
                        get: { Double(effFX.delayMix) },
                        set: { v in var f = effFX; f.delayMix = Float(v); commitFX(f) }),
                    range: 0...1,
                    fmt: { String(format: "%.0f%%", $0 * 100) },
                    color: Color(red: 0.4, green: 0.7, blue: 1.0),
                    defaultVal: 0)

                HorizontalKnob(
                    label: "REVERB", sub: "MIX",
                    val: Binding(
                        get: { Double(effFX.reverbMix) },
                        set: { v in var f = effFX; f.reverbMix = Float(v); commitFX(f) }),
                    range: 0...1,
                    fmt: { String(format: "%.0f%%", $0 * 100) },
                    color: Color(red: 0.65, green: 0.4, blue: 1.0),
                    defaultVal: 0)

                HorizontalKnob(
                    label: "PITCH", sub: "SEMI",
                    val: Binding(
                        get: { Double(effFX.pitch) },
                        set: { v in var f = effFX; f.pitch = Float(v); commitFX(f) }),
                    range: -24...24,
                    fmt: { v in let s = Int(v.rounded()); return s > 0 ? "+\(s)" : "\(s)" },
                    color: .dtOrange,
                    defaultVal: 0,
                    bipolar: true)

                HorizontalKnob(
                    label: "TIME", sub: "RATE",
                    val: Binding(
                        get: { Double(effFX.timeRate) },
                        set: { v in var f = effFX; f.timeRate = Float(v); commitFX(f) }),
                    range: 0.25...2.0,
                    fmt: { String(format: "%.2fx", $0) },
                    color: .dtCyan,
                    defaultVal: 1)

            } else {
                HorizontalKnob(
                    label: "ATTACK", sub: "SEC",
                    val: Binding(
                        get: { Double(effADSR.attack) },
                        set: { v in var a = effADSR; a.attack = Float(v); commitADSR(a) }),
                    range: 0.001...2.0,
                    fmt: { String(format: "%.3fs", $0) },
                    color: Color(red: 0.4, green: 1.0, blue: 0.6),
                    defaultVal: 0.005)

                HorizontalKnob(
                    label: "DECAY", sub: "SEC",
                    val: Binding(
                        get: { Double(effADSR.decay) },
                        set: { v in var a = effADSR; a.decay = Float(v); commitADSR(a) }),
                    range: 0.0...2.0,
                    fmt: { v in v < 0.001 ? "OFF" : String(format: "%.3fs", v) },
                    color: .dtAmber,
                    defaultVal: 0)

                HorizontalKnob(
                    label: "SUSTAIN", sub: "LVL",
                    val: Binding(
                        get: { Double(effADSR.sustain) },
                        set: { v in var a = effADSR; a.sustain = Float(v); commitADSR(a) }),
                    range: 0...1,
                    fmt: { String(format: "%.0f%%", $0 * 100) },
                    color: .dtOrange,
                    defaultVal: 1)

                HorizontalKnob(
                    label: "RELEASE", sub: "SEC",
                    val: Binding(
                        get: { Double(effADSR.release) },
                        set: { v in var a = effADSR; a.release = Float(v); commitADSR(a) }),
                    range: 0.0...4.0,
                    fmt: { v in v < 0.001 ? "OFF" : String(format: "%.3fs", v) },
                    color: Color(red: 1.0, green: 0.4, blue: 0.6),
                    defaultVal: 0)
            }
        }
    }
}
