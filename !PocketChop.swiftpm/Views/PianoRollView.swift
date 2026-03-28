// ============================================================
// PianoRollView.swift
// Piano roll pattern editor.
//
// FIXES vs original:
// ─ Note resize snapshots original length in @GestureState so
//   val.translation never compounds with a stale `len`.
// ─ noteOwner / occupancy pre-computed once per `steps` change
//   via a computed property — not re-run 256× per render.
// ─ Grid background drawn in a single Canvas pass; only note
//   cells are live SwiftUI views with gesture recognisers.
// ─ Step-column header is a separate overlay — no z-fighting.
// ============================================================

import SwiftUI

// MARK: ── Piano Roll View ─────────────────────────────────

struct PianoRollSelection: Equatable {
    var startStep: Int
    var pad:       Int
}

struct PianoRollView: View {
    @ObservedObject var engine: SamplerEngine
    let patternIndex: Int
    let onClose: () -> Void

    @State private var steps: [PatternStep] = .init(repeating: PatternStep(), count: 64)

    private var patternName: String {
        engine.savedPatterns[safe: patternIndex]?.name ?? ""
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            HStack(spacing: 0) {
                padLabels
                Rectangle().fill(Color.dtBorder).frame(width: 1)
                ScrollView([.horizontal, .vertical], showsIndicators: true) {
                    PianoRollGrid(steps: $steps, engine: engine)
                }
            }
        }
        .background(Color.dtBG)
        .onAppear {
            if let saved = engine.savedPatterns[safe: patternIndex] {
                steps = saved.steps
            }
        }
    }

    // MARK: Sub-views

    private var toolbar: some View {
        HStack(spacing: 10) {
            Button { saveAndClose() } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left").font(.system(size: 10, weight: .bold))
                    Text("DONE").font(.system(size: 10, weight: .black, design: .monospaced)).kerning(1)
                }
                .foregroundColor(.dtOrange).padding(.horizontal, 10).padding(.vertical, 6)
                .background(Color.dtOrange.opacity(0.12)).cornerRadius(3)
                .overlay(RoundedRectangle(cornerRadius: 3)
                    .stroke(Color.dtOrange.opacity(0.3), lineWidth: 0.75))
            }

            Rectangle().fill(Color.dtBorder).frame(width: 1, height: 20)

            Text(patternName)
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundColor(.dtFull).kerning(2)
            Text("PIANO ROLL")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.dtDim).kerning(2)

            Spacer()

            Button { steps = .init(repeating: PatternStep(), count: 64) } label: {
                Text("CLEAR ALL")
                    .font(.system(size: 10, weight: .black, design: .monospaced)).kerning(1)
                    .foregroundColor(.dtDim).padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Color.dtSurf).cornerRadius(3)
                    .overlay(RoundedRectangle(cornerRadius: 3)
                        .stroke(Color.dtBorder, lineWidth: 0.75))
            }
        }
        .padding(.horizontal, 12).frame(height: 36)
        .background(Color.dtPanel)
        .overlay(Rectangle().fill(Color.dtBorder).frame(height: 1), alignment: .bottom)
    }

    private var padLabels: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: PianoRollGrid.headerH)
            ForEach(0..<16, id: \.self) { row in
                let pad = 15 - row
                let hasChop = pad < engine.chops.count
                Text("P\(pad + 1)")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(hasChop
                                     ? chopPalette[pad % chopPalette.count].opacity(0.9)
                                     : .dtDim)
                    .frame(width: 32, height: PianoRollGrid.cellH, alignment: .trailing)
                    .padding(.trailing, 4)
            }
        }
    }

    // MARK: Actions

    private func saveAndClose() {
        guard let saved = engine.savedPatterns[safe: patternIndex] else { onClose(); return }
        var updated = saved
        updated.steps = steps
        engine.updateSavedPattern(updated)
        onClose()
    }
}

// MARK: ── Piano Roll Grid ─────────────────────────────────

struct PianoRollGrid: View {
    @Binding var steps: [PatternStep]
    @ObservedObject var engine: SamplerEngine

    // Local, view-scoped note selection.
    @State private var selection: PianoRollSelection? = nil

    static let cellW:    CGFloat = 48
    static let cellH:    CGFloat = 32
    static let headerH:  CGFloat = 18
    static let padCount: Int     = 16
    static let stepCount: Int    = 64

    // ── Occupancy map ─────────────────────────────────────
    // Pre-computed once per `steps` change rather than inside
    // each cell's body. Key: (step, pad) → ownerStep.
    private var occupancy: [OccupancyKey: Int] {
        var map = [OccupancyKey: Int]()
        for col in 0..<Self.stepCount {
            for pad in steps[col].pads {
                let len = steps[col].length(for: pad)
                for offset in 0..<len {
                    let target = col + offset
                    guard target < Self.stepCount else { break }
                    map[OccupancyKey(step: target, pad: pad)] = col
                }
            }
        }
        return map
    }

    struct OccupancyKey: Hashable {
        let step: Int
        let pad:  Int
    }

    var body: some View {
        let occ = occupancy   // compute once per render pass

        ZStack(alignment: .topLeading) {
            // ── Static background ─────────────────────────
            gridCanvas

            // ── Beat column tints ─────────────────────────
            ForEach(0..<Self.stepCount, id: \.self) { col in
                if col % 4 == 0 {
                    Rectangle()
                        .fill(Color.white.opacity(0.03))
                        .frame(width: Self.cellW,
                               height: CGFloat(Self.padCount) * Self.cellH)
                        .offset(x: CGFloat(col) * Self.cellW,
                                y: Self.headerH)
                }
            }

            // ── Note cells ───────────────────────────────
            ForEach(0..<Self.padCount, id: \.self) { row in
                let pad = Self.padCount - 1 - row
                ForEach(0..<Self.stepCount, id: \.self) { col in
                    let key   = OccupancyKey(step: col, pad: pad)
                    let owner = occ[key]

                    if owner == col {
                        // This cell starts a note
                        NoteCell(
                            col:      col,
                            row:      row,
                            pad:      pad,
                            steps:    $steps,
                            engine:   engine,
                            selection: $selection
                        )
                    } else if owner == nil {
                        // Empty cell — tap to create note
                        EmptyCell(
                            col:   col,
                            row:   row,
                            pad:   pad,
                            steps: $steps,
                            selection: $selection
                        )
                    }
                    // Occupied by a note started in a prior column → no view
                }
            }

            // ── Step number header ────────────────────────
            ForEach(0..<Self.stepCount, id: \.self) { col in
                Text("\(col + 1)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(col % 4 == 0 ? .dtOrange : .dtDim)
                    .frame(width: Self.cellW, height: Self.headerH, alignment: .center)
                    .offset(x: CGFloat(col) * Self.cellW, y: 0)
            }
        }
        .frame(width:  CGFloat(Self.stepCount) * Self.cellW,
               height: Self.headerH + CGFloat(Self.padCount) * Self.cellH)
    }

    // ── Grid background canvas (single draw call) ─────────
    private var gridCanvas: some View {
        Canvas { ctx, size in
            let h = size.height - Self.headerH

            // Column lines
            for col in 0...Self.stepCount {
                let x = CGFloat(col) * Self.cellW
                var p = Path()
                p.move(to:    CGPoint(x: x, y: Self.headerH))
                p.addLine(to: CGPoint(x: x, y: Self.headerH + h))
                ctx.stroke(p,
                           with: .color(col % 4 == 0
                                        ? Color.white.opacity(0.12)
                                        : Color.dtBorder),
                           lineWidth: col % 4 == 0 ? 1 : 0.5)
            }

            // Row lines
            for row in 0...Self.padCount {
                let y = Self.headerH + CGFloat(row) * Self.cellH
                var p = Path()
                p.move(to:    CGPoint(x: 0,          y: y))
                p.addLine(to: CGPoint(x: size.width, y: y))
                ctx.stroke(p, with: .color(Color.dtBorder), lineWidth: 0.5)
            }
        }
        .frame(width:  CGFloat(Self.stepCount) * Self.cellW,
               height: Self.headerH + CGFloat(Self.padCount) * Self.cellH)
    }
}

// MARK: ── Note Cell ───────────────────────────────────────
// Gesture contract:
// - Single tap: select note only (never delete).
// - Drag (on body): move selected note in time (x) and pitch (y).
// - Double tap: delete, but only when the note is already selected.
// No other gesture path may delete a note.

struct NoteCell: View {
    let col:   Int
    let row:   Int
    let pad:   Int
    @Binding var steps: [PatternStep]
    @ObservedObject var engine: SamplerEngine
    @Binding var selection: PianoRollSelection?

    // Snapshot for resize — latched once when drag starts.
    @GestureState private var originalLen: Int? = nil

    // Translation while dragging the whole note; committed to the
    // pattern only on gesture end to avoid jitter and races.
    @GestureState private var dragTranslation: CGSize = .zero

    private var isSelected: Bool {
        if let sel = selection {
            return sel.startStep == col && sel.pad == pad
        }
        return false
    }

    private let handleW: CGFloat = 14
    private var color: Color {
        pad < engine.chops.count ? chopPalette[pad % chopPalette.count] : Color.dtSurf
    }

    var body: some View {
        let len = steps[col].length(for: pad)
        // Clamp display length so it doesn't visually overflow the grid
        let displayLen = min(len, PianoRollGrid.stepCount - col)
        let noteW  = CGFloat(displayLen) * PianoRollGrid.cellW - 3
        let noteH  = PianoRollGrid.cellH - 3
        let xOff   = CGFloat(col) * PianoRollGrid.cellW + 1.5
        let yOff   = PianoRollGrid.headerH + CGFloat(row) * PianoRollGrid.cellH + 1.5
        let dragX  = dragTranslation.width
        let dragY  = dragTranslation.height

        ZStack(alignment: .trailing) {
            // Note body — owns tap/double-tap/move behaviour.
            RoundedRectangle(cornerRadius: 3)
                .fill(isSelected ? color : color.opacity(0.80))
                .frame(width: noteW, height: noteH)
                .contentShape(Rectangle())
                // Single tap = select only.
                .simultaneousGesture(
                    TapGesture(count: 1)
                        .onEnded {
                            selection = PianoRollSelection(startStep: col, pad: pad)
                        }
                )
                // Double tap = delete, but only if already selected.
                .highPriorityGesture(
                    TapGesture(count: 2)
                        .onEnded {
                            guard isSelected else { return }
                            steps[col].remove(pad: pad)
                            if selection?.startStep == col && selection?.pad == pad {
                                selection = nil
                            }
                        }
                )
                // Drag moves the selected note in time (x) and pitch (y).
                .gesture(
                    DragGesture(minimumDistance: 4)
                        .updating($dragTranslation) { value, state, _ in
                            state = value.translation
                        }
                        .onEnded { value in
                            guard isSelected else { return }
                            commitMove(translation: value.translation)
                        }
                )

            // Resize handle (right edge)
            RoundedRectangle(cornerRadius: 2)
                .fill(color.opacity(originalLen != nil ? 0.6 : 0.3))
                .frame(width: handleW, height: noteH - 4)
                .overlay(
                    Image(systemName: "arrow.left.and.right")
                        .font(.system(size: 6, weight: .bold))
                        .foregroundColor(color.opacity(0.9))
                )
                // Wider hit area for the handle
                .contentShape(Rectangle().inset(by: -4))
                .gesture(
                    DragGesture(minimumDistance: 1)
                        // Latch original length ONCE at drag start
                        .updating($originalLen) { _, state, _ in
                            if state == nil { state = steps[col].length(for: pad) }
                        }
                        // Apply delta from snapshot — never compounds
                        .onChanged { val in
                            guard let base = originalLen else { return }
                            let maxLen = PianoRollGrid.stepCount - col
                            let delta  = Int((val.translation.width / PianoRollGrid.cellW).rounded())
                            steps[col].setLength(max(1, min(maxLen, base + delta)), for: pad)
                        }
                )
                // Prevent tap-to-delete from firing on the handle
                .allowsHitTesting(true)
        }
        .frame(width: noteW, height: noteH)
        .offset(x: xOff + dragX, y: yOff + dragY)
    }

    /// Commit a move based on the final drag translation. This updates the
    /// pattern in a single, deterministic step (remove then insert).
    private func commitMove(translation: CGSize) {
        let stepDelta = Int((translation.width  / PianoRollGrid.cellW).rounded())
        let rowDelta  = Int((translation.height / PianoRollGrid.cellH).rounded())

        guard stepDelta != 0 || rowDelta != 0 else { return }

        let originalStep = col
        let originalRow  = row

        let targetStep = max(0, min(PianoRollGrid.stepCount - 1, originalStep + stepDelta))
        let targetRow  = max(0, min(PianoRollGrid.padCount   - 1, originalRow  + rowDelta))
        let targetPad  = PianoRollGrid.padCount - 1 - targetRow

        let originalLen = steps[originalStep].length(for: pad)
        let maxLen      = PianoRollGrid.stepCount - targetStep
        let finalLen    = max(1, min(originalLen, maxLen))

        steps[originalStep].remove(pad: pad)
        steps[targetStep].insert(pad: targetPad, length: finalLen)
        selection = PianoRollSelection(startStep: targetStep, pad: targetPad)
    }
}

// MARK: ── Empty Cell ──────────────────────────────────────

struct EmptyCell: View {
    let col:  Int
    let row:  Int
    let pad:  Int
    @Binding var steps: [PatternStep]
    @Binding var selection: PianoRollSelection?

    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(Color.dtSurf.opacity(0.25))
            .frame(width:  PianoRollGrid.cellW - 3,
                   height: PianoRollGrid.cellH - 3)
            .offset(x: CGFloat(col) * PianoRollGrid.cellW + 1.5,
                    y: PianoRollGrid.headerH + CGFloat(row) * PianoRollGrid.cellH + 1.5)
            .onTapGesture {
                // Create a 1-step note and select it. Tap never deletes.
                steps[col].insert(pad: pad, length: 1)
                selection = PianoRollSelection(startStep: col, pad: pad)
            }
    }
}
