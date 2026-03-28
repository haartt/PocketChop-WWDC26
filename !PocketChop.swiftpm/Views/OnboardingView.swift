// ============================================================
// OnboardingView.swift
// Full-screen onboarding shown on first app launch.
// Controlled by @AppStorage("hasSeenOnboarding") so it only
// appears once.  Each page uses the app's dark design language:
// dtBG / dtPanel / dtOrange / monospaced type.
// ============================================================

import SwiftUI

// MARK: ── Onboarding Page Model ───────────────────────────

struct OnboardingPage {
    let tag:         String          // small uppercase label above title
    let title:       String
    let body:        String
    let steps:       [(String, String)]   // (number, description)
    let icon:        String          // SF Symbol name
    let iconColor:   Color
}

private let pages: [OnboardingPage] = [

    OnboardingPage(
        tag:       "Welcome",
        title:     "POCKET CHOP",
        body:      "A professional sample slicer and step sequencer built for iPad. Import any audio file, slice it into chops, play them live on the pads, and build patterns in the piano roll.",
        steps:     [],
        icon:      "waveform",
        iconColor: .dtOrange
    ),

    OnboardingPage(
        tag:       "Step 1",
        title:     "IMPORT A SAMPLE",
        body:      "Everything starts with audio. Tap IMPORT in the top bar to load any file from your device.",
        steps:     [
            ("1", "Tap the orange IMPORT button in the top-right corner."),
            ("2", "Pick any MP3, WAV, AIF or M4A file from Files."),
            ("3", "The waveform appears instantly in the display area."),
        ],
        icon:      "waveform.badge.plus",
        iconColor: .dtOrange
    ),

    OnboardingPage(
        tag:       "Step 2",
        title:     "SLICE INTO CHOPS",
        body:      "Chops are named regions of your sample — each one becomes a pad. Use the toolbar below the waveform to create them.",
        steps:     [
            ("÷2–÷16", "Auto-slice the sample into 2, 4, 8 or 16 equal chops instantly."),
            ("ADD",    "Draw a custom chop: drag the amber handles to set start and end, then tap CONFIRM."),
            ("←  →",   "Left handle drags the whole chop. Right handle resizes it. Tap a chop to select it."),
        ],
        icon:      "scissors",
        iconColor: .dtCyan
    ),

    OnboardingPage(
        tag:       "Step 3",
        title:     "PLAY THE PADS",
        body:      "Each chop maps to one of the 16 pads. Tap a pad to trigger its chop. All 16 pads can play simultaneously.",
        steps:     [
            ("1", "Touch any pad to hear its chop play immediately — no latency."),
            ("2", "Tap a pad once to select it; the knobs at the top will show its FX and ADSR."),
            ("3", "The waveform inside each pad shows the chop's audio content."),
        ],
        icon:      "square.grid.4x3.fill",
        iconColor: Color(red: 0.4, green: 0.9, blue: 0.4)
    ),

    OnboardingPage(
        tag:       "Step 4",
        title:     "FX & ADSR",
        body:      "Each pad has its own effects chain and amplitude envelope. Select a pad, then dial in the knobs.",
        steps:     [
            ("FX",    "Delay mix, reverb mix, pitch (±24 semitones) and time-stretch rate per pad."),
            ("ADSR",  "Attack, Decay, Sustain and Release shape how each chop sounds when triggered."),
            ("ALL",   "With no pad selected the knobs target all 16 pads at once."),
        ],
        icon:      "dial.medium.fill",
        iconColor: .dtAmber
    ),

    OnboardingPage(
        tag:       "Step 5",
        title:     "RECORD A PATTERN",
        body:      "The transport bar at the bottom controls playback and live pattern recording.",
        steps:     [
            ("▶",    "Press play to start the 64-step sequencer. BPM is scrubbed by dragging up or down."),
            ("●",    "Arm PATTERN record, then tap pads in time — note lengths are captured automatically."),
            ("CLICK","Toggle the metronome for a steady quarter-note click while you record."),
        ],
        icon:      "metronome.fill",
        iconColor: .dtCyan
    ),

    OnboardingPage(
        tag:       "Step 6",
        title:     "PIANO ROLL",
        body:      "Every saved pattern can be edited note-by-note in the piano roll. Tap the pencil icon on any pattern row.",
        steps:     [
            ("Tap",         "Tap an empty cell to place a note; tap an existing note to select it."),
            ("Drag",        "Drag a selected note horizontally (time) or vertically (pad / pitch)."),
            ("Double tap",  "Double-tap a selected note to delete it. No other gesture deletes notes."),
        ],
        icon:      "pianokeys",
        iconColor: Color(red: 0.7, green: 0.4, blue: 1.0)
    ),

    OnboardingPage(
        tag:       "Step 7",
        title:     "RECORD AUDIO",
        body:      "Capture the full engine output — everything you play, including FX — directly to a file.",
        steps:     [
            ("1", "Switch the record mode selector to AUDIO in the transport bar."),
            ("2", "Press the record button. An amber indicator shows recording is active."),
            ("3", "Press stop. The file appears in the RECORDINGS panel; tap play/stop to preview it or share it."),
        ],
        icon:      "waveform.circle.fill",
        iconColor: Color(red: 1.0, green: 0.4, blue: 0.6)
    ),

    OnboardingPage(
        tag:       "Ready",
        title:     "LET'S MAKE NOISE",
        body:      "A default audio file made by me is already loaded so you can start immediately. Import your own whenever you like.",
        steps:     [],
        icon:      "music.note",
        iconColor: .dtOrange
    ),
]

// MARK: ── Onboarding View ─────────────────────────────────

struct OnboardingView: View {
    @AppStorage("hasSeenOnboarding_v1") private var hasSeenOnboarding = false
    @State private var currentIndex = 0
    @State private var animating    = false

    private var page: OnboardingPage { pages[currentIndex] }
    private var isLast: Bool { currentIndex == pages.count - 1 }

    var body: some View {
        ZStack {
            Color.dtBG.ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Progress bar ──────────────────────────
                progressBar
                    .padding(.horizontal, 24)
                    .padding(.top, 20)

                Spacer(minLength: 0)

                // ── Icon ──────────────────────────────────
                iconBlock
                    .padding(.bottom, 28)

                // ── Text content ──────────────────────────
                textBlock
                    .padding(.horizontal, 32)

                Spacer(minLength: 0)

                // ── Steps ─────────────────────────────────
                if !page.steps.isEmpty {
                    stepsBlock
                        .padding(.horizontal, 32)
                        .padding(.bottom, 28)
                }

                Spacer(minLength: 0)

                // ── Navigation ────────────────────────────
                navBlock
                    .padding(.horizontal, 32)
                    .padding(.bottom, 36)
            }
        }
        .opacity(animating ? 0 : 1)
    }

    // MARK: Sub-views

    private var progressBar: some View {
        HStack(spacing: 5) {
            ForEach(0..<pages.count, id: \.self) { i in
                Capsule()
                    .fill(i <= currentIndex ? Color.dtOrange : Color.dtSurf)
                    .frame(height: 3)
                    .animation(.easeInOut(duration: 0.25), value: currentIndex)
            }
        }
        .frame(height: 3)
    }

    private var iconBlock: some View {
        ZStack {
            Circle()
                .fill(page.iconColor.opacity(0.12))
                .frame(width: 96, height: 96)
            Circle()
                .stroke(page.iconColor.opacity(0.25), lineWidth: 1)
                .frame(width: 96, height: 96)
            Image(systemName: page.icon)
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(page.iconColor)
        }
        .id(currentIndex)          // forces re-render on page change
        .transition(.scale(scale: 0.85).combined(with: .opacity))
    }

    private var textBlock: some View {
        VStack(spacing: 10) {
            Text(page.tag.uppercased())
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .foregroundColor(.dtDim)
                .kerning(3)

            Text(page.title)
                .font(.system(size: 22, weight: .black, design: .monospaced))
                .foregroundColor(.dtFull)
                .kerning(2)
                .multilineTextAlignment(.center)

            Text(page.body)
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(.dtLabel)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.top, 2)
        }
        .id(currentIndex)
        .transition(.opacity)
    }

    @ViewBuilder
    private var stepsBlock: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.dtBorder)
                .frame(height: 1)
                .padding(.bottom, 18)

            VStack(alignment: .leading, spacing: 14) {
                ForEach(page.steps, id: \.0) { (label, text) in
                    HStack(alignment: .top, spacing: 14) {
                        Text(label)
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(.black)
                            .frame(minWidth: 28)
                            .padding(.vertical, 5)
                            .padding(.horizontal, 6)
                            .background(page.iconColor)
                            .cornerRadius(4)
                            .fixedSize()

                        Text(text)
                            .font(.system(size: 13, weight: .regular))
                            .foregroundColor(.dtLabel)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .id(currentIndex)
        .transition(.opacity)
    }

    private var navBlock: some View {
        HStack(spacing: 14) {
            // Skip — always visible until last page
            if !isLast {
                Button {
                    hasSeenOnboarding = true
                } label: {
                    Text("SKIP")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .kerning(1)
                        .foregroundColor(.dtDim)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 14)
                        .background(Color.dtSurf)
                        .cornerRadius(6)
                        .overlay(RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.dtBorder, lineWidth: 0.75))
                }
            }

            // Next / Get started
            Button {
                advance()
            } label: {
                HStack(spacing: 8) {
                    Text(isLast ? "GET STARTED" : "NEXT")
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .kerning(2)
                    if !isLast {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.dtOrange)
                .cornerRadius(6)
            }
        }
    }

    // MARK: Navigation

    private func advance() {
        if isLast {
            withAnimation(.easeIn(duration: 0.18)) { animating = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                hasSeenOnboarding = true
            }
        } else {
            withAnimation(.easeInOut(duration: 0.22)) {
                currentIndex += 1
            }
        }
    }
}
