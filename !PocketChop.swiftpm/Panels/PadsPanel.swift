// ============================================================
// PadsPanel.swift
// 8×2 grid of velocity-sensitive sample pads.
// Each pad fires via InstantTouchView for zero-latency response.
// ============================================================

import SwiftUI

// MARK: ── Pads Panel ──────────────────────────────────────

struct PadsPanel: View {
    @ObservedObject var engine: SamplerEngine

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("PADS")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(.dtDim).kerning(3)
                Spacer()
            }
            .padding(.horizontal, 14).frame(height: 26)
            .background(Color.dtPanel)
            .overlay(Rectangle().fill(Color.dtBorder).frame(height: 1), alignment: .bottom)

            GeometryReader { geo in
                let sp:   CGFloat = 7
                let cols: CGFloat = 8
                let rows: CGFloat = 2
                let w = (geo.size.width  - sp * (cols + 1)) / cols
                let h = (geo.size.height - sp * (rows + 1)) / rows

                ZStack(alignment: .topLeading) {
                    ForEach(0..<16, id: \.self) { i in
                        PadButton(index: i, engine: engine)
                            .frame(width: w, height: h)
                            .offset(
                                x: sp + CGFloat(i % 8) * (w + sp),
                                y: sp + CGFloat(i / 8) * (h + sp)
                            )
                    }
                }
            }
            .background(Color.dtBG)
        }
    }
}

// MARK: ── Pad Button ──────────────────────────────────────

struct PadButton: View {
    let index: Int
    @ObservedObject var engine: SamplerEngine

    @State private var isPressed:   Bool = false
    @State private var glowBright:  Bool = false

    private var hasChop:    Bool  { index < engine.chops.count }
    private var isSelected: Bool  { engine.selectedPadIndex == index }
    private var isPlaying:  Bool  { engine.playingPads.contains(index) }
    private var color:      Color { hasChop ? chopPalette[index % chopPalette.count] : .dtSurf }

    var body: some View {
        ZStack {
            // Background
            RoundedRectangle(cornerRadius: 6)
                .fill(bgFill)
                .shadow(color: isPlaying ? color.opacity(0.6) : .clear, radius: 10)

            // Base border
            RoundedRectangle(cornerRadius: 6)
                .stroke(hasChop ? color.opacity(0.28) : Color.dtBorder, lineWidth: 0.75)

            // Content
            HStack(spacing: 0) {
                VStack {
                    Spacer(minLength: 0)
                    Text("\(index + 1)")
                        .font(.system(size: 14, weight: .black, design: .monospaced))
                        .foregroundColor(hasChop ? .white.opacity(0.88) : .dtDim)
                        .frame(width: 24)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 5)

                if hasChop && !engine.waveform.isEmpty {
                    MiniChopWave(samples: engine.waveform,
                                 chop:    engine.chops[index],
                                 color:   color)
                        .padding(.horizontal, 3).padding(.vertical, 5)
                } else {
                    Spacer()
                }
            }

            // Playing flash
            if isPlaying {
                RoundedRectangle(cornerRadius: 6).fill(color.opacity(0.20))
            }

            // Selection outline with breathing glow
            if isSelected {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(color.opacity(glowBright ? 1.0 : 0.45), lineWidth: 2.0)
                    .shadow(color: color.opacity(glowBright ? 0.7 : 0.20),
                            radius: glowBright ? 9 : 4)
                    .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true),
                               value: glowBright)
            }
        }
        .scaleEffect(isPressed ? 0.92 : 1.0)
        .animation(.spring(response: 0.10, dampingFraction: 0.5), value: isPressed)
        .animation(.easeOut(duration: 0.06), value: isPlaying)
        .onChange(of: isSelected) { sel in
            glowBright = sel
        }
        .overlay(
            InstantTouchView(
                onDown: {
                    guard hasChop, !isPressed else { return }
                    engine.selectedPadIndex = index
                    isPressed = true
                    engine.triggerPad(index)
                },
                onUp: {
                    if hasChop { engine.releasePad(index) }
                    isPressed = false
                }
            )
        )
    }

    private var bgFill: some ShapeStyle {
        if isPlaying {
            return AnyShapeStyle(LinearGradient(
                colors: [color.opacity(0.38), color.opacity(0.16)],
                startPoint: .top, endPoint: .bottom))
        }
        if hasChop {
            return AnyShapeStyle(LinearGradient(
                colors: [Color(white: 0.20), Color(white: 0.11)],
                startPoint: .top, endPoint: .bottom))
        }
        return AnyShapeStyle(Color(white: 0.09))
    }
}

// MARK: ── Mini Chop Waveform ──────────────────────────────

struct MiniChopWave: View {
    let samples: [Float]
    let chop:    Chop
    let color:   Color

    var body: some View {
        GeometryReader { _ in
            Canvas { ctx, size in
                let si = Int(chop.startNorm * Double(samples.count))
                let ei = max(si + 1, Int(chop.endNorm * Double(samples.count)))
                let sl = Array(samples[si..<min(ei, samples.count)])
                guard sl.count > 1 else { return }

                let mid = size.height / 2
                var top = Path()
                for (i, s) in sl.enumerated() {
                    let x = size.width * CGFloat(i) / CGFloat(sl.count - 1)
                    let y = mid - CGFloat(s) * mid * 0.82
                    if i == 0 { top.move(to: CGPoint(x: x, y: y)) }
                    else       { top.addLine(to: CGPoint(x: x, y: y)) }
                }
                ctx.stroke(top, with: .color(color.opacity(0.75)), lineWidth: 1.1)

                var fill = top
                for (i, s) in sl.enumerated().reversed() {
                    fill.addLine(to: CGPoint(
                        x: size.width * CGFloat(i) / CGFloat(sl.count - 1),
                        y: mid + CGFloat(s) * mid * 0.82))
                }
                fill.closeSubpath()
                ctx.fill(fill, with: .color(color.opacity(0.13)))
            }
        }
    }
}
