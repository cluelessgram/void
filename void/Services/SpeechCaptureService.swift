import AVFoundation
import Foundation

@MainActor
final class SpeechCaptureService: ObservableObject {

    enum CaptureError: Error, LocalizedError {
        case permissionDenied
        case audioFormatUnavailable
        case temporaryFileCreationFailed
        case sessionConfigurationFailed(Error)
        case engineStartFailed(Error)
        case audioInterrupted
        
        var errorDescription: String? {
            switch self {
            case .permissionDenied:
                return "Microphone permission denied. Please enable microphone access in Settings."
            case .audioFormatUnavailable:
                return "Unable to configure audio format for recording."
            case .temporaryFileCreationFailed:
                return "Failed to create temporary file for audio recording."
            case .sessionConfigurationFailed(let error):
                return "Audio session configuration failed: \(error.localizedDescription)"
            case .engineStartFailed(let error):
                return "Audio engine failed to start: \(error.localizedDescription)"
            case .audioInterrupted:
                return "Audio recording was interrupted."
            }
        }
    }

    enum State: Equatable {
        case idle
        case configuring
        case recording
        case finishing
        case failed(CaptureError)
        
        static func == (lhs: State, rhs: State) -> Bool {
            switch (lhs, rhs) {
            case (.idle, .idle), (.configuring, .configuring), (.recording, .recording), (.finishing, .finishing):
                return true
            case (.failed(let lhsError), .failed(let rhsError)):
                return lhsError.localizedDescription == rhsError.localizedDescription
            default:
                return false
            }
        }
    }

    struct CaptureResult {
        let fileURL: URL
        let format: AVAudioFormat
        let duration: TimeInterval
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var audioLevel: Float = 0.0 // RMS audio level (0.0 to 1.0)

    private let engine = AVAudioEngine()
    private let session = AVAudioSession.sharedInstance()

    private var audioFile: AVAudioFile?
    private var tempURL: URL?
    private var startDate: Date?
    private var meterTimer: Timer?
    private var currentAudioLevel: Float = 0.0

    private let sampleRate: Double = 16_000
    private let channelCount: AVAudioChannelCount = 1
    private let bufferSize: AVAudioFrameCount = 1_024
    
    private var interruptionObserver: NSObjectProtocol?

    deinit {
        // Clean up resources - must be done synchronously in deinit
        meterTimer?.invalidate()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        if let tempURL = tempURL {
            try? FileManager.default.removeItem(at: tempURL)
        }
        if let observer = interruptionObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    
    init() {
        setupInterruptionObserver()
    }

    func startRecording() async {
        guard state == .idle else { return }
        state = .configuring

        do {
            try await configureSession()
            try prepareEngine()
            try startEngine()

            startDate = Date()
            startMetering()
            state = .recording
        } catch let error as CaptureError {
            cancelRecording()
            state = .failed(error)
        } catch {
            cancelRecording()
            state = .failed(.sessionConfigurationFailed(error))
        }
    }

    func stopRecording() async -> CaptureResult? {
        guard case .recording = state else { return nil }
        state = .finishing

        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        stopMetering()
        cleanupSession()

        defer {
            audioFile = nil
            tempURL = nil
            startDate = nil
            state = .idle
        }

        guard
            let startDate,
            let fileURL = tempURL,
            let audioFile
        else {
            deleteTemporaryFile()
            return nil
        }

        let duration = Date().timeIntervalSince(startDate)
        return CaptureResult(fileURL: fileURL, format: audioFile.processingFormat, duration: duration)
    }

    func cancelRecording() {
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        stopMetering()
        cleanupSession()
        deleteTemporaryFile()

        audioFile = nil
        tempURL = nil
        startDate = nil
        state = .idle
    }
}

// MARK: - Helpers

private extension SpeechCaptureService {

    func configureSession() async throws {
        let granted = await withCheckedContinuation { continuation in
            session.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }

        guard granted else {
            throw CaptureError.permissionDenied
        }

        do {
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .allowBluetooth])
            try session.setPreferredSampleRate(sampleRate)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            throw CaptureError.sessionConfigurationFailed(error)
        }
    }

    func prepareEngine() throws {
        let inputNode = engine.inputNode

        guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: channelCount, interleaved: false) else {
            throw CaptureError.audioFormatUnavailable
        }

        tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).wav")
        guard let tempURL else {
            throw CaptureError.temporaryFileCreationFailed
        }

        audioFile = try AVAudioFile(forWriting: tempURL, settings: format.settings)

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: bufferSize, format: format) { [weak self] buffer, _ in
            guard
                let self,
                let audioFile = self.audioFile
            else { return }

            do {
                try audioFile.write(from: buffer)
                
                // Calculate RMS for audio level metering
                Task { @MainActor in
                    self.currentAudioLevel = self.calculateRMS(from: buffer)
                }
            } catch {
                Task { @MainActor in
                    self.cancelRecording()
                    self.state = .failed(.sessionConfigurationFailed(error))
                }
            }
        }

        engine.prepare()
    }

    func startEngine() throws {
        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                throw CaptureError.engineStartFailed(error)
            }
        }
    }
    
    func setupInterruptionObserver() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }
            
            guard let userInfo = notification.userInfo,
                  let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
                return
            }
            
            if type == .began {
                Task { @MainActor in
                    self.cancelRecording()
                    self.state = .failed(.audioInterrupted)
                }
            }
        }
    }
    
    func calculateRMS(from buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData?[0] else {
            return 0.0
        }
        
        let frameCount = Int(buffer.frameLength)
        var sum: Float = 0.0
        
        for i in 0..<frameCount {
            let sample = channelData[i]
            sum += sample * sample
        }
        
        let rms = sqrt(sum / Float(frameCount))
        // Normalize to 0-1 range (assuming max RMS of 0.5 for normal speech)
        return min(rms * 2.0, 1.0)
    }

    func cleanupSession() {
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }

    func deleteTemporaryFile() {
        guard let tempURL else { return }
        try? FileManager.default.removeItem(at: tempURL)
    }

    func startMetering() {
        stopMetering()
        meterTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self, let startDate = self.startDate, case .recording = self.state else { return }
            self.elapsed = Date().timeIntervalSince(startDate)
            self.audioLevel = self.currentAudioLevel
        }

        if let meterTimer {
            RunLoop.main.add(meterTimer, forMode: .common)
        }
    }

    func stopMetering() {
        meterTimer?.invalidate()
        meterTimer = nil
        elapsed = 0
        audioLevel = 0.0
        currentAudioLevel = 0.0
    }
}