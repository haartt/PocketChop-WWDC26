// ============================================================
// WaveformPanel.swift
//
// FIXES vs previous version:
//
// FIX 1 — ZStack alignment (.topLeading)
//   The inner ZStack holding chop regions previously had no
//   explicit alignment, defaulting to .center.  Every
//   .offset(x: xOff) was therefore applied from the view's
//   horizontal centre, shifting all chops ~½ the panel width
//   to the right.  autoSlice(16) appeared to skip the left
//   half entirely because the center-bias overwhelmed small
//   startNorm values.  Fix: ZStack(alignment: .topLeading).
//
// FIX 2 — Compounding delta (latch-once @GestureState)
//   The old applyBodyDrag / applyEdgeDrag helpers wrote the
//   computed NEW position back into the 'interaction' enum
//   snapshot at the end of every .onChanged frame.  Next
//   frame 'start' equalled the previous-frame position while
//   val.translation was still cumulative from touch-down, so
//   the delta compounded exponentially — dragging right sent
//   the chop flying; dragging left barely moved it.
//   Fix: @GestureState latched ONCE in .updating, never
//   written again.  All math = snapshot + current translation.
//
// FIX 3 — Thin handles, no thick end caps
//   Handles were 5 px filled rectangles (color.opacity 0.75).
//   Now: 2 px visual line + 28 px transparent hit zone.
//   Top/bottom borders are also uniform 1 px lines.
//
// FIX 4 — Interaction model redesign
//   Left handle  → DRAG  (moves entire chop, width preserved)
//   Right handle → RESIZE (changes endNorm only)
//   Body tap     → SELECT (no deletion, no movement)
// ============================================================

import SwiftUI

// MARK: ── Waveform Panel ──────────────────────────────────

struct WaveformPanel: View {
    @ObservedObject var engine: SamplerEngine
    @Binding var chopStart:    Double
    @Binding var chopEnd:      Double
    @Binding var isAddingChop: Bool
    @State private var zoomScale: CGFloat = 1.0
    @GestureState private var pinchBase: CGFloat = 1.0

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(red: 0.04, green: 0.05, blue: 0.055)
                WaveGrid()

                if engine.waveform.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "waveform.badge.plus")
                            .font(.system(size: 26))
                            .foregroundColor(.dtDim)
                        Text("IMPORT A SAMPLE TO BEGIN")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(.dtDim).kerning(2)
                    }
                } else {
                    // ── FIX 1: .topLeading so .offset(x:) measures from x=0 ──
                    ZStack(alignment: .topLeading) {
                        // Waveform fill + line
                        WaveformFill(samples: engine.waveform)
                            .fill(LinearGradient(
                                colors: [Color.dtCyan.opacity(0.14), Color.dtCyan.opacity(0.04)],
                                startPoint: .top, endPoint: .bottom))
                        WaveformLine(samples: engine.waveform)
                            .stroke(Color.dtCyan.opacity(0.70), lineWidth: 1.1)

                        // Chop regions
                        ForEach(engine.chops.indices, id: \.self) { idx in
                            ChopRegionView(
                                engine:       engine,
                                index:        idx,
                                size:         geo.size,
                                isAddingChop: isAddingChop
                            )
                        }

                        // Selected chop glow on top
                        if let sel = engine.selectedPadIndex, sel < engine.chops.count {
                            WaveformSelectionGlow(
                                chop:  engine.chops[sel],
                                color: chopPalette[sel % chopPalette.count],
                                size:  geo.size
                            )
                        }

                        if isAddingChop {
                            NewChopBrush(start: $chopStart,
                                         end:   $chopEnd,
                                         size:  geo.size)
                        }
                    }
                    .scaleEffect(x: zoomScale, y: 1, anchor: .center)
                    .gesture(
                        MagnificationGesture()
                            .updating($pinchBase) { _, state, _ in
                                if state == 1.0 { state = zoomScale }
                            }
                            .onChanged { value in
                                zoomScale = min(max(1.0, pinchBase * value), 8.0)
                            }
                    )
                }
            }
            .clipShape(Rectangle())
            .overlay(Rectangle().stroke(Color.dtBorder, lineWidth: 1))
        }
        .padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 4)
    }
}

// MARK: ── Waveform Shapes ─────────────────────────────────

struct WaveGrid: View {
    var body: some View {
        Canvas { ctx, size in
            for i in 0...16 {
                let x = size.width * CGFloat(i) / 16
                var p = Path()
                p.move(to: CGPoint(x: x, y: 0))
                p.addLine(to: CGPoint(x: x, y: size.height))
                ctx.stroke(p, with: .color(Color.white.opacity(0.04)), lineWidth: 0.5)
            }
            for j in [0.25, 0.5, 0.75] as [Double] {
                var p = Path()
                p.move(to: CGPoint(x: 0, y: size.height * j))
                p.addLine(to: CGPoint(x: size.width, y: size.height * j))
                ctx.stroke(p, with: .color(Color.white.opacity(0.04)), lineWidth: 0.5)
            }
        }
    }
}

struct WaveformFill: Shape {
    let samples: [Float]
    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard samples.count > 1 else { return path }
        let mid = rect.height / 2
        let n   = samples.count
        for (i, s) in samples.enumerated() {
            let x = rect.width * CGFloat(i) / CGFloat(n - 1)
            let y = mid - CGFloat(s) * mid * 0.9
            if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
            else       { path.addLine(to: CGPoint(x: x, y: y)) }
        }
        for (i, s) in samples.enumerated().reversed() {
            path.addLine(to: CGPoint(
                x: rect.width * CGFloat(i) / CGFloat(n - 1),
                y: mid + CGFloat(s) * mid * 0.9))
        }
        path.closeSubpath()
        return path
    }
}

struct WaveformLine: Shape {
    let samples: [Float]
    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard samples.count > 1 else { return path }
        let mid = rect.height / 2
        let n   = samples.count
        for (i, s) in samples.enumerated() {
            let x = rect.width * CGFloat(i) / CGFloat(n - 1)
            let y = mid - CGFloat(s) * mid * 0.9
            if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
            else       { path.addLine(to: CGPoint(x: x, y: y)) }
        }
        return path
    }
}

// MARK: ── Selection Glow ──────────────────────────────────

struct WaveformSelectionGlow: View {
    let chop:  Chop
    let color: Color
    let size:  CGSize
    @State private var phase = false

    var body: some View {
        let x = size.width * chop.startNorm
        let w = max(4, size.width * (chop.endNorm - chop.startNorm))
        RoundedRectangle(cornerRadius: 3)
            .stroke(color.opacity(phase ? 0.95 : 0.40), lineWidth: 2)
            .shadow(color: color.opacity(phase ? 0.55 : 0.15),
                    radius: phase ? 7 : 3, x: 0, y: 0)
            .frame(width: w, height: size.height)
            .offset(x: x)
            .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true),
                       value: phase)
            .onAppear { phase = true }
            .allowsHitTesting(false)
    }
}

// MARK: ── Chop Region ─────────────────────────────────────
//
// Interaction model:
//   Left handle  → DRAG   — moves the whole chop left / right.
//                           Width is preserved exactly.
//   Right handle → RESIZE — stretches / shrinks the right boundary.
//   Body tap     → SELECT — selects pad; never moves or deletes.
//
// FIX 2: Each gesture owns one @GestureState snapshot that is
// latched ONCE when the finger lands (.updating writes to nil
// state only) and never touched again.  Every .onChanged frame
// computes:  newValue = snapshot + currentTranslation
// This is mathematically idempotent — no compounding possible.

struct ChopRegionView: View {
    @ObservedObject var engine: SamplerEngine
    let index:        Int
    let size:         CGSize
    let isAddingChop: Bool

    // Latch-once snapshots — written exactly once per gesture,
    // automatically reset to nil when the gesture ends.
    @GestureState private var moveSnap:   ChopSnap? = nil
    @GestureState private var resizeSnap: ChopSnap? = nil

    struct ChopSnap { let start: Double; let end: Double }

    private let minWidth:    Double  = 0.015   // minimum chop width (normalised)
    private let hitW:        CGFloat = 28      // transparent hit zone width
    private let lineW:       CGFloat = 2       // visible handle line width

    private var color:      Color { chopPalette[index % chopPalette.count] }
    private var isSelected: Bool  { engine.selectedPadIndex == index }

    var body: some View {
        Group {
            if let chop = engine.chops[safe: index] {
                let xPx = size.width * chop.startNorm
                let wPx = max(8, size.width * (chop.endNorm - chop.startNorm))

                ZStack(alignment: .topLeading) {

                    // ── Body fill — tap to select only ──────────────────
                    Rectangle()
                        .fill(color.opacity(isSelected ? 0.20 : 0.09))
                        .frame(width: wPx, height: size.height)
                        .contentShape(Rectangle())
                        .onTapGesture { engine.selectedPadIndex = index }
                        .allowsHitTesting(!isAddingChop)

                    // ── Top border (thin, uniform — FIX 3) ─────────────
                    Rectangle()
                        .fill(color.opacity(isSelected ? 0.80 : 0.35))
                        .frame(width: wPx, height: 1)
                        .allowsHitTesting(false)

                    // ── Bottom border ───────────────────────────────────
                    Rectangle()
                        .fill(color.opacity(isSelected ? 0.80 : 0.35))
                        .frame(width: wPx, height: 1)
                        .offset(y: size.height - 1)
                        .allowsHitTesting(false)

                    // ── Chop label ──────────────────────────────────────
                    Text(chop.label)
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(color)
                        .padding(.horizontal, 4).padding(.vertical, 2)
                        .background(color.opacity(0.20)).cornerRadius(2)
                        .padding(4)
                        .allowsHitTesting(false)

                    // ── LEFT HANDLE = DRAG (move entire chop) ───────────
                    // Transparent hit zone with 2 px visual line on the
                    // left edge.  Width preserved; clamped to [0, 1-width].
                    Color.clear
                        .frame(width: hitW, height: size.height)
                        .overlay(
                            // Visual line — non-interactive
                            Rectangle()
                                .fill(color.opacity(isSelected ? 1.0 : 0.55))
                                .frame(width: lineW, height: size.height)
                                .allowsHitTesting(false),
                            alignment: .leading
                        )
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 2)
                                // Latch once — writing to nil state only.
                                .updating($moveSnap) { _, state, _ in
                                    if state == nil {
                                        state = ChopSnap(start: chop.startNorm,
                                                         end:   chop.endNorm)
                                    }
                                }
                                .onChanged { val in
                                    guard !isAddingChop,
                                          let snap = moveSnap else { return }
                                    engine.selectedPadIndex = index
                                    let width = snap.end - snap.start
                                    // snapshot + current translation — never compounds
                                    let delta    = Double(val.translation.width) / Double(size.width)
                                    let newStart = max(0, min(1.0 - width, snap.start + delta))
                                    engine.updateChopBoundary(index:     index,
                                                              startNorm: newStart,
                                                              endNorm:   newStart + width)
                                }
                        )
                        .allowsHitTesting(!isAddingChop)

                    // ── RIGHT HANDLE = RESIZE (stretch end boundary) ─────
                    // Same latch-once pattern; only endNorm changes.
                    Color.clear
                        .frame(width: hitW, height: size.height)
                        .overlay(
                            Rectangle()
                                .fill(color.opacity(isSelected ? 1.0 : 0.55))
                                .frame(width: lineW, height: size.height)
                                .allowsHitTesting(false),
                            alignment: .trailing
                        )
                        .contentShape(Rectangle())
                        .offset(x: wPx - hitW)   // pin to the right edge
                        .gesture(
                            DragGesture(minimumDistance: 2)
                                .updating($resizeSnap) { _, state, _ in
                                    if state == nil {
                                        state = ChopSnap(start: chop.startNorm,
                                                         end:   chop.endNorm)
                                    }
                                }
                                .onChanged { val in
                                    guard !isAddingChop,
                                          let snap = resizeSnap else { return }
                                    engine.selectedPadIndex = index
                                    let delta  = Double(val.translation.width) / Double(size.width)
                                    let newEnd = max(snap.start + minWidth,
                                                     min(1.0, snap.end + delta))
                                    engine.updateChopBoundary(index:     index,
                                                              startNorm: snap.start,
                                                              endNorm:   newEnd)
                                }
                        )
                        .allowsHitTesting(!isAddingChop)
                }
                .frame(width: wPx, height: size.height)
                .offset(x: xPx)   // FIX 1: correct with .topLeading parent
            }
        }
    }
}

// MARK: ── New Chop Brush ──────────────────────────────────
// Uses the same latch-once @GestureState pattern.

struct NewChopBrush: View {
    @Binding var start: Double
    @Binding var end:   Double
    let size: CGSize

    @GestureState private var startSnap: Double? = nil
    @GestureState private var endSnap:   Double? = nil

    var body: some View {
        let x = size.width * start
        let w = max(3, size.width * (end - start))

        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(Color.dtAmber.opacity(0.18))
                .frame(width: w, height: size.height)

            // Left handle
            Color.clear
                .frame(width: 28, height: size.height)
                .overlay(Rectangle().fill(Color.dtAmber).frame(width: 2), alignment: .leading)
                .gesture(
                    DragGesture(minimumDistance: 1)
                        .updating($startSnap) { _, state, _ in
                            if state == nil { state = start }
                        }
                        .onChanged { val in
                            guard let snap = startSnap else { return }
                            let delta = Double(val.translation.width) / Double(size.width)
                            start = max(0, min(end - 0.01, snap + delta))
                        }
                )

            // Right handle
            Color.clear
                .frame(width: 28, height: size.height)
                .overlay(Rectangle().fill(Color.dtAmber).frame(width: 2), alignment: .trailing)
                .offset(x: w - 28)
                .gesture(
                    DragGesture(minimumDistance: 1)
                        .updating($endSnap) { _, state, _ in
                            if state == nil { state = end }
                        }
                        .onChanged { val in
                            guard let snap = endSnap else { return }
                            let delta = Double(val.translation.width) / Double(size.width)
                            end = min(1, max(start + 0.01, snap + delta))
                        }
                )
        }
        .frame(width: w, height: size.height)
        .offset(x: x)
    }
}

// MARK: ── Chop Toolbar ────────────────────────────────────

struct ChopToolbar: View {
    @ObservedObject var engine: SamplerEngine
    @Binding var chopStart:    Double
    @Binding var chopEnd:      Double
    @Binding var isAddingChop: Bool

    var body: some View {
        HStack(spacing: 10) {
            Text("CHOP")
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundColor(.dtDim).kerning(3).padding(.leading, 12)

            Rectangle().fill(Color.dtBorder).frame(width: 1, height: 22)

            if !isAddingChop {
                DTSmallButton(label: "ADD", icon: "scissors", accent: .dtOrange, active: false) {
                    chopStart = 0.1; chopEnd = 0.4; isAddingChop = true
                }
                ForEach([2, 4, 8, 16], id: \.self) { n in
                    DTSmallButton(label: "÷\(n)", accent: .dtCyan, active: false) {
                        engine.autoSlice(n)
                    }
                }
            } else {
                Text(String(format: "S %.2f  E %.2f", chopStart, chopEnd))
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.dtAmber)
                DTSmallButton(label: "CONFIRM", icon: "checkmark", accent: .green, active: true) {
                    engine.addChop(startNorm: chopStart, endNorm: chopEnd)
                    isAddingChop = false
                }
                DTSmallButton(label: "CANCEL", icon: "xmark", accent: .dtRed, active: false) {
                    isAddingChop = false
                }
            }

            Spacer()

            if engine.chops.count > 1 {
                DTSmallButton(label: "DEL LAST", icon: "trash", accent: .dtRed, active: false) {
                    engine.deleteLastChop()
                }
            }
            Rectangle().fill(Color.dtBorder).frame(width: 1, height: 22)
            Text("\(engine.chops.count)/16")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.dtDim).padding(.trailing, 12)
        }
        .background(Color.dtPanel)
        .overlay(Rectangle().fill(Color.dtBorder).frame(height: 1), alignment: .top)
        .overlay(Rectangle().fill(Color.dtBorder).frame(height: 1), alignment: .bottom)
    }
}
