// ============================================================
// WaveformBuilder.swift
// Stateless utility for downsampling a PCM buffer into a
// normalised [Float] array suitable for Canvas drawing.
// Designed to run off the main thread.
// ============================================================

import AVFoundation

enum WaveformBuilder {

    static func build(_ buf: AVAudioPCMBuffer, resolution: Int = 400) -> [Float] {
        guard let ch = buf.floatChannelData?[0] else { return [] }
        let total = Int(buf.frameLength)
        let step  = max(1, total / resolution)

        var out = [Float]()
        out.reserveCapacity(resolution)

        var i = 0
        while i < total {
            var peak: Float = 0
            let end = min(i + step, total)
            for j in i..<end { peak = max(peak, abs(ch[j])) }
            out.append(peak)
            i += step
        }

        let mx = out.max() ?? 1
        return mx > 0 ? out.map { $0 / mx } : out
    }
}
