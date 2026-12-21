import AVFoundation
import Foundation

/// The app owns microphone access. The local worker receives only a PCM stream through a pipe.
final class LocalParaformer: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate {
    static let runtime = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("local.natsume.desktoppet/Paraformer")
    static var installed: Bool {
        let fm = FileManager.default
        return fm.isExecutableFile(atPath: runtime.appendingPathComponent("bin/python").path) &&
            fm.fileExists(atPath: runtime.appendingPathComponent("model/model_quant.onnx").path)
    }

    private struct Event: Decodable {
        let ready: Bool?
        let text: String?
        let start: Double?
        let end: Double?
    }

    private let input = Pipe()
    private let audioQueue = DispatchQueue(label: "local.natsume.paraformer.audio")
    static let audioSettings: [String: Any] = [
        AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000, AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
        AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false
    ]

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let block = CMSampleBufferGetDataBuffer(sampleBuffer) else { return }
        let count = CMBlockBufferGetDataLength(block)
        guard count > 0 else { return }
        var data = Data(count: count)
        let status = data.withUnsafeMutableBytes {
            CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: count, destination: $0.baseAddress!)
        }
        if status == noErr { try? input.fileHandleForWriting.write(contentsOf: data) }
    }

    func listen(microphone: AVCaptureDevice, hints: [String], ready: @escaping @MainActor () -> Void,
                receive: @escaping @MainActor (String, Double, Double, Bool) -> Bool) async throws {
        guard let script = Bundle.main.url(forResource: "paraformer", withExtension: "py"), Self.installed else {
            throw VoiceSummon.Failure.model
        }
        let session = AVCaptureSession()
        let deviceInput = try AVCaptureDeviceInput(device: microphone)
        let output = AVCaptureAudioDataOutput()
        guard session.canAddInput(deviceInput) else { throw VoiceSummon.Failure.microphone }
        session.addInput(deviceInput)
        guard session.canAddOutput(output) else { throw VoiceSummon.Failure.microphone }
        session.addOutput(output)
        output.audioSettings = Self.audioSettings
        output.setSampleBufferDelegate(self, queue: audioQueue)

        let capture = VoiceCapture(session)
        let process = Process(), replies = Pipe()
        process.executableURL = Self.runtime.appendingPathComponent("bin/python")
        process.arguments = ["-IB", script.path, Self.runtime.appendingPathComponent("model").path]
        process.standardInput = input
        process.standardOutput = replies
        process.standardError = FileHandle.nullDevice
        // A stopped or failed worker must never signal the rest of the desktop pet.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        try Task.checkCancellation()
        try process.run()
        defer {
            if process.isRunning { process.terminate() }
            capture.stop()
            output.setSampleBufferDelegate(nil, queue: nil)
            audioQueue.sync { try? input.fileHandleForWriting.close() }
            try? replies.fileHandleForReading.close()
        }
        try await withTaskCancellationHandler {
            try Task.checkCancellation()
            var header = try JSONEncoder().encode(hints)
            header.append(10)
            try input.fileHandleForWriting.write(contentsOf: header)
            for try await line in replies.fileHandleForReading.bytes.lines {
                try Task.checkCancellation()
                let event = try JSONDecoder().decode(Event.self, from: Data(line.utf8))
                if event.ready == true {
                    try capture.start()
                    await ready()
                } else if let text = event.text, let start = event.start, let end = event.end {
                    if await receive(text, start, end, true) { return }
                }
            }
            try Task.checkCancellation()
            throw VoiceSummon.Failure.model
        } onCancel: {
            Task.detached { capture.stop() }
            if process.isRunning { process.terminate() }
        }
    }
}
