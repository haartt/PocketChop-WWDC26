// ============================================================
// PatternBar.swift
// Transport bar: Play / Stop / Record / BPM / step display /
// metronome / clear.
// ============================================================

import SwiftUI

struct PatternBar: View {
    @ObservedObject var engine: SamplerEngine
    @GestureState private var bpmBase: Double = .nan

    private enum RecordMode {
        case pattern
        case audio
    }

    @State private var recordMode: RecordMode = .pattern

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color.dtBorder).frame(height: 1)

            HStack(spacing: 8) {
                // ── Record ───────────────────────────────────────────────
                Button {
                    switch recordMode {
                    case .pattern:
                        engine.toggleRecord()
                    case .audio:
                        engine.isRecordingAudio
                            ? engine.stopAudioRecording()
                            : engine.startAudioRecording()
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(isRecordingActive ? activeRecordColor : .dtDim)
                            .frame(width: 12, height: 12)
                        if isRecordingActive {
                            Circle()
                                .stroke(activeRecordColor, lineWidth: 1)
                                .frame(width: 18, height: 18)
                                .opacity(0.6)
                        }
                    }
                    .padding(.horizontal, 11).padding(.vertical, 7)
                    .background(Color.dtSurf)
                    .cornerRadius(3)
                    .overlay(RoundedRectangle(cornerRadius: 3)
                        .stroke(isRecordingActive ? activeRecordColor : Color.dtBorder,
                                lineWidth: 0.75))
                }

                // ── Record mode selector ────────────────────────────────
                HStack(spacing: 0) {
                    modeButton(title: "PATTERN", isSelected: recordMode == .pattern) {
                        recordMode = .pattern
                    }
                    modeButton(title: "AUDIO", isSelected: recordMode == .audio) {
                        recordMode = .audio
                    }
                }

                // ── Play / Stop ───────────────────────────────────────────
                Button {
                    engine.isPlaying ? engine.stopSequencer() : engine.startSequencer()
                } label: {
                    Image(systemName: engine.isPlaying ? "stop.fill" : "play.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(engine.isPlaying ? .dtOrange : .dtLabel)
                        .padding(.horizontal, 11).padding(.vertical, 7)
                        .background(engine.isPlaying ? Color.dtOrange.opacity(0.14) : Color.dtSurf)
                        .cornerRadius(3)
                        .overlay(RoundedRectangle(cornerRadius: 3)
                            .stroke(engine.isPlaying ? Color.dtOrange : Color.dtBorder,
                                    lineWidth: 0.75))
                }

                // ── BPM scrub ─────────────────────────────────────────────
                VStack(spacing: 1) {
                    Text("BPM")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(.dtDim)
                    Text("\(Int(engine.bpm))")
                        .font(.system(size: 14, weight: .black, design: .monospaced))
                        .foregroundColor(.dtOrange)
                }
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .updating($bpmBase) { _, state, _ in
                            if state.isNaN { state = engine.bpm }
                        }
                        .onChanged { v in
                            let base = bpmBase.isNaN ? engine.bpm : bpmBase
                            engine.bpm = max(40, min(200, base - Double(v.translation.height) * 0.5))
                        }
                )
                .padding(.horizontal, 4)

                Rectangle().fill(Color.dtBorder).frame(width: 1, height: 26)

                // ── Step indicator (64 steps, compact + auto-scroll) ──────
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 1) {
                            ForEach(0..<64, id: \.self) { i in
                                let isCurrent = engine.isPlaying && engine.currentStep == i
                                let hasNote   = !engine.pattern[i].pads.isEmpty
                                let isBeat    = i % 4 == 0

                                RoundedRectangle(cornerRadius: 1)
                                    .fill(isCurrent
                                          ? Color.dtOrange
                                          : hasNote
                                            ? Color.dtOrange.opacity(0.45)
                                            : isBeat
                                              ? Color.dtSurf.opacity(0.8)
                                              : Color.dtSurf.opacity(0.45))
                                    .frame(width: 5, height: isCurrent ? 20 : isBeat ? 13 : 10)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 1)
                                            .stroke(isCurrent
                                                    ? Color.dtOrange
                                                    : hasNote
                                                      ? Color.dtOrange.opacity(0.3)
                                                      : Color.clear,
                                                    lineWidth: 0.5)
                                    )
                                    .animation(.spring(response: 0.1, dampingFraction: 0.6),
                                               value: isCurrent)
                                    .id(i)
                            }
                        }
                        .padding(.horizontal, 2)
                        .frame(height: 26)
                    }
                    .frame(maxWidth: .infinity)
                    .onChange(of: engine.currentStep) { step in
                        guard engine.isPlaying else { return }
                        withAnimation(.linear(duration: 0.08)) {
                            proxy.scrollTo(step, anchor: .center)
                        }
                    }
                }

                Spacer()

                // ── Metronome ─────────────────────────────────────────────
                Button { engine.metronomeOn.toggle() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "metronome")
                            .font(.system(size: 11, weight: .bold))
                        Text("CLICK")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .kerning(1)
                    }
                    .foregroundColor(engine.metronomeOn ? .black : .dtDim)
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(engine.metronomeOn ? Color.dtCyan : Color.dtSurf)
                    .cornerRadius(3)
                    .overlay(RoundedRectangle(cornerRadius: 3)
                        .stroke(engine.metronomeOn ? Color.dtCyan : Color.dtBorder,
                                lineWidth: 0.75))
                }

                // ── Clear ─────────────────────────────────────────────────
                Button {
                    engine.pattern = .init(repeating: PatternStep(), count: 64)
                } label: {
                    Text("CLR")
                        .font(.system(size: 10, weight: .black, design: .monospaced)).kerning(1)
                        .foregroundColor(.dtDim)
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .background(Color.dtSurf).cornerRadius(3)
                        .overlay(RoundedRectangle(cornerRadius: 3)
                            .stroke(Color.dtBorder, lineWidth: 0.75))
                }
                .padding(.trailing, 8)
            }
            .padding(.horizontal, 10)
            .frame(maxHeight: .infinity)
            .background(Color.dtPanel)
        }
    }

    private var isRecordingActive: Bool {
        switch recordMode {
        case .pattern: return engine.isRecording
        case .audio:   return engine.isRecordingAudio
        }
    }

    private var activeRecordColor: Color {
        switch recordMode {
        case .pattern: return .dtRed
        case .audio:   return .dtAmber
        }
    }

    private func modeButton(title: String,
                            isSelected: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .kerning(1)
                .foregroundColor(isSelected ? .black : .dtDim)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(isSelected ? Color.dtSurf : Color.clear)
        }
        .background(
            RoundedRectangle(cornerRadius: 3)
                .stroke(isSelected ? Color.dtSurf : Color.dtBorder, lineWidth: 0.75)
        )
    }
}
