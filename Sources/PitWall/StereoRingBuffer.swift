import Foundation

/// Eenvoudige thread-safe circulaire buffer met interleaved stereo Float32 frames.
/// Tap-thread schrijft, AVAudioEngine render-thread leest.
/// NB: NSLock op de audio-thread is niet ideaal maar prima voor v1.
final class StereoRingBuffer {
    private var buffer: [Float]
    private var writeIndex = 0
    private var readIndex = 0
    private var available = 0
    private let capacityFrames: Int
    private let lock = NSLock()

    init(capacityFrames: Int = 48_000) { // ~1 seconde bij 48kHz
        self.capacityFrames = capacityFrames
        self.buffer = [Float](repeating: 0, count: capacityFrames * 2)
    }

    /// Schrijf interleaved stereo frames.
    func write(_ frames: UnsafePointer<Float>, frameCount: Int) {
        lock.lock()
        defer { lock.unlock() }
        for i in 0..<frameCount {
            buffer[writeIndex * 2] = frames[i * 2]
            buffer[writeIndex * 2 + 1] = frames[i * 2 + 1]
            writeIndex = (writeIndex + 1) % capacityFrames
            if available < capacityFrames {
                available += 1
            } else {
                // overschrijf oudste data
                readIndex = (readIndex + 1) % capacityFrames
            }
        }
    }

    /// Lees deinterleaved naar twee kanaalbuffers. Vult met stilte bij underrun.
    func read(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frameCount: Int) {
        lock.lock()
        defer { lock.unlock() }
        let toRead = min(frameCount, available)
        for i in 0..<toRead {
            left[i] = buffer[readIndex * 2]
            right[i] = buffer[readIndex * 2 + 1]
            readIndex = (readIndex + 1) % capacityFrames
        }
        available -= toRead
        if toRead < frameCount {
            for i in toRead..<frameCount {
                left[i] = 0
                right[i] = 0
            }
        }
    }
}
