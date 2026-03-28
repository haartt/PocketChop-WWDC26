// ============================================================
// ContentView.swift
// Root SwiftUI view.  Owns top-level layout and file importer.
// ============================================================

import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {

    @StateObject private var engine = SamplerEngine()

    // Waveform / chop add state
    @State private var showPicker      = false
    @State private var chopStart       = 0.2
    @State private var chopEnd         = 0.8
    @State private var isAddingChop    = false

    // Knob row state
    @State private var allFX           = PadFX()
    @State private var allADSR         = PadADSR()
    @State private var activeKnobTab:  KnobRow.KnobTab = .fx

    // Pattern save name
    @State private var savePatternName = "PATTERN"

    var body: some View {
        ZStack {
            Color.dtBG.ignoresSafeArea()

            VStack(spacing: 0) {
                TopBar(engine: engine, showPicker: $showPicker)
                    .frame(height: 44)

                VStack(spacing: 0) {
                    WaveformPanel(engine: engine,
                                  chopStart: $chopStart,
                                  chopEnd:   $chopEnd,
                                  isAddingChop: $isAddingChop)
                        .frame(height: 170)

                    ChopToolbar(engine: engine,
                                chopStart:    $chopStart,
                                chopEnd:      $chopEnd,
                                isAddingChop: $isAddingChop)
                        .frame(height: 40)

                    divider

                    HStack(spacing: 0) {
                        PatternManager(engine: engine, saveName: $savePatternName)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        Rectangle().fill(Color.dtBorder)
                            .frame(width: 1)

                        RecordingsPanel(engine: engine)
                            .frame(width: 260)
                    }
                    .frame(maxHeight: .infinity)

                    divider

                    KnobRow(engine: engine,
                            allFX:     $allFX,
                            allADSR:   $allADSR,
                            activeTab: $activeKnobTab)
                        .frame(height: 118)

                    divider

                    PadsPanel(engine: engine)
                        .frame(height: 225)

                    PatternBar(engine: engine)
                        .frame(height: 52)
                }
            }
        }
        .fileImporter(
            isPresented: $showPicker,
            allowedContentTypes: [
                .audio,
                UTType(filenameExtension: "mp3") ?? .audio,
                UTType(filenameExtension: "wav") ?? .audio,
                UTType(filenameExtension: "aif") ?? .audio,
                UTType(filenameExtension: "m4a") ?? .audio,
            ],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                engine.loadFile(url: url)
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.dtBorder).frame(height: 1)
    }
}
