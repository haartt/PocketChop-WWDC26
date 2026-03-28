// ============================================================
// TopBar.swift
// App header: branding, file info tags, IMPORT button.
// ============================================================

import SwiftUI

struct TopBar: View {
    @ObservedObject var engine: SamplerEngine
    @Binding var showPicker: Bool

    var body: some View {
        HStack(spacing: 0) {
            // Branding
            HStack(spacing: 5) {
                Rectangle()
                    .fill(Color.dtOrange)
                    .frame(width: 3, height: 18)
                    .cornerRadius(1)
                    .padding()
                Text("POCKET")
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                    .foregroundColor(.dtFull).kerning(4)
                Text("CHOP")
                    .font(.system(size: 13, weight: .heavy, design: .monospaced))
                    .foregroundColor(.dtOrange)
                    .kerning(4)
            }
            .padding(.leading, 14)

            // File info
            if engine.isLoaded {
                HStack(spacing: 6) {
                    Spacer().frame(width: 16)
                    ScreenTag(text: engine.fileName)
                    ScreenTag(text: String(format: "%.1fs", engine.duration))
                    ScreenTag(text: "\(engine.chops.count) CHOP\(engine.chops.count == 1 ? "" : "S")")
                }
            }

            Spacer()

            // Import button
            Button { showPicker = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "waveform.badge.plus")
                        .font(.system(size: 11, weight: .bold))
                    Text("IMPORT")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .kerning(2)
                }
                .foregroundColor(.black)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(Color.dtOrange)
                .cornerRadius(4)
            }
            .padding(.trailing, 14)
        }
        .background(Color.dtPanel)
        .overlay(Rectangle().fill(Color.dtBorder).frame(height: 1), alignment: .bottom)
    }
}
