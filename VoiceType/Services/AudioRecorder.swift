import AVFoundation
import Foundation

final class AudioRecorder {
    private var audioEngine: AVAudioEngine?
    private var audioData = Data()
    private let bufferSize: AVAudioFrameCount = 1024

    func startRecording() throws {
        audioData = Data()
        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)

        inputNode.installTap(onBus: 0, bufferSize: bufferSize, format: recordingFormat) { [weak self] buffer, _ in
            guard let self else { return }
            let pcmData = self.bufferToData(buffer: buffer)
            self.audioData.append(pcmData)
        }

        engine.prepare()
        try engine.start()
        self.audioEngine = engine
    }

    func stopRecording() -> Data? {
        guard let engine = audioEngine else { return nil }

        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        self.audioEngine = nil

        guard !audioData.isEmpty else { return nil }

        // Convert PCM data to WAV format for API
        let format = engine.inputNode.outputFormat(forBus: 0)
        return createWAV(from: audioData, sampleRate: format.sampleRate, channels: UInt16(format.channelCount))
    }

    private func bufferToData(buffer: AVAudioPCMBuffer) -> Data {
        let channelCount = Int(buffer.format.channelCount)
        let frameLength = Int(buffer.frameLength)

        if let int16Data = buffer.int16ChannelData {
            let data = Data(bytes: int16Data[0], count: frameLength * channelCount * 2)
            return data
        } else if let floatData = buffer.floatChannelData {
            // Convert float to int16
            var int16Samples = [Int16](repeating: 0, count: frameLength * channelCount)
            for i in 0..<frameLength {
                for ch in 0..<channelCount {
                    let sample = floatData[ch][i]
                    let clamped = max(-1.0, min(1.0, sample))
                    int16Samples[i * channelCount + ch] = Int16(clamped * Float(Int16.max))
                }
            }
            return Data(bytes: int16Samples, count: int16Samples.count * 2)
        }
        return Data()
    }

    private func createWAV(from pcmData: Data, sampleRate: Double, channels: UInt16) -> Data {
        var header = Data()
        let bitsPerSample: UInt16 = 16
        let byteRate = UInt32(sampleRate) * UInt32(channels) * UInt32(bitsPerSample / 8)
        let blockAlign = channels * (bitsPerSample / 8)
        let dataSize = UInt32(pcmData.count)
        let fileSize = 36 + dataSize

        // RIFF header
        header.append(contentsOf: "RIFF".utf8)
        header.append(contentsOf: withUnsafeBytes(of: fileSize.littleEndian) { Array($0) })
        header.append(contentsOf: "WAVE".utf8)

        // fmt sub-chunk
        header.append(contentsOf: "fmt ".utf8)
        header.append(contentsOf: withUnsafeBytes(of: UInt32(16).littleEndian) { Array($0) })
        header.append(contentsOf: withUnsafeBytes(of: UInt16(1).littleEndian) { Array($0) }) // PCM
        header.append(contentsOf: withUnsafeBytes(of: channels.littleEndian) { Array($0) })
        header.append(contentsOf: withUnsafeBytes(of: UInt32(sampleRate).littleEndian) { Array($0) })
        header.append(contentsOf: withUnsafeBytes(of: byteRate.littleEndian) { Array($0) })
        header.append(contentsOf: withUnsafeBytes(of: blockAlign.littleEndian) { Array($0) })
        header.append(contentsOf: withUnsafeBytes(of: bitsPerSample.littleEndian) { Array($0) })

        // data sub-chunk
        header.append(contentsOf: "data".utf8)
        header.append(contentsOf: withUnsafeBytes(of: dataSize.littleEndian) { Array($0) })
        header.append(pcmData)

        return header
    }
}
