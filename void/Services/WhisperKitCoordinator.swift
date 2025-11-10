import Foundation
import SwiftUI

@MainActor
final class WhisperKitCoordinator: ObservableObject {
    
    enum CoordinatorState: Equatable {
        case idle
        case requestingPermission
        case recording(elapsed: TimeInterval, audioLevel: Float)
        case transcribing(progress: Double, model: String)
        case completed(text: String)
        case error(message: String)
        
        static func == (lhs: CoordinatorState, rhs: CoordinatorState) -> Bool {
            switch (lhs, rhs) {
            case (.idle, .idle), (.requestingPermission, .requestingPermission):
                return true
            case (.recording(let lhsElapsed, let lhsLevel), .recording(let rhsElapsed, let rhsLevel)):
                return lhsElapsed == rhsElapsed && lhsLevel == rhsLevel
            case (.transcribing(let lhsProgress, let lhsModel), .transcribing(let rhsProgress, let rhsModel)):
                return lhsProgress == rhsProgress && lhsModel == rhsModel
            case (.completed(let lhsText), .completed(let rhsText)):
                return lhsText == rhsText
            case (.error(let lhsMsg), .error(let rhsMsg)):
                return lhsMsg == rhsMsg
            default:
                return false
            }
        }
        
        var isRecording: Bool {
            if case .recording = self { return true }
            return false
        }
        
        var isTranscribing: Bool {
            if case .transcribing = self { return true }
            return false
        }
        
        var isBusy: Bool {
            switch self {
            case .idle, .completed, .error:
                return false
            default:
                return true
            }
        }
    }
    
    @Published private(set) var state: CoordinatorState = .idle
    @Published private(set) var lastTranscript: String?
    @Published private(set) var lastError: String?
    
    private let captureService: SpeechCaptureService
    let transcriber: WhisperKitTranscriber  // Public for pre-loading
    private weak var appManager: AppManager?
    
    private var stateObservationTask: Task<Void, Never>?
    private var captureResult: SpeechCaptureService.CaptureResult?
    
    // Public init for direct creation
    init(
        captureService: SpeechCaptureService,
        transcriber: WhisperKitTranscriber,
        appManager: AppManager?
    ) {
        self.captureService = captureService
        self.transcriber = transcriber
        self.appManager = appManager
    }
    
    // FIX 2: Factory method to create coordinator with pre-initialization
    static func create(captureService: SpeechCaptureService, appManager: AppManager) -> WhisperKitCoordinator {
        let coordinator = WhisperKitCoordinator(
            captureService: captureService,
            transcriber: WhisperKitTranscriber.shared,  // Use singleton
            appManager: appManager
        )
        
        // FIX 2: Pre-initialize model if speech-to-text is enabled
        Task {
            if appManager.speechToTextEnabled {
                await coordinator.transcriber.preinitialize(model: appManager.currentSpeechModelName)
            }
        }
        
        return coordinator
    }
    
    deinit {
        stateObservationTask?.cancel()
    }
    
    // MARK: - Public Interface
    
    func startRecording() async {
        // Only allow starting from idle, completed, or error states
        switch state {
        case .idle, .completed, .error:
            break // Continue with recording
        default:
            return // Already busy
        }
        
        // Check if speech-to-text is enabled
        guard let appManager = appManager, appManager.speechToTextEnabled else {
            state = .error(message: "Speech-to-text is disabled in Settings.")
            return
        }
        
        state = .requestingPermission
        
        // Start observation of capture service state
        observeCaptureState()
        
        // Start recording
        await captureService.startRecording()
        
        // Check if permission was denied
        if case .failed(let error) = captureService.state {
            state = .error(message: error.localizedDescription ?? "Recording failed")
            stateObservationTask?.cancel()
        }
    }
    
    func stopRecording() async {
        guard case .recording = state else { return }
        
        stateObservationTask?.cancel()
        
        // Stop recording and get result
        if let result = await captureService.stopRecording() {
            captureResult = result
            await transcribeAudio()
        } else {
            state = .error(message: "Failed to capture audio")
        }
    }
    
    func cancelRecording() {
        stateObservationTask?.cancel()
        captureService.cancelRecording()
        captureResult = nil
        state = .idle
        lastError = nil
    }
    
    func reset() {
        cancelRecording()
        lastTranscript = nil
        lastError = nil
        state = .idle
    }
    
    func setAppManager(_ manager: AppManager) {
        self.appManager = manager
    }
    
    // MARK: - Private Helpers
    
    private func observeCaptureState() {
        stateObservationTask?.cancel()
        
        stateObservationTask = Task {
            while !Task.isCancelled {
                switch captureService.state {
                case .recording:
                    state = .recording(
                        elapsed: captureService.elapsed,
                        audioLevel: captureService.audioLevel
                    )
                case .failed(let error):
                    state = .error(message: error.localizedDescription ?? "Recording failed")
                    return
                default:
                    break
                }
                
                try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
            }
        }
    }
    
    private func transcribeAudio() async {
        guard let result = captureResult else {
            state = .error(message: "No audio captured")
            return
        }
        
        let modelName = appManager?.currentSpeechModelName ?? "tiny"
        state = .transcribing(progress: 0.0, model: modelName)
        
        do {
            // Observe transcription progress
            let progressTask = Task {
                while !Task.isCancelled {
                    if case .transcribing(let progress) = transcriber.state {
                        state = .transcribing(progress: progress, model: modelName)
                    }
                    try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
                }
            }
            
            // Perform transcription with WhisperKit
            let transcriptionResult = try await transcriber.transcribe(
                audioURL: result.fileURL,
                model: modelName
            )
            
            progressTask.cancel()
            
            // Clean up temporary audio file
            try? FileManager.default.removeItem(at: result.fileURL)
            captureResult = nil
            
            // Update state with result
            lastTranscript = transcriptionResult.text
            state = .completed(text: transcriptionResult.text)
            
            // Auto-reset to idle after a short delay
            Task {
                try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
                if case .completed = state {
                    state = .idle
                }
            }
            
        } catch let error as WhisperKitTranscriber.TranscriptionError {
            lastError = error.localizedDescription
            state = .error(message: error.localizedDescription ?? "Transcription failed")
            
            // Clean up temporary audio file on error
            if let result = captureResult {
                try? FileManager.default.removeItem(at: result.fileURL)
            }
            captureResult = nil
            
        } catch {
            lastError = error.localizedDescription
            state = .error(message: "Transcription failed: \(error.localizedDescription)")
            
            // Clean up temporary audio file on error
            if let result = captureResult {
                try? FileManager.default.removeItem(at: result.fileURL)
            }
            captureResult = nil
        }
    }
    
    // MARK: - Utility
    
    func formattedElapsed() -> String {
        guard case .recording(let elapsed, _) = state else {
            return "0:00"
        }
        
        let minutes = Int(elapsed) / 60
        let seconds = Int(elapsed) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    func getCurrentModel() -> String {
        return transcriber.currentModel ?? appManager?.currentSpeechModelName ?? "tiny"
    }
}