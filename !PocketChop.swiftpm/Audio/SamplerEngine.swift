// ============================================================
// SamplerEngine.swift
// The single ObservableObject exposed to SwiftUI.
// Coordinates AudioEngine, SliceCache, and Sequencer.
// High-frequency mutable state (chop boundaries, playingPads)
// is kept in focused sub-objects to minimise unnecessary
// whole-view re-renders.
// ============================================================

import SwiftUI
import AVFoundation
import Combine

@MainActor
final class SamplerEngine: NSObject, ObservableObject, AVAudioPlayerDelegate {

    // MARK: ── Published ───────────────────────────────────

    @Published var isLoaded      = false
    @Published var fileName      = ""
    @Published var duration: Double = 0
    @Published var waveform: [Float] = []

    // Chops — use `updateChopBoundary` for drags (no engine rebuild).
    @Published var chops: [Chop] = []

    @Published var padFX:   [PadFX]   = .init(repeating: PadFX(),   count: 16)
    @Published var padADSR: [PadADSR] = .init(repeating: PadADSR(), count: 16)

    @Published var playingPads: Set<Int> = []

    @Published var isRecording = false
    @Published var isPlaying   = false
    @Published var currentStep = 0
    @Published var pattern: [PatternStep] = .init(repeating: PatternStep(), count: 64)
    @Published var savedPatterns: [SavedPattern] = []

    @Published var recordings: [AudioRecording] = []
    @Published var isRecordingAudio = false

    /// Currently playing full-mix recording from the recordings list.
    @Published var activeRecordingID: UUID? = nil

    /// nil = ALL pads targeted by knobs
    @Published var selectedPadIndex: Int? = nil

    @Published var bpm: Double = 120 {
        didSet { sequencer.bpm = bpm }
    }
    @Published var metronomeOn = false {
        didSet { sequencer.metronomeOn = metronomeOn }
    }

    // MARK: ── Subsystems ──────────────────────────────────

    private let audio      = AudioEngine()
    private let sliceCache = SliceCache()
    private let sequencer  = Sequencer()

    private var fullBuffer: AVAudioPCMBuffer?

    /// While recording, tracks which pads are currently held along with
    /// the step at which they started, so we can derive note lengths.
    private var heldRecordingNotes: [Int: Int] = [:]   // pad → startStep

    private var currentRecordingURL: URL?
    private var recordingPlayer: AVAudioPlayer?

    // MARK: ── Init ────────────────────────────────────────

    override init() {
        super.init()
        audio.configureSession()
        wireSequencer()
        audio.onPadFinished = { [weak self] idx in
            DispatchQueue.main.async { self?.playingPads.remove(idx) }
        }
        loadDefaultSample()
    }

    // Loads the bundled default sample on first launch.
    private func loadDefaultSample() {
        // Prefer the actual bundled file in the `Samples` folder.
        let candidates: [(String?, String)] = [
            ("Samples", "meltingPlanets_G#min_140"),
            ("Samples", "meltingPlanets_G_min_140"),
            ("samples", "meltingPlanets_G#min_140"),
            ("samples", "meltingPlanets_G_min_140"),
            (nil,       "meltingPlanets_G#min_140"),
            (nil,       "meltingPlanets_G_min_140"),
        ]

        for (subdir, name) in candidates {
            let resource = subdir.map { "\($0)/\(name)" } ?? name
            if let url = Bundle.main.url(forResource: resource, withExtension: "mp3") {
                loadFile(url: url)
                return
            }
        }

        print("[SamplerEngine] Default sample not found in app bundle.")
    }

    // MARK: ── File Loading ────────────────────────────────

    func loadFile(url: URL) {
        _ = url.startAccessingSecurityScopedResource()
        do {
            let file = try AVAudioFile(forReading: url)
            let fmt  = file.processingFormat
            let fc   = AVAudioFrameCount(file.length)
            guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: fc) else { return }
            try file.read(into: buf)
            buf.frameLength = fc

            duration   = Double(file.length) / fmt.sampleRate
            fileName   = url.deletingPathExtension().lastPathComponent.uppercased()
            fullBuffer = buf

            // Build waveform off-thread
            Task.detached(priority: .userInitiated) { [weak self] in
                let w = WaveformBuilder.build(buf, resolution: 400)
                await MainActor.run {
                    guard let self else { return }
                    self.waveform  = w
                    self.chops     = [Chop(startNorm: 0, endNorm: 1, label: "1")]
                    self.sliceCache.invalidateAll()
                    self.audio.rebuild(format: fmt)
                    self.reapplyAllFX()
                    self.isLoaded  = true
                }
            }
        } catch {
            print("[SamplerEngine] load error:", error)
        }
    }

    // MARK: ── Chop Management ─────────────────────────────

    /// Cheap boundary update — no engine rebuild, invalidates cache entry.
    func updateChopBoundary(index: Int, startNorm: Double, endNorm: Double) {
        guard chops.indices.contains(index) else { return }
        chops[index].startNorm = startNorm
        chops[index].endNorm   = endNorm
        sliceCache.invalidate(pad: index)
    }

    /// Adds a new chop and rebuilds the engine (count changed).
    func addChop(startNorm s: Double, endNorm e: Double) {
        guard chops.count < 16 else { return }
        chops.append(Chop(startNorm: s, endNorm: e, label: "\(chops.count + 1)"))
        rebuildEngine()
    }

    /// Evenly-spaced auto-slice (÷2, ÷4, ÷8, ÷16) across full sample.
    func autoSlice(_ n: Int) {
        let count = min(n, 16)
        chops = (0..<count).map { i in
            let s = Double(i) / Double(count)
            let e = (i == count - 1) ? 1.0 : Double(i + 1) / Double(count)
            return Chop(startNorm: s, endNorm: e, label: "\(i + 1)")
        }
        sliceCache.invalidateAll()
        rebuildEngine()
    }

    func deleteLastChop() {
        guard chops.count > 1 else { return }
        if selectedPadIndex == chops.count - 1 { selectedPadIndex = nil }
        chops.removeLast()
        sliceCache.invalidate(pad: chops.count)
        rebuildEngine()
    }

    // MARK: ── Playback ────────────────────────────────────

    func triggerPad(_ index: Int, gateSecs: Double? = nil) {
        guard isLoaded,
              index < chops.count,
              let full = fullBuffer else { return }

        let chop = chops[index]
        let adsr = padADSR[index]

        guard let buf = sliceCache.buffer(for: index,
                                          chop: chop,
                                          adsr: adsr,
                                          fullBuffer: full,
                                          sampleRate: audio.sampleRate) else { return }
        audio.triggerPad(index: index, buffer: buf, gateSecs: gateSecs)
        playingPads.insert(index)
        
        if isRecording && heldRecordingNotes[index] == nil {
            // Quantise start to the current step, but let the eventual
            // length be derived from how long the pad is held.
            let start = currentStep
            heldRecordingNotes[index] = start
            pattern[start].insert(pad: index, length: 1)
        }
    }

    func releasePad(_ index: Int) {
        audio.stopPad(index)
        playingPads.remove(index)

        // When recording, convert held duration into a step length.
        if let startStep = heldRecordingNotes.removeValue(forKey: index) {
            let totalSteps: Int = 64
            let endStep = currentStep >= startStep
                ? currentStep
                : currentStep + totalSteps
            let len = max(1, min(totalSteps, endStep - startStep + 1))
            pattern[startStep].setLength(len, for: index)
        }
    }

    // MARK: ── FX / ADSR ───────────────────────────────────

    func setFX(_ fx: PadFX, pad: Int) {
        guard pad < 16 else { return }
        padFX[pad] = fx
        audio.applyFX(fx, to: pad)
        sliceCache.invalidate(pad: pad)   // pitch/rate affect baked result
    }

    func setFXAll(_ fx: PadFX) {
        padFX = .init(repeating: fx, count: 16)
        for i in 0..<16 { audio.applyFX(fx, to: i) }
        sliceCache.invalidateAll()
    }

    func setADSR(_ a: PadADSR, pad: Int) {
        guard pad < 16 else { return }
        padADSR[pad] = a
        sliceCache.invalidate(pad: pad)
    }

    func setADSRAll(_ a: PadADSR) {
        padADSR = .init(repeating: a, count: 16)
        sliceCache.invalidateAll()
    }

    // MARK: ── Sequencer Control ───────────────────────────

    func startSequencer() { sequencer.start() }

    func stopSequencer() { sequencer.stop() }

    func toggleRecord() {
        if isRecording {
            sequencer.stopRecording()
            isRecording = false
            heldRecordingNotes.removeAll()
        } else {
            pattern     = .init(repeating: PatternStep(), count: 64)
            currentStep = 0
            isRecording = true
            heldRecordingNotes.removeAll()
            sequencer.startRecording()
        }
    }

    // MARK: ── Audio Recording (full mix) ────────────────────

    func startAudioRecording() {
        guard !isRecordingAudio else { return }

        let fm = FileManager.default
        guard let dir = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return }

        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = dateFormatter.string(from: Date())
        let fileName = "CHOPTAKT-\(stamp)"
        let url = dir.appendingPathComponent(fileName).appendingPathExtension("caf")

        audio.startOutputRecording(to: url)
        currentRecordingURL = url
        isRecordingAudio = true

        let rec = AudioRecording(
            name: url.deletingPathExtension().lastPathComponent,
            url: url,
            created: Date()
        )
        recordings.insert(rec, at: 0)
    }

    func stopAudioRecording() {
        guard isRecordingAudio else { return }
        audio.stopOutputRecording()
        isRecordingAudio = false
        currentRecordingURL = nil
    }

    // MARK: ── Recording playback (Recordings panel) ────────

    /// Taps on a recording row use this deterministic toggle:
    /// - If the tapped row is already active, playback stops immediately.
    /// - Otherwise, any existing playback stops and the new recording starts.
    func toggleRecordingPlayback(_ recording: AudioRecording) {
        if activeRecordingID == recording.id {
            stopCurrentRecordingPlayback()
        } else {
            startRecordingPlayback(recording)
        }
    }

    private func startRecordingPlayback(_ recording: AudioRecording) {
        stopCurrentRecordingPlayback()

        do {
            let player = try AVAudioPlayer(contentsOf: recording.url)
            recordingPlayer = player
            player.delegate = self
            player.prepareToPlay()
            player.play()
            activeRecordingID = recording.id
        } catch {
            print("[SamplerEngine] playRecording error:", error)
            recordingPlayer = nil
            activeRecordingID = nil
        }
    }

    private func stopCurrentRecordingPlayback() {
        recordingPlayer?.stop()
        recordingPlayer = nil
        activeRecordingID = nil
    }

    // MARK: ── Pattern Library ─────────────────────────────

    func saveCurrentPattern(name: String) {
        savedPatterns.append(SavedPattern(name: name, steps: pattern))
    }

    func newEmptyPattern(name: String) {
        savedPatterns.append(SavedPattern(name: name,
                                          steps: .init(repeating: PatternStep(), count: 64)))
    }

    func loadPattern(_ saved: SavedPattern) { pattern = saved.steps }

    func deleteSavedPattern(id: UUID) {
        savedPatterns.removeAll { $0.id == id }
    }

    func updateSavedPattern(_ updated: SavedPattern) {
        guard let i = savedPatterns.firstIndex(where: { $0.id == updated.id }) else { return }
        savedPatterns[i] = updated
    }

    // MARK: ── Private helpers ─────────────────────────────

    private func rebuildEngine() {
        guard let fmt = fullBuffer?.format else { return }
        audio.rebuild(format: fmt)
        reapplyAllFX()
    }

    private func reapplyAllFX() {
        for i in 0..<16 { audio.applyFX(padFX[i], to: i) }
    }

    private func wireSequencer() {
        sequencer.bpm = bpm
        sequencer.onStop = { [weak self] in
            guard let self else { return }
            self.isPlaying   = false
            self.isRecording = false
            self.currentStep = 0
        }
        sequencer.onStep = { [weak self] step, stepDur in
            guard let self else { return }
            self.currentStep = step
            self.isPlaying   = true
            
            if self.metronomeOn, step % 2 == 0 {
                self.audio.tickMetronome(step: step / 2)
            }

            for pad in self.pattern[step].pads {
                let gate = Double(self.pattern[step].length(for: pad)) * stepDur
                self.triggerPad(pad, gateSecs: gate)
            }
        }
    }

    // MARK: ── AVAudioPlayerDelegate ─────────────────────────

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard player === recordingPlayer else { return }
        recordingPlayer = nil
        activeRecordingID = nil
    }
}
