import Foundation
import AVFoundation
import WhisperKit

@MainActor
final class WhisperKitTranscriber: ObservableObject {
    
    enum TranscriptionError: Error, LocalizedError {
        case initializationFailed(Error)
        case transcriptionFailed(Error)
        case audioFileNotFound
        case noWhisperKitInstance
        
        var errorDescription: String? {
            switch self {
            case .initializationFailed(let error):
                return "Failed to initialize WhisperKit: \(error.localizedDescription)"
            case .transcriptionFailed(let error):
                return "Transcription failed: \(error.localizedDescription)"
            case .audioFileNotFound:
                return "Audio file not found"
            case .noWhisperKitInstance:
                return "WhisperKit not initialized"
            }
        }
    }
    
    enum State: Equatable {
        case idle
        case initializing(model: String)
        case ready(model: String)
        case transcribing(progress: Double)
        case failed(String)
        
        static func == (lhs: State, rhs: State) -> Bool {
            switch (lhs, rhs) {
            case (.idle, .idle):
                return true
            case (.initializing(let lhsModel), .initializing(let rhsModel)):
                return lhsModel == rhsModel
            case (.ready(let lhsModel), .ready(let rhsModel)):
                return lhsModel == rhsModel
            case (.transcribing(let lhsProgress), .transcribing(let rhsProgress)):
                return lhsProgress == rhsProgress
            case (.failed(let lhsError), .failed(let rhsError)):
                return lhsError == rhsError
            default:
                return false
            }
        }
    }
    
    struct TranscriptionResult {
        let text: String
        let duration: TimeInterval
        let modelUsed: String
    }
    
    @Published private(set) var state: State = .idle
    @Published private(set) var currentModel: String?
    @Published private(set) var installedSpeechModels: [String] = []
    
    private var whisperKit: WhisperKit?
    
    // FIX 2: Singleton pattern with pre-loading
    static let shared = WhisperKitTranscriber()
    
    // MARK: - Initialization
    
    func initialize(model: String? = nil) async throws {
        let modelName = model ?? "tiny"
        state = .initializing(model: modelName)
        
        do {
            // FIX 2: Use pre-warm and load parameters to eliminate startup delays
            // These parameters are critical for immediate availability
            // CONSISTENT CONFIG: Both WhisperKitConfig and DecodingOptions should prefer transcription
            // Since WhisperKitConfig has no task parameter, we ensure the most explicit transcription settings
            let config = WhisperKitConfig(
                model: modelName,
                verbose: true,  // Enable verbose for debugging
                logLevel: .debug,
                prewarm: true,  // Critical: Pre-specialize CoreML model at initialization
                load: true      // Critical: Load into memory immediately
            )
            
            whisperKit = try await WhisperKit(config)
            currentModel = modelName
            state = .ready(model: modelName)
            
        } catch {
            state = .failed(error.localizedDescription)
            throw TranscriptionError.initializationFailed(error)
        }
    }
    
    func ensureInitialized(model: String? = nil) async throws {
        let targetModel = model ?? "base"
        
        // If already initialized with the correct model, we're good
        if whisperKit != nil, currentModel == targetModel {
            return
        }
        
        // IMPORTANT: Model must be manually downloaded by user - no automatic download
        // Check if model is installed
        guard UserDefaults.standard.bool(forKey: "speechModelDownloaded_\(targetModel)") else {
            throw TranscriptionError.initializationFailed(NSError(
                domain: "WhisperKitTranscriber",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Model \(targetModel) not downloaded. Please download the model first in Settings."]
            ))
        }
        
        // Otherwise, initialize with the target model
        try await initialize(model: targetModel)
    }
    
    // MARK: - Transcription
    
    func transcribe(audioURL: URL, model: String? = nil) async throws -> TranscriptionResult {
        let startTime = Date()
        state = .transcribing(progress: 0.0)
        
        do {
            // Ensure WhisperKit is initialized with correct model
            try await ensureInitialized(model: model)
            
            guard let whisperKit = whisperKit else {
                throw TranscriptionError.noWhisperKitInstance
            }
            
            // Check file exists
            guard FileManager.default.fileExists(atPath: audioURL.path) else {
                throw TranscriptionError.audioFileNotFound
            }
            
            state = .transcribing(progress: 0.5)
            
            // Use the comprehensive DecodingOptions for language preservation
            let options = DecodingOptions(
                verbose: true,
                task: DecodingTask.transcribe,
                language: nil,                      // Auto-detect language (KEY for preservation)
                temperature: 0.0,                   // Deterministic output
                topK: 1,                            // Most likely result
                detectLanguage: true,               // Explicitly enable language detection
                skipSpecialTokens: false,           // Include all tokens
                withoutTimestamps: false,           // Keep timestamps
                wordTimestamps: false,              // No word timestamps
                clipTimestamps: [],                 // No timestamp clipping
                suppressBlank: false,               // Don't suppress blank
                compressionRatioThreshold: 2.4,     // Compression threshold
                logProbThreshold: -1.0,             // Log probability threshold
                firstTokenLogProbThreshold: -1.5,   // First token log prob
                noSpeechThreshold: 0.6              // No speech detection
            )
            
            // Call the transcribe method
            let whisperResults = try await whisperKit.transcribe(audioPath: audioURL.path, decodeOptions: options)
            let transcribedText = whisperResults.map { $0.text }.joined(separator: " ")
            
            let duration = Date().timeIntervalSince(startTime)
            let transcriptionResult = TranscriptionResult(
                text: transcribedText,
                duration: duration,
                modelUsed: currentModel ?? "unknown"
            )
            
            state = .ready(model: currentModel ?? "unknown")
            return transcriptionResult
            
        } catch let error as TranscriptionError {
            state = .failed(error.localizedDescription)
            throw error
        } catch {
            let transcriptionError = TranscriptionError.transcriptionFailed(error)
            state = .failed(transcriptionError.localizedDescription)
            throw transcriptionError
        }
    }
    
    // MARK: - Model Management
    
    func getAvailableModels() -> [String] {
        // WhisperKit supports these models (from their HuggingFace repo)
        // IMPORTANT: Use multilingual models (NOT .en variants) for language preservation
        return [
            "base",                          // Multilingual - good balance
            "small",                         // Multilingual - better accuracy
            "distil-whisper_distil-large-v3_turbo_600MB" // Most optimized lightweight version
        ]
    }
    
    func getModelDisplayName(_ model: String) -> String {
        switch model {
        case "base": return "Base (Multilingual)"
        case "small": return "Small (Multilingual)"
        case "distil-whisper_distil-large-v3_turbo_600MB": return "Distil Large v3 Turbo (600MB)"
        default: return model.capitalized
        }
    }
    
    func getModelDescription(_ model: String) -> String {
        switch model {
        case "base":
            return "Good balance of speed and accuracy. ~74MB. Supports 99 languages."
        case "small":
            return "Better accuracy with reasonable speed. ~244MB. Supports 99 languages."
        case "distil-whisper_distil-large-v3_turbo_600MB":
            return "Most optimized lightweight large model. Fastest inference while maintaining accuracy. 600MB. 99 languages."
        default:
            return "Whisper model for multilingual speech recognition"
        }
    }
    
    func unload() {
        whisperKit = nil
        currentModel = nil
        state = .idle
    }
    
    // FIX 2: Pre-initialization for app startup to eliminate loading delays
    func preinitialize(model: String? = nil) async {
        let modelName = model ?? "tiny"
        
        // Only pre-initialize if not already initialized
        if whisperKit != nil && currentModel == modelName {
            return // Already initialized with the right model
        }
        
        // Only initialize if speech-to-text is enabled (this will be checked by the app)
        state = .initializing(model: modelName)
        
        do {
            // Pre-warm and load the model immediately
            // These parameters are critical for eliminating startup delay:
            // - prewarm: true: Pre-specializes CoreML model at initialization
            // CONSISTENT CONFIG: Both WhisperKitConfig and DecodingOptions should prefer transcription
            // Since WhisperKitConfig has no task parameter, we ensure the most explicit transcription settings
            let config = WhisperKitConfig(
                model: modelName,
                verbose: true,
                logLevel: .debug,
                prewarm: true,  // Critical: Pre-specialize CoreML model
                load: true      // Critical: Load into memory immediately
            )
            
            whisperKit = try await WhisperKit(config)
            currentModel = modelName
            state = .ready(model: modelName)
            
        } catch {
            print("Warning: Failed to pre-initialize WhisperKit: \(error)")
            state = .failed(error.localizedDescription)
            // Don't throw here - just log the error and continue
        }
    }
    
    // Model download management - Fix 4 & 5
    func markModelAsDownloaded(_ model: String) {
        UserDefaults.standard.set(true, forKey: "speechModelDownloaded_\(model)")
        if !installedSpeechModels.contains(model) {
            installedSpeechModels.append(model)
        }
    }
    
    func markModelAsUndownloaded(_ model: String) {
        UserDefaults.standard.set(false, forKey: "speechModelDownloaded_\(model)")
        installedSpeechModels.removeAll { $0 == model }
        
        // If this is the current model, unload it
        if currentModel == model {
            unload()
        }
    }
    
    func isModelDownloaded(_ model: String) -> Bool {
        return UserDefaults.standard.bool(forKey: "speechModelDownloaded_\(model)")
    }
    
    func loadIntoMemory(model: String) async {
        // Check if model is downloaded
        guard isModelDownloaded(model) else {
            print("Model \(model) not downloaded")
            return
        }
        
        do {
            try await initialize(model: model)
            print("Model \(model) loaded into memory")
        } catch {
            print("Failed to load model \(model): \(error)")
        }
    }
}