// ============================================================
// Sequencer.swift
// 16-step sequencer that runs on a dedicated background thread
// so UI load (drags, scrolls) never causes timing drift.
// ============================================================

import Foundation

final class Sequencer {

    // MARK: ── Public state ────────────────────────────────

    var bpm: Double = 120 {
        didSet { if isPlaying { reschedule() } }
    }
    var metronomeOn = false
    private(set) var isPlaying    = false
    private(set) var isRecording  = false
    private(set) var currentStep  = 0

    // MARK: ── Callbacks (called on main thread) ───────────

    /// Called every step tick — fire pads, advance UI.
    var onStep: ((_ step: Int, _ stepDuration: Double) -> Void)?
    /// Called when the sequencer stops.
    var onStop: (() -> Void)?

    // MARK: ── Internals ───────────────────────────────────

    private var timer:    DispatchSourceTimer?
    private let queue =   DispatchQueue(label: "com.choptakt.sequencer",
                                        qos: .userInteractive)

    // MARK: ── Control ─────────────────────────────────────

    func start() {
        guard !isPlaying else { return }
        isPlaying   = true
        currentStep = 0
        reschedule()
    }

    func stop() {
        timer?.cancel(); timer = nil
        isPlaying   = false
        isRecording = false
        currentStep = 0
        DispatchQueue.main.async { self.onStop?() }
    }

    func startRecording() {
        isRecording = true
        if !isPlaying { start() }
    }

    func stopRecording() { isRecording = false }

    // MARK: ── Timer ───────────────────────────────────────

    private func reschedule() {
        timer?.cancel()

        let interval = stepInterval
        let t = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        // .strict flag requests high-resolution timing on Apple platforms.
        t.schedule(deadline: .now(), repeating: interval, leeway: .microseconds(200))
        t.setEventHandler { [weak self] in self?.tick() }
        t.resume()
        timer = t
    }

    private func tick() {
        let step = currentStep
        let dur  = stepInterval

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.onStep?(step, dur)
            self.currentStep = (step + 1) % 64
        }
    }

    private var stepInterval: Double { 60.0 / bpm / 4.0 }
}
