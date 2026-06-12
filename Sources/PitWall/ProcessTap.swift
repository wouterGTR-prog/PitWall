import Foundation
import CoreAudio
import AudioToolbox
import AVFoundation

/// Tapt de audio-output van één of meer processen (bijv. alle Chrome helpers samen).
/// Gebruikt CATapDescription + AudioHardwareCreateProcessTap (macOS 14.4+).
/// muteBehavior = .mutedWhenTapped zorgt dat de app niet óók nog direct
/// uit de speakers klinkt — wij worden de enige output.
final class ProcessTap {
    let processObjectIDs: [AudioObjectID]
    let ringBuffer = StereoRingBuffer()
    private(set) var sampleRate: Double = 48_000
    private(set) var sourceChannels: Int = 2

    private var tapID: AudioObjectID = .unknown
    private var aggregateID: AudioObjectID = .unknown
    private var ioProcID: AudioDeviceIOProcID?
    private let queue = DispatchQueue(label: "pitwall.tap.io")
    private var scratch: [Float] = []

    init(processObjectIDs: [AudioObjectID]) {
        self.processObjectIDs = processObjectIDs
    }

    func activate() throws {
        // 1. Tap aanmaken
        let description = CATapDescription(stereoMixdownOfProcesses: processObjectIDs)
        description.uuid = UUID()
        description.muteBehavior = .mutedWhenTapped
        description.isPrivate = true
        description.isExclusive = false

        var newTapID = AudioObjectID.unknown
        var err = AudioHardwareCreateProcessTap(description, &newTapID)
        guard err == noErr, newTapID.isValid else {
            throw PitWallError("Kon process tap niet aanmaken (OSStatus \(err)). Controleer macOS-versie (14.4+) en audio-opname permissie.")
        }
        tapID = newTapID

        // 2. Formaat van de tap uitlezen
        var asbd = AudioStreamBasicDescription()
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyFormat,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        err = AudioObjectGetPropertyData(tapID, &address, 0, nil, &size, &asbd)
        if err == noErr, asbd.mSampleRate > 0 {
            sampleRate = asbd.mSampleRate
            sourceChannels = Int(asbd.mChannelsPerFrame)
        }

        // 3. Privé aggregate device met deze tap als sub-tap
        let aggregateUID = UUID().uuidString
        let tapUID = description.uuid.uuidString
        let aggregateDescription: [String: Any] = [
            kAudioAggregateDeviceNameKey as String: "PitWall Tap",
            kAudioAggregateDeviceUIDKey as String: aggregateUID,
            kAudioAggregateDeviceIsPrivateKey as String: true,
            kAudioAggregateDeviceIsStackedKey as String: false,
            kAudioAggregateDeviceTapAutoStartKey as String: true,
            kAudioAggregateDeviceTapListKey as String: [
                [
                    kAudioSubTapUIDKey as String: tapUID,
                    kAudioSubTapDriftCompensationKey as String: true
                ]
            ]
        ]
        err = AudioHardwareCreateAggregateDevice(aggregateDescription as CFDictionary, &aggregateID)
        guard err == noErr, aggregateID.isValid else {
            invalidate()
            throw PitWallError("Kon aggregate device niet aanmaken (OSStatus \(err)).")
        }

        // 4. IOProc: ontvangt de afgetapte audio en schrijft naar de ring buffer
        err = AudioDeviceCreateIOProcIDWithBlock(&ioProcID, aggregateID, queue) {
            [weak self] _, inInputData, _, _, _ in
            self?.handleInput(inInputData)
        }
        guard err == noErr, let procID = ioProcID else {
            invalidate()
            throw PitWallError("Kon IOProc niet aanmaken (OSStatus \(err)).")
        }

        err = AudioDeviceStart(aggregateID, procID)
        guard err == noErr else {
            invalidate()
            throw PitWallError("Kon aggregate device niet starten (OSStatus \(err)).")
        }
    }

    private func handleInput(_ abl: UnsafePointer<AudioBufferList>) {
        let bufferList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: abl))
        guard bufferList.count > 0 else { return }

        if bufferList.count == 1 {
            // Interleaved (of mono)
            let buf = bufferList[0]
            guard let data = buf.mData else { return }
            let channels = Int(buf.mNumberChannels)
            let totalSamples = Int(buf.mDataByteSize) / MemoryLayout<Float>.size
            guard channels > 0 else { return }
            let frames = totalSamples / channels
            let samples = data.bindMemory(to: Float.self, capacity: totalSamples)

            if channels >= 2 {
                if channels == 2 {
                    ringBuffer.write(samples, frameCount: frames)
                } else {
                    writeScratchInterleaved(samples, frames: frames, channels: channels)
                }
            } else {
                // mono → dupliceer naar stereo
                ensureScratch(frames)
                for i in 0..<frames {
                    scratch[i * 2] = samples[i]
                    scratch[i * 2 + 1] = samples[i]
                }
                scratch.withUnsafeBufferPointer { ptr in
                    ringBuffer.write(ptr.baseAddress!, frameCount: frames)
                }
            }
        } else {
            // Non-interleaved: buffer per kanaal
            guard let leftData = bufferList[0].mData else { return }
            let frames = Int(bufferList[0].mDataByteSize) / MemoryLayout<Float>.size
            let left = leftData.bindMemory(to: Float.self, capacity: frames)
            let right: UnsafePointer<Float>
            if bufferList.count > 1, let rightData = bufferList[1].mData {
                right = UnsafePointer(rightData.bindMemory(to: Float.self, capacity: frames))
            } else {
                right = UnsafePointer(left)
            }
            ensureScratch(frames)
            for i in 0..<frames {
                scratch[i * 2] = left[i]
                scratch[i * 2 + 1] = right[i]
            }
            scratch.withUnsafeBufferPointer { ptr in
                ringBuffer.write(ptr.baseAddress!, frameCount: frames)
            }
        }
    }

    private func writeScratchInterleaved(_ samples: UnsafePointer<Float>, frames: Int, channels: Int) {
        ensureScratch(frames)
        for i in 0..<frames {
            scratch[i * 2] = samples[i * channels]
            scratch[i * 2 + 1] = samples[i * channels + 1]
        }
        scratch.withUnsafeBufferPointer { ptr in
            ringBuffer.write(ptr.baseAddress!, frameCount: frames)
        }
    }

    private func ensureScratch(_ frames: Int) {
        if scratch.count < frames * 2 {
            scratch = [Float](repeating: 0, count: frames * 2)
        }
    }

    func invalidate() {
        if let procID = ioProcID, aggregateID.isValid {
            AudioDeviceStop(aggregateID, procID)
            AudioDeviceDestroyIOProcID(aggregateID, procID)
            ioProcID = nil
        }
        if aggregateID.isValid {
            AudioHardwareDestroyAggregateDevice(aggregateID)
            aggregateID = .unknown
        }
        if tapID.isValid {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = .unknown
        }
    }

    deinit { invalidate() }
}

struct PitWallError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
