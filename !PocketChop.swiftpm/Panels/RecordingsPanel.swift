import SwiftUI

// ============================================================
// RecordingsPanel.swift
// Lists full-mix audio recordings written to the app's
// Documents folder (visible in the Files app).
// ============================================================

struct RecordingsPanel: View {
    @ObservedObject var engine: SamplerEngine

    var body: some View {
        VStack(spacing: 0) {
            header
            content
        }
        .background(Color.dtBG)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Rectangle()
                .fill(Color.dtCyan)
                .frame(width: 2, height: 14)
                .cornerRadius(1)
            Text("RECORDINGS")
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .foregroundColor(.dtFull)
                .kerning(3)
            Spacer()
            Text("\(engine.recordings.count)")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.dtDim)
        }
        .padding(.horizontal, 12)
        .frame(height: 34)
        .background(Color.dtPanel)
        .overlay(
            Rectangle()
                .fill(Color.dtBorder)
                .frame(height: 1),
            alignment: .bottom
        )
    }

    @ViewBuilder
    private var content: some View {
        if engine.recordings.isEmpty {
            VStack(spacing: 8) {
                Spacer()
                Image(systemName: "waveform")
                    .font(.system(size: 22))
                    .foregroundColor(.dtDim)
                Text("NO RECORDINGS YET")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.dtDim)
                    .kerning(2)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.dtBG)
        } else {
            ScrollView {
                LazyVStack(spacing: 1) {
                    ForEach(engine.recordings) { rec in
                        RecordingRow(
                            recording: rec,
                            isPlaying: engine.activeRecordingID == rec.id
                        ) {
                            engine.toggleRecordingPlayback(rec)
                        }
                    }
                }
            }
            .background(Color.dtBG)
        }
    }
}

struct RecordingRow: View {
    let recording: AudioRecording
    let isPlaying: Bool
    let onPlay: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "waveform.circle")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.dtCyan)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 2) {
                Text(recording.name)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.dtFull)
                    .lineLimit(1)
            }

            Spacer()

            Button(action: onPlay) {
                Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(isPlaying ? .dtOrange : .dtCyan)
                    .frame(width: 24, height: 24)
                    .background(Color.dtBG)
                    .cornerRadius(4)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(isPlaying ? Color.dtOrange : Color.dtBorder, lineWidth: 0.75)
                    )
            }

            // Export / share control – surfaces iOS share sheet so
            // the user can "Save to Files" or export elsewhere.
            if #available(iOS 16.0, *) {
                ShareLink(item: recording.url) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.dtLabel)
                        .frame(width: 24, height: 24)
                        .background(Color.dtBG)
                        .cornerRadius(4)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(Color.dtBorder, lineWidth: 0.75)
                        )
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.dtSurf)
        .overlay(
            Rectangle()
                .fill(Color.dtBorder)
                .frame(height: 0.5),
            alignment: .bottom
        )
    }
}

