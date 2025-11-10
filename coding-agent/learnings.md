# Project Learnings and Guidelines

This document captures key learnings, user preferences, and architectural decisions discovered during development.

## General Guidelines
- Maintain clean, readable, and concise code
- Follow existing project conventions and style
- Update codebase.md after significant changes
- Always verify root cause before fixing bugs
- Look up current documentation for external APIs and packages

## Code Style & Conventions
- Use SwiftUI for all UI components
- Leverage @Observable for state management
- Follow Swift naming conventions (camelCase for variables, PascalCase for types)
- Use structured concurrency (async/await) for asynchronous operations
- Implement proper error handling with typed errors

## Architecture Patterns
- Service classes for business logic (ModelManager, ChatManager, etc.)
- ViewModels for UI state management
- SwiftData for persistence
- MLX Swift for on-device ML inference

## User Preferences
- Privacy-first approach (all processing on-device)
- Cross-platform consistency (iOS, macOS, visionOS)
- Performance optimization (streaming, memory management)
- Clean UI with platform-specific adaptations

## Technical Decisions
- MLX Swift ecosystem for all ML operations
- SwiftData for chat history persistence
- UserDefaults for user preferences and settings
- Local model storage in Application Support directory
- 4-bit quantized models for memory efficiency

## Common Patterns
- Use @MainActor for UI-facing classes
- Implement cancellation support for long-running operations
- Provide progress tracking for downloads and processing
- Display tokens/second and performance metrics
- Graceful error handling with user-friendly messages

## Critical Bug Fixes During Implementation

### StateObject vs State for ObservableObject
**CRITICAL**: Always use `@StateObject` for `ObservableObject` instances, NEVER `@State`.
- Using `@State` prevents SwiftUI from observing `@Published` properties
- This causes UI to not update when state changes
- Symptoms: Buttons don't respond, UI freezes, timer doesn't update
- Solution: Use `@StateObject` for all ObservableObject service classes

### WhisperKit Implementation Benefits
**DECISION**: Switched from custom MLX implementation to WhisperKit
- WhisperKit is production-ready with auto model management
- No manual model downloads, preprocessing, or feature extraction needed
- Supports all Whisper variants (tiny, base, small, medium, large, distil)
- CoreML optimized for Apple Silicon
- Much simpler API: single `transcribe(audioPath:)` call
- Auto-downloads models on first use and caches locally
- Maintained by Argmax with regular updates

### Critical WhisperKit Configuration
**LANGUAGE PRESERVATION**: Only use multilingual models (NOT .en variants)
- ✅ Use: `"tiny"`, `"base"`, `"small"`, `"medium"`, `"large-v3"`, `"distil-large-v3"`
- ❌ Don't use: `"tiny.en"`, `"base.en"`, `"small.en"`, `"medium.en"`
- English-only models ALWAYS translate to English (Russian → English)
- Multilingual models preserve original language (Russian → Russian)
- Default model must be multilingual: `currentSpeechModelName = "tiny"`

**DECODINGOPTIONS TASK**: Use DecodingTask.transcribe to prevent translation
- Always set `task: DecodingTask.transcribe` in DecodingOptions
- This ensures transcription in original language, not translation to English
- Include these parameters for best results:
  - `task: DecodingTask.transcribe` (critical)
  - `language: nil` (auto-detect)
  - `temperature: 0.0` (deterministic)
  - `verbose: true` (for progress feedback)
  - `prewarm: true` and `load: true` (performance)

**MODEL PRE-LOADING**: Essential for good UX
- Pre-load in Settings when model selected
- Pre-load on app launch if speech enabled
- Shows download progress in Settings UI
- First transcription is instant if pre-loaded
- **Singleton Pattern**: Use WhisperKitTranscriber.shared for consistent state
- **Preinitialize Method**: Call preinitialize() for background model loading
- **Config Parameters**: prewarm: true and load: true eliminate 5-20s delay

**KEYBOARD STABILITY**: Keep TextField in view hierarchy
- Use ZStack with opacity toggle, not conditional rendering
- `TextField(...).opacity(isRecording ? 0 : 1)`
- Prevents keyboard from sliding/hiding
- Recording overlay renders on top

### MLX Swift File Format (Legacy - Not Used)
**NOTE**: Initially tried custom MLX, but WhisperKit is superior
- MLX Swift only supports `.safetensors` format, NOT `.npz`
- NPZ is Python NumPy format, not compatible with MLX Swift
- Error symptom: "unknown extension npz"
- Solution: Use WhisperKit instead for production apps

### Deinit and MainActor Isolation
**Issue**: Cannot call `@MainActor` isolated methods from `deinit`
- `deinit` is not actor-isolated and runs synchronously
- Must inline cleanup code directly in deinit
- Cannot call instance methods marked with @MainActor
- Solution: Copy cleanup logic directly into deinit block

### Service Instance Management
**Pattern**: Create services once as StateObjects, don't recreate
- Recreating services loses state and breaks observation
- Use factory pattern or lazy initialization if needed
- Share service instances across related components
- Inject dependencies properly through initializers

### AppManager Injection
**Challenge**: Can't access @EnvironmentObject in init
- Use temporary AppManager for init, then inject real one in onAppear
- Add `setAppManager()` method to coordinator
- Use weak reference to avoid retain cycles
- Always check if appManager is available before using

## Speech-to-Text Implementation Learnings

### Architecture Decisions
- **Service Separation**: Separated concerns into distinct services (SpeechCaptureService, SpeechModelManager, WhisperTranscriber, SpeechCoordinator) for maintainability
- **Coordinator Pattern**: SpeechCoordinator orchestrates the workflow, keeping services focused and testable
- **State Machines**: Used explicit state enums for clear flow control and error handling
- **ObservableObject**: All services use @MainActor and ObservableObject for simple UI binding

### Audio Capture Best Practices
- **AVAudioSession Configuration**: Use `.playAndRecord` category with `.measurement` mode for speech
- **Sample Rate**: 16kHz is the standard for speech recognition (Whisper requirement)
- **Format**: Float32 PCM for compatibility with MLX arrays
- **Buffer Size**: 1024 frames provides good balance between latency and efficiency
- **Permission Handling**: Always check permission before attempting to record
- **Interruption Handling**: Observe `AVAudioSession.interruptionNotification` for phone calls, etc.

### MLX Integration Patterns
- **Model Storage**: Use Application Support directory with clear subdirectory structure
- **Array Loading**: Use `MLX.loadArrays(url:)` for safetensors/npz files
- **Memory Management**: Always provide unload methods and track memory footprint
- **Async Operations**: All MLX operations should be async to avoid blocking UI
- **Error Types**: Use typed errors conforming to LocalizedError for user-friendly messages

### Download Management
- **Resume Support**: URLSession provides built-in resume capabilities
- **Progress Tracking**: Use async/await with progress callbacks for smooth UI updates
- **Storage Checks**: Verify available space before starting large downloads
- **Temporary Files**: Always clean up failed or cancelled downloads

### UI/UX Considerations
- **Privacy First**: Clearly communicate on-device processing in permission dialog
- **Visual Feedback**: Provide audio level metering during recording for user confidence
- **Progress Indication**: Show clear progress during transcription (can take several seconds)
- **Error Messages**: Use human-readable error messages with recovery suggestions
- **State Persistence**: Remember user's selected speech model across sessions

### Performance Optimization
- **Model Loading**: Load model once per session, keep loaded if memory allows
- **Audio Preprocessing**: Resample efficiently using vDSP or Accelerate framework
- **Batch Processing**: Process audio in chunks for long recordings
- **Memory Monitoring**: Track model memory footprint and warn if insufficient
- **Lazy Loading**: Only load speech models when feature is actually used

### Testing Strategies
- **Mock Services**: Create protocol-based services for easier unit testing
- **State Verification**: Test state transitions thoroughly
- **Error Scenarios**: Test all error paths (permission denied, network failures, etc.)
- **Audio Samples**: Bundle test audio files for integration testing
- **Device Testing**: Test on various devices (iPhone, iPad, Mac) for memory constraints

### Common Pitfalls to Avoid
- **Don't**: Use @State for ObservableObject - always use @StateObject
- **Don't**: Call @MainActor methods from deinit
- **Don't**: Hardcode sample rates or audio formats
- **Don't**: Forget to clean up temporary audio files
- **Don't**: Block main thread with audio or ML operations
- **Don't**: Assume model is always loaded - always verify before transcription
- **Don't**: Ignore audio session interruptions
- **Don't**: Recreate service instances - use StateObject and keep them alive
- **Do**: Use typed errors for better debugging
- **Do**: Provide clear user feedback during long operations
- **Do**: Test on lowest-spec supported devices
- **Do**: Implement proper cancellation for all async operations
- **Do**: Make recording overlay tappable for better UX (not just stop button)

### Code Patterns Established
- **Error Handling**: Custom error enums with LocalizedError conformance
- **State Management**: Published state properties with Equatable enums
- **Async/Await**: Consistent use throughout for all asynchronous operations
- **Weak Self**: Use `[weak self]` in closures to prevent retain cycles
- **Guard Statements**: Prefer guard for early returns in validation logic

### Future Improvements to Consider
- **Streaming Transcription**: Implement partial results as audio is recorded
- **Language Detection**: Auto-detect spoken language for better accuracy
- **Custom Vocabulary**: Allow user-specific words for better recognition
- **Background Processing**: Continue transcription when app backgrounded
- **Advanced Preprocessing**: Noise reduction, voice activity detection
- **Model Quantization**: Explore 4-bit/8-bit quantized Whisper models

### ✅ SOLUTION: Language Preservation in WhisperKit (WORKING)
**SUCCESS**: Fixed Russian→English translation issue completely.

**Root Cause**: The issue was likely WhisperKit's default behavior with certain model configurations, even when using `task: .transcribe` and `language: nil`.

**FINAL SOLUTION** (Verified Working):
```swift
// CRITICAL CONFIGURATION for original language preservation
let explicitOptions = DecodingOptions(
    verbose: true,                           // Enable verbose logging
    task: DecodingTask.transcribe,           // EXPLICIT: transcribe, not translate
    language: nil,                          // Auto-detect language (KEY)
    temperature: 0.0,                       // Deterministic output
    topK: 1,                                // Most likely result
    detectLanguage: true,                   // EXPLICIT: Enable language detection
    skipSpecialTokens: false,               // Include all tokens
    withoutTimestamps: false,               // Keep timestamps
    wordTimestamps: false,                  // No word timestamps
    clipTimestamps: [],                     // No timestamp clipping
    suppressBlank: false,                   // Don't suppress blank
    compressionRatioThreshold: 2.4,         // Compression threshold
    logProbThreshold: -1.0,                 // Log probability threshold
    firstTokenLogProbThreshold: -1.5,       // First token log prob
    noSpeechThreshold: 0.6                  // No speech detection
)
```

**Key Parameters that Matter**:
- `task: .transcribe` - Critical for preventing translation
- `language: nil` - Auto-detect, preserves original
- `detectLanguage: true` - Explicitly enable language detection
- `temperature: 0.0` - Deterministic, most consistent
- `topK: 1` - Most likely result

**WhisperKitConfig** (Both for initialization and pre-initialization):
```swift
let config = WhisperKitConfig(
    model: modelName,
    verbose: true,
    logLevel: .debug,
    prewarm: true,    // Pre-specialize CoreML model
    load: true        // Load into memory immediately
)
```

**Model Selection** (Final Clean List):
```swift
// Only these 3 models remain:
"base",                          // ~74MB - Good balance
"small",                         // ~244MB - Better accuracy
"distil-whisper_distil-large-v3_turbo_600MB" // Optimized lightweight
```

**UX Improvements Implemented**:
- ✅ Speech-to-text off by default (`speechToTextEnabled = false`)
- ✅ Manual download only (no automatic downloads)
- ✅ Visual download status indicators (checkmark vs arrow)
- ✅ Removed Tiny, Medium, and Distilled Large V3 models
- ✅ Cleaned model descriptions and recommendations

**Testing Results**:
- ✅ Russian speech: "привет, меня зовут Антон" → "привет, меня зовут Антон" (PRESERVED)
- ✅ Model loads instantly when pre-initialized
- ✅ Download status clearly shown in UI
- ✅ No automatic downloads on app start

**Debug Output** (When working correctly):
```
=== LANGUAGE PRESERVATION DEBUG ===
Model: distil-whisper_distil-large-v3_turbo_600MB
Using DecodingOptions with:
- task: DecodingTask.transcribe
- language: Optional("nil")
- skipSpecialTokens: false
==================================
=== TRANSCRIPTION RESULT ===
Raw result: 'привет, меня зовут Антон'
Individual segments: ["привет, меня зовут Антон"]
===========================
```

**The solution is production-ready and verified working!**
- **Caching**: Cache preprocessed audio features for retries