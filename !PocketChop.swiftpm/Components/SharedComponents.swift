// ============================================================
// SharedComponents.swift
// Reusable UI primitives used across multiple feature panels.
// ============================================================

import SwiftUI
import UIKit

// MARK: ── Small toolbar button ────────────────────────────

struct DTSmallButton: View {
    let label:  String
    var icon:   String? = nil
    var accent: Color   = .dtOrange
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon {
                    Image(systemName: icon).font(.system(size: 10, weight: .bold))
                }
                Text(label)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .kerning(0.8)
            }
            .foregroundColor(active ? .black : accent)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(active ? accent : accent.opacity(0.12))
            .cornerRadius(3)
            .overlay(RoundedRectangle(cornerRadius: 3)
                .stroke(accent.opacity(0.35), lineWidth: 0.75))
        }
    }
}

// MARK: ── Screen info tag ─────────────────────────────────

struct ScreenTag: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(.dtOrange)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Color.dtOrange.opacity(0.12))
            .cornerRadius(3)
            .overlay(RoundedRectangle(cornerRadius: 3)
                .stroke(Color.dtOrange.opacity(0.3), lineWidth: 0.5))
    }
}

// MARK: ── Horizontal Knob ─────────────────────────────────

struct HorizontalKnob: View {
    let label:      String
    let sub:        String
    @Binding var val: Double
    let range:      ClosedRange<Double>
    let fmt:        (Double) -> String
    let color:      Color
    let defaultVal: Double
    var bipolar:    Bool = false

    @GestureState private var dragBase: Double = .nan

    private var norm: Double {
        (val - range.lowerBound) / (range.upperBound - range.lowerBound)
    }

    var body: some View {
        VStack(spacing: 3) {
            ZStack {
                // Track
                Circle()
                    .trim(from: 0, to: 0.75)
                    .stroke(Color.dtBorder,
                            style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .frame(width: 60, height: 60)
                    .rotationEffect(.degrees(135))

                // Fill arc
                if bipolar {
                    let centre = 0.375
                    let arcPos = norm * 0.75
                    if norm > 0.5 {
                        Circle()
                            .trim(from: CGFloat(centre), to: CGFloat(arcPos))
                            .stroke(color, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                            .frame(width: 60, height: 60)
                            .rotationEffect(.degrees(135))
                    } else if norm < 0.5 {
                        Circle()
                            .trim(from: CGFloat(arcPos), to: CGFloat(centre))
                            .stroke(color, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                            .frame(width: 60, height: 60)
                            .rotationEffect(.degrees(135))
                    }
                    // Centre tick
                    Rectangle()
                        .fill(Color.dtDim.opacity(0.55))
                        .frame(width: 2, height: 6)
                        .offset(y: -33)
                } else {
                    Circle()
                        .trim(from: 0, to: CGFloat(norm * 0.75))
                        .stroke(color, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                        .frame(width: 60, height: 60)
                        .rotationEffect(.degrees(135))
                }

                // Cap
                Circle()
                    .fill(RadialGradient(
                        colors: [Color(white: 0.26), Color(white: 0.12)],
                        center: .topLeading, startRadius: 2, endRadius: 30))
                    .frame(width: 46, height: 46)
                    .shadow(color: .black.opacity(0.6), radius: 4, x: 0, y: 3)

                // Indicator dot
                Circle()
                    .fill(color)
                    .frame(width: 4, height: 4)
                    .offset(y: -17)
                    .rotationEffect(.degrees(-135 + 270 * norm))

                // Value label
                Text(fmt(val))
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(color)
            }
            .frame(width: 60, height: 60)
            // Vertical drag to scrub value
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($dragBase) { _, state, _ in
                        if state.isNaN { state = val }
                    }
                    .onChanged { g in
                        let base = dragBase.isNaN ? val : dragBase
                        let span = range.upperBound - range.lowerBound
                        val = max(range.lowerBound,
                                  min(range.upperBound,
                                      base - Double(g.translation.height) / 150.0 * span))
                    }
            )
            // Double-tap resets to default
            .simultaneousGesture(TapGesture(count: 2).onEnded { val = defaultVal })

            VStack(spacing: 0) {
                Text(label)
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(.dtFull)
                    .kerning(0.5)
                Text(sub)
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .foregroundColor(.dtDim)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }
}

// MARK: ── Zero-latency touch view ─────────────────────────
// Bypasses SwiftUI gesture recognition delay so pad triggers
// fire the instant a finger lands.

struct InstantTouchView: UIViewRepresentable {
    var onDown: () -> Void
    var onUp:   () -> Void

    func makeUIView(context: Context) -> _ImmediateTouchUIView {
        let v = _ImmediateTouchUIView()
        v.onDown = onDown; v.onUp = onUp
        v.backgroundColor = .clear
        return v
    }

    func updateUIView(_ v: _ImmediateTouchUIView, context: Context) {
        v.onDown = onDown; v.onUp = onUp
    }

    /// Internal UIView subclass — prefixed to avoid naming collisions.
    final class _ImmediateTouchUIView: UIView {
        var onDown: (() -> Void)?
        var onUp:   (() -> Void)?
        private var activeTouch: UITouch?

        override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) {
            guard activeTouch == nil, let touch = t.first else { return }
            activeTouch = touch; onDown?()
        }
        override func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) {
            guard t.contains(where: { $0 === activeTouch }) else { return }
            activeTouch = nil; onUp?()
        }
        override func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) {
            activeTouch = nil; onUp?()
        }
        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            bounds.contains(point) ? self : nil
        }
    }
}
