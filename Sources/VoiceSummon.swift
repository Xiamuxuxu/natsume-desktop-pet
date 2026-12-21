import AVFoundation
import Speech

protocol VoiceListening {
    func listen(hints: [String], useParaformer: Bool, ready: @escaping @MainActor () -> Void,
                receive: @escaping @MainActor (String, Double, Double, Bool) -> Bool) async throws
}

/// Serialise the session transitions. Cancellation can arrive during start,
/// or while a recognizer is blocked waiting for its next result.
final class VoiceCapture: @unchecked Sendable {
    private let session: AVCaptureSession
    private let lock = NSLock()
    private var closed = false

    init(_ session: AVCaptureSession) { self.session = session }

    func start() throws {
        try lock.withLock {
            try Task.checkCancellation()
            guard !closed else { throw CancellationError() }
            session.startRunning()
            guard session.isRunning else { throw VoiceSummon.Failure.microphone }
        }
    }

    func stop() {
        lock.withLock {
            closed = true
            if session.isRunning { session.stopRunning() }
        }
    }
}

final class VoiceSummon: VoiceListening {
    let transcriber = DictationTranscriber(locale: Locale(identifier: "zh_CN"), preset: .progressiveShortDictation)
    lazy var analyzer = SpeechAnalyzer(modules: [transcriber])

    static func isName(_ text: String) -> Bool {
        let name = text.filter { !$0.isWhitespace && !$0.isPunctuation }
        if name == "夏目" { return true }
        guard name.count == 2 else { return false }
        return name.applyingTransform(.mandarinToLatin, reverse: false) == "xià mù"
    }

    func listen(hints: [String], useParaformer: Bool = false, ready: @escaping @MainActor () -> Void,
                receive: @escaping @MainActor (String, Double, Double, Bool) -> Bool) async throws {
        guard await AVCaptureDevice.requestAccess(for: .audio) else { throw Failure.permission }
        try Task.checkCancellation()
        guard let mic = AVCaptureDevice.default(for: .audio) else { throw Failure.microphone }
        if useParaformer {
            try await LocalParaformer().listen(microphone: mic, hints: hints, ready: ready, receive: receive)
            return
        }
        guard await AssetInventory.status(forModules: [transcriber]) != .unsupported else { throw Failure.language }
        let provider = try await CaptureInputSequenceProvider.providerWithSession(from: mic, compatibleWith: [transcriber])
        let capture = VoiceCapture(provider.captureSession)
        let engine = analyzer
        try await withTaskCancellationHandler {
            defer { capture.stop() }
            try Task.checkCancellation()
            let context = AnalysisContext()
            context.contextualStrings[.general] = hints
            try await engine.setContext(context)
            try await engine.start(inputSequence: provider.analyzerInputs)
            try Task.checkCancellation()
            try capture.start()
            await ready()
            for try await result in transcriber.results {
                try Task.checkCancellation()
                if await receive(String(result.text.characters), result.range.start.seconds, result.range.end.seconds, result.isFinal) {
                    capture.stop()
                    await engine.cancelAndFinishNow()
                    return
                }
            }
            try Task.checkCancellation()
            throw Failure.interrupted
        } onCancel: {
            Task.detached { capture.stop() }
            Task { await engine.cancelAndFinishNow() }
        }
    }

    enum Failure: LocalizedError {
        case permission, microphone, language, interrupted, model
        var errorDescription: String? {
            switch self {
            case .permission: return "请在「系统设置 → 隐私与安全 → 麦克风」中允许「夏目桌宠」使用麦克风。"
            case .microphone: return "麦克风没有开始接收声音。请在「系统设置 → 声音 → 输入」检查输入设备。"
            case .language: return "请在「系统设置 → 键盘 → 听写」中添加简体中文后重试。"
            case .interrupted: return "监听已中断，可以从夏目的菜单重新开启。"
            case .model: return "Paraformer 离线模型未能运行。请检查本机模型安装，或取消勾选「使用 Paraformer 热词模型」后重新开启语音指令。"
            }
        }
    }
}
