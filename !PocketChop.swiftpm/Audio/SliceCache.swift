// ============================================================
// SliceCache.swift
// Caches a pre-baked (sliced + ADSR-enveloped) AVAudioPCMBuffer
// per pad so we never allocate on the hot trigger path.
// A cached entry is only invalidated when the chop boundaries
// or ADSR parameters actually change.
// ============================================================

import AVFoundation

final class SliceCache {

    // MARK: ── Cache entry ─────────────────────────────────

    private struct Entry {
        let buffer:    AVAudioPCMBuffer
        let startNorm: Double
        let endNorm:   Double
        let adsr:      PadADSR
    }

    private var entries: [Int: Entry] = [:]

    // MARK: ── Lookup / build ──────────────────────────────

    /// Returns a ready-to-schedule buffer for `padIndex`.
    /// Rebuilds only when chop boundaries or ADSR differ from the
    /// cached version.
    func buffer(for padIndex: Int,
                chop: Chop,
                adsr: PadADSR,
                fullBuffer: AVAudioPCMBuffer,
                sampleRate: Double) -> AVAudioPCMBuffer? {

        // Cache hit?
        if let e = entries[padIndex],
           e.startNorm == chop.startNorm,
           e.endNorm   == chop.endNorm,
           e.adsr       == adsr {
            return e.buffer
        }

        // Build fresh slice
        guard let sliced = slice(fullBuffer,
                                 startNorm: chop.startNorm,
                                 endNorm:   chop.endNorm,
                                 sampleRate: sampleRate) else { return nil }

        applyADSR(to: sliced, adsr: adsr, sampleRate: sampleRate)

        entries[padIndex] = Entry(buffer:    sliced,
                                  startNorm: chop.startNorm,
                                  endNorm:   chop.endNorm,
                                  adsr:      adsr)
        return sliced
    }

    func invalidate(pad: Int) { entries.removeValue(forKey: pad) }
    func invalidateAll()      { entries.removeAll() }

    // MARK: ── Slice helper ────────────────────────────────

    private func slice(_ src: AVAudioPCMBuffer,
                       startNorm: Double,
                       endNorm:   Double,
                       sampleRate: Double) -> AVAudioPCMBuffer? {
        let fmt    = src.format
        let bufLen = Double(src.frameLength)
        let duration = bufLen / sampleRate   // seconds

        let startSamples = startNorm * duration * sampleRate
        let endSamples   = endNorm   * duration * sampleRate
        let s = max(0.0,      min(bufLen - 1, startSamples))
        let e = max(s + 1.0,  min(bufLen,     endSamples))
        let startF = AVAudioFramePosition(s)
        let count  = AVAudioFrameCount(AVAudioFramePosition(e) - startF)
        guard count > 0 else { return nil }

        guard let dst = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: count),
              let srcData = src.floatChannelData,
              let dstData = dst.floatChannelData else { return nil }

        let numCh = Int(fmt.channelCount)
        for ch in 0..<numCh {
            memcpy(dstData[ch],
                   srcData[ch].advanced(by: Int(startF)),
                   Int(count) * MemoryLayout<Float>.size)
        }
        dst.frameLength = count
        return dst
    }

    // MARK: ── ADSR envelope ───────────────────────────────

    private func applyADSR(to buf: AVAudioPCMBuffer,
                           adsr: PadADSR,
                           sampleRate: Double) {
        guard let ch = buf.floatChannelData else { return }
        let frames   = Int(buf.frameLength)
        let numCh    = Int(buf.format.channelCount)

        let attackF  = max(1, Int(Double(adsr.attack)  * sampleRate))
        let decayF   = max(1, Int(Double(adsr.decay)   * sampleRate))
        let releaseF = max(1, Int(Double(adsr.release) * sampleRate))
        let sustLv   = Double(adsr.sustain)

        for f in 0..<frames {
            let env: Double
            if f < attackF {
                env = Double(f) / Double(attackF)
            } else if f < attackF + decayF {
                let t = Double(f - attackF) / Double(decayF)
                env = 1.0 - t * (1.0 - sustLv)
            } else if f >= frames - releaseF {
                let t = Double(f - (frames - releaseF)) / Double(releaseF)
                env = sustLv * max(0, 1.0 - t)
            } else {
                env = sustLv
            }
            let gain = Float(min(1.0, max(0.0, env)))
            for c in 0..<numCh { ch[c][f] *= gain }
        }
    }
}
