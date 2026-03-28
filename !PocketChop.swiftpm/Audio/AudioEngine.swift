// ============================================================
// AudioEngine.swift
// Owns the AVAudioEngine graph: 16 independent signal chains.
// Keeps audio concerns completely separate from sequencer /
// pattern state.
// ============================================================

import AVFoundation

final class AudioEngine {

    // MARK: ── State ───────────────────────────────────────

    private(set) var isRunning = false
    private(set) var sampleRate: Double = 44100
    private(set) var fileFormat: AVAudioFormat?

    private let engine = AVAudioEngine()
    private var players:  [Int: AVAudioPlayerNode]   = [:]
    private var pitchFX:  [Int: AVAudioUnitTimePitch] = [:]
    private var delayFX:  [Int: AVAudioUnitDelay]     = [:]
    private var reverbFX: [Int: AVAudioUnitReverb]    = [:]

    // Metronome
    private let metronomePlayer = AVAudioPlayerNode()
    private var clickBeat:  AVAudioPCMBuffer?
    private var clickTick:  AVAudioPCMBuffer?

    // Output recording
    private var recordingFile: AVAudioFile?
    private var isRecordingOutput = false

    // Callback so SamplerEngine can observe pad completion
    var onPadFinished: ((Int) -> Void)?

    // MARK: ── Session ─────────────────────────────────────

    /// Must be called before any other method (e.g. in SamplerEngine.init).
    func configureSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)

            // Re-start engine after an interruption (phone call, etc.)
            NotificationCenter.default.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: session, queue: .main
            ) { [weak self] note in
                guard let type = note.userInfo?[AVAudioSessionInterruptionTypeKey]
                        as? AVAudioSession.InterruptionType,
                      type == .ended else { return }
                try? self?.engine.start()
            }
        } catch {
            print("[AudioEngine] session error:", error)
        }
    }

    // MARK: ── Rebuild ─────────────────────────────────────

    /// Tears down and rebuilds all 16 chains.
    /// Only call when chop *count* changes, not on every boundary drag.
    func rebuild(format: AVAudioFormat) {
        engine.stop()

        // Detach everything
        players.values.forEach  { engine.detach($0) }
        pitchFX.values.forEach  { engine.detach($0) }
        delayFX.values.forEach  { engine.detach($0) }
        reverbFX.values.forEach { engine.detach($0) }
        players = [:]; pitchFX = [:]; delayFX = [:]; reverbFX = [:]

        fileFormat = format
        sampleRate = format.sampleRate
        let mix = engine.mainMixerNode

        for i in 0..<16 {
            let pl = AVAudioPlayerNode()
            let pt = AVAudioUnitTimePitch()
            let dl = AVAudioUnitDelay()
            let rv = AVAudioUnitReverb()

            rv.loadFactoryPreset(.plate); rv.wetDryMix = 0
            dl.wetDryMix = 0; dl.delayTime = 0.25; dl.feedback = 35
            pt.pitch = 0; pt.rate = 1

            engine.attach(pl); engine.attach(pt)
            engine.attach(dl); engine.attach(rv)

            engine.connect(pl, to: pt, format: format)
            engine.connect(pt, to: dl, format: format)
            engine.connect(dl, to: rv, format: format)
            engine.connect(rv, to: mix, format: format)

            players[i]  = pl
            pitchFX[i]  = pt
            delayFX[i]  = dl
            reverbFX[i] = rv
        }

        // Metronome chain
        if engine.attachedNodes.first(where: { $0 === metronomePlayer }) == nil {
            let mono = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
            engine.attach(metronomePlayer)
            engine.connect(metronomePlayer, to: mix, format: mono)
        }

        start()
        buildClickBuffers()
    }

    private func start() {
        do { try engine.start(); isRunning = true }
        catch { print("[AudioEngine] start error:", error) }
    }

    // MARK: ── FX application ──────────────────────────────

    func applyFX(_ fx: PadFX, to pad: Int) {
        guard pad < 16 else { return }
        pitchFX[pad]?.pitch      = fx.pitch * 100
        pitchFX[pad]?.rate       = fx.timeRate
        delayFX[pad]?.wetDryMix  = fx.delayMix  * 100
        reverbFX[pad]?.wetDryMix = fx.reverbMix * 100
    }

    // MARK: ── Trigger ─────────────────────────────────────

    /// Schedules a slice of `fullBuffer` on pad `index`.
    /// `adsr` is baked into a *cached* buffer — only reallocated when
    /// the chop boundaries or ADSR values change (caller's responsibility
    /// to pass a fresh buffer only when needed via `sliceCache`).
    func triggerPad(index: Int, buffer: AVAudioPCMBuffer, gateSecs: Double? = nil) {
        guard let pl = players[index] else { return }

        pl.stop()
        pl.scheduleBuffer(buffer, at: nil, options: .interrupts) { [weak self] in
            self?.onPadFinished?(index)
        }
        pl.play()

        if let secs = gateSecs {
            DispatchQueue.main.asyncAfter(deadline: .now() + secs) { [weak self] in
                self?.stopPad(index)
            }
        }
    }

    func stopPad(_ index: Int) {
        players[index]?.stop()
    }

    // MARK: ── Metronome ───────────────────────────────────

    private func buildClickBuffers() {
        let fmt = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!

        func sine(freq: Double, dur: Double, amp: Float) -> AVAudioPCMBuffer? {
            let n = AVAudioFrameCount(dur * sampleRate)
            guard let b = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: n),
                  let ch = b.floatChannelData else { return nil }
            b.frameLength = n
            let decay = Float(dur * sampleRate * 0.4)
            for i in 0..<Int(n) {
                ch[0][i] = amp * exp(-Float(i) / decay)
                    * Float(sin(2 * .pi * freq * Double(i) / sampleRate))
            }
            return b
        }

        clickBeat = sine(freq: 1200, dur: 0.05, amp: 0.9)
        clickTick = sine(freq: 800,  dur: 0.04, amp: 0.55)
    }

    func tickMetronome(step: Int) {
        guard let buf = (step % 4 == 0) ? clickBeat : clickTick else { return }
        metronomePlayer.scheduleBuffer(buf, at: nil, options: .interrupts)
        if !metronomePlayer.isPlaying { metronomePlayer.play() }
    }

    // MARK: ── Output Recording ──────────────────────────────

    /// Starts recording the full engine output (main mixer) into the
    /// provided file URL. The file is written as linear PCM, which the
    /// Files app can preview and share.
    func startOutputRecording(to url: URL) {
        guard !isRecordingOutput else { return }

        let mix = engine.mainMixerNode
        let format = mix.outputFormat(forBus: 0)

        do {
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            recordingFile = file
            isRecordingOutput = true

            mix.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
                guard let self, let file = self.recordingFile else { return }
                do {
                    try file.write(from: buffer)
                } catch {
                    print("[AudioEngine] recording write error:", error)
                }
            }
        } catch {
            print("[AudioEngine] startOutputRecording error:", error)
        }
    }

    /// Stops an active output recording and removes the mixer tap.
    func stopOutputRecording() {
        guard isRecordingOutput else { return }
        engine.mainMixerNode.removeTap(onBus: 0)
        isRecordingOutput = false
        recordingFile = nil
    }
}
