# void (fullmoon) iOS Application

## Project Overview

**void** (branded as **fullmoon**) is a cross-platform iOS application for chatting with local large language models, optimized for Apple Silicon. The app runs entirely on-device, ensuring user privacy while providing fast inference capabilities across iPhone, iPad, Mac, and Vision Pro.

## Core Architecture

### Technology Stack
- **Primary Language**: Swift 5.0+
- **UI Framework**: SwiftUI
- **Machine Learning**: MLX Swift (Apple's ML framework)
- **Data Persistence**: SwiftData
- **Cross-Platform**: iOS 17.6+, macOS 14.0+, visionOS 2.0+
- **Package Manager**: Swift Package Manager (SPM)

### Key External Dependencies

#### MLX Swift Ecosystem
- **MLX**: Core array framework for ML operations
- **MLXLLM**: Language model implementations and inference
- **MLXLMCommon**: Common utilities for language models
- **MLXNN**: Neural network building blocks
- **MLXFast**: Optimized ML operations
- **MLXLinalg**: Linear algebra operations
- **MLXOptimizers**: Optimization algorithms
- **MLXRandom**: Random number generation
- **MLXFFT**: Fast Fourier Transform operations
- **MLXEmbedders**: Text embedding utilities
- **MLXVLM**: Vision-language model support
- **MLXMNIST**: Example datasets and models
- **StableDiffusion**: Image generation capabilities

#### Supporting Libraries
- **MarkdownUI**: Rich text rendering with Markdown support
- **NetworkImage**: Asynchronous image loading and caching
- **GzipSwift**: Data compression/decompression
- **Swift-Jinja**: Template processing (version 2.1.1)
- **Swift-Transformers**: Pre-trained model utilities (Hugging Face)
- **Swift-Collections**: Enhanced data structures
- **Swift-Numerics**: Mathematical operations
- **Swift-CMark**: Markdown parsing

## Project Structure

```
void/
├── fullmoonApp.swift              # Application entry point
├── ContentView.swift             # Main app container
├── Models/                       # Data models and business logic
│   ├── Data.swift               # AppManager, user settings, data models
│   ├── Models.swift             # LLM model configurations
│   ├── SpeechModel.swift        # Speech model (Whisper) configurations
│   ├── LLMEvaluator.swift       # Core LLM inference engine
│   ├── RequestLLMIntent.swift   # Siri Shortcuts integration
│   ├── DeviceStat.swift         # System performance monitoring
│   ├── Message.swift            # Chat message data model
│   ├── Chat.swift               # Chat thread data model
│   ├── MessageRole.swift        # Message role definitions
│   ├── AIModel.swift            # AI model abstractions
│   └── ModelRepository.swift    # Model management
├── Views/                       # SwiftUI user interface
│   ├── Chat/                    # Chat-related views
│   │   ├── ChatView.swift      # Main chat interface
│   │   ├── ChatsListView.swift # Chat history sidebar
│   │   └── ConversationView.swift # Individual chat display
│   ├── Settings/               # Application settings
│   │   ├── SettingsView.swift  # Main settings hub
│   │   ├── AppearanceSettingsView.swift
│   │   ├── ChatsSettingsView.swift
│   │   ├── ModelsSettingsView.swift
│   │   └── CreditsView.swift
│   └── Onboarding/             # First-time user experience
│       ├── OnboardingView.swift
│       ├── OnboardingInstallModelView.swift
│       ├── OnboardingDownloadingModelProgressView.swift
│       ├── MoonAnimationView.swift
│       └── DeviceNotSupportedView.swift
├── Services/                   # Business logic services
│   ├── ModelManager.swift      # LLM model download/management
│   ├── ChatManager.swift       # Chat operations
│   ├── HuggingFaceService.swift # Model repository integration
│   ├── SpeechCaptureService.swift # Audio recording service
│   ├── SpeechModelManager.swift # Speech model download/management
│   ├── WhisperTranscriber.swift # MLX-based Whisper transcription
│   └── SpeechCoordinator.swift # Speech-to-text workflow orchestration
├── ViewModels/                # MVVM view models
│   ├── ChatViewModel.swift    # Chat interface state management
│   └── ModelViewModel.swift   # Model selection/management
└── Assets.xcassets/          # App icons, images, and resources
```

## Data Models

### Core Entities

#### Thread
```swift
@Model
final class Thread: Sendable {
    @Attribute(.unique) var id: UUID
    var title: String?
    var timestamp: Date
    @Relationship var messages: [Message] = []
    
    var sortedMessages: [Message] {
        return messages.sorted { $0.timestamp < $1.timestamp }
    }
}
```

#### Message
```swift
@Model
class Message {
    @Attribute(.unique) var id: UUID
    var role: Role
    var content: String
    var timestamp: Date
    var generatingTime: TimeInterval?
    
    @Relationship(inverse: \Thread.messages) var thread: Thread?
}
```

#### Role Enum
```swift
enum Role: String, Codable {
    case assistant
    case user
    case system
}
```

### User Settings (AppManager)
- **systemPrompt**: Customizable system prompt for LLM
- **appTintColor**: UI color theme selection
- **appFontDesign**: Typography preferences
- **appFontSize**: Dynamic type scaling
- **appFontWidth**: Font width adjustments
- **currentModelName**: Selected LLM model
- **currentSpeechModelName**: Selected speech model (Whisper)
- **shouldPlayHaptics**: Haptic feedback control
- **speechToTextEnabled**: Toggle for speech-to-text feature
- **installedModels**: Array of downloaded LLM model names
- **installedSpeechModels**: Array of downloaded speech model IDs
- **numberOfVisits**: App usage analytics

## LLM Model Support

### Supported Models

#### LFM2 Series
- **LFM2 1.2B (4-bit)**: 0.7GB, general purpose language model
- **LFM2 2.6B (4-bit)**: 1.5GB, enhanced performance general purpose model

#### Josiefied Qwen3 Series
- **Josiefied-Qwen3-4B-Instruct (4-bit)**: 2.3GB, reasoning model with enhanced capabilities

### Model Type Classification
```swift
public extension ModelConfiguration {
    enum ModelType {
        case regular, reasoning
    }
    
    var modelType: ModelType {
        switch self {
        case .josiefied_qwen3_4b_4bit: 
            return .reasoning
        default: 
            return .regular
        }
    }
}
```

## Core Components

### LLMEvaluator
The heart of the application, responsible for:
- **Model Loading**: Async model container initialization
- **Text Generation**: Streaming token generation with progress tracking
- **Memory Management**: GPU memory monitoring and cache limiting
- **Performance Metrics**: Token/second calculation and display

Key features:
- **Progress Tracking**: Real-time download and generation progress
- **Cancellation Support**: User can stop generation mid-process
- **Memory Optimization**: 20MB buffer cache limit
- **Display Optimization**: Updates UI every 4 tokens for performance

```swift
@Observable
@MainActor
class LLMEvaluator {
    var running = false
    var cancelled = false
    var output = ""
    var progress = 0.0
    var thinkingTime: TimeInterval?
    var isThinking: Bool = false
    
    let generateParameters = GenerateParameters(temperature: 0.5)
    let maxTokens = 4096
    let displayEveryNTokens = 4
}
```

### AppManager
Global application state management:
- **User Preferences**: Settings persistence via @AppStorage
- **Device Detection**: Platform-specific UI adaptation
- **Memory Monitoring**: Available RAM calculation
- **Moon Phase Logic**: Dynamic app icon based on lunar cycle
- **Model Installation**: Track downloaded models
- **Haptic Feedback**: Platform-appropriate haptic responses

## UI Architecture

### Cross-Platform Design

#### Layout Adaptation
```swift
var userInterfaceIdiom: LayoutType {
    #if os(visionOS)
    return .vision
    #elseif os(macOS)
    return .mac
    #elseif os(iOS)
    return UIDevice.current.userInterfaceIdiom == .pad ? .pad : .phone
    #else
    return .unknown
    #endif
}
```

#### Platform-Specific Styling
- **iOS**: Rounded corners (24pt), larger touch targets (48pt)
- **macOS**: Squared corners (16pt), compact design (32pt)
- **visionOS**: Enhanced spacing, spatial UI elements

### View Hierarchy

#### ContentView
Main application container that:
- Manages onboarding flow
- Handles platform-specific navigation patterns
- Coordinates between chat list and detail views
- Implements iPhone swipe gestures for navigation

#### Chat Management
- **ChatView**: Main conversation interface with input
- **ConversationView**: Message display with streaming updates
- **ChatsListView**: Sidebar/sheet for chat history

#### Settings Architecture
Hierarchical settings navigation:
- **SettingsView**: Main hub with navigation links
- **AppearanceSettingsView**: Theme and typography controls
- **ModelsSettingsView**: Model selection and management
- **ChatsSettingsView**: Chat history and data management

## Services Architecture

### LLM Services

#### ModelManager
Handles:
- **Model Download**: Asynchronous model fetching from Hugging Face
- **Installation Tracking**: UserDefaults-based model inventory
- **Storage Management**: Model size calculation and warnings
- **Version Management**: Model update detection

#### ChatManager
Manages:
- **Thread Operations**: Create, delete, archive chat threads
- **Message Persistence**: SwiftData integration
- **Export Functionality**: Chat history export features
- **Search**: Full-text search across chat history

#### HuggingFaceService
Provides:
- **Repository Access**: Direct integration with Hugging Face Hub
- **Metadata Retrieval**: Model information, sizes, requirements
- **Download Management**: Resumable downloads, progress tracking
- **Cache Management**: Efficient model caching strategies

### Speech-to-Text Services

#### SpeechCaptureService
Audio recording service that:
- **AVAudioSession Management**: Configure playback/record mode with measurement settings
- **Real-time Audio Capture**: Tap into mic input, write 16kHz mono PCM
- **Permission Handling**: Request and verify microphone access
- **Audio Metering**: RMS-based audio level calculation for visual feedback
- **Interruption Handling**: Gracefully handle phone calls and other interruptions
- **Error Management**: Typed errors for permission denial, format issues, session failures

Key Features:
- **State Machine**: Tracks idle, configuring, recording, finishing, and error states
- **Auto Cleanup**: Removes temporary files on completion or cancellation
- **ElapsedTime Tracking**: Real-time recording duration updates
- **Audio Level Monitoring**: Normalized 0-1 audio level for UI visualization

#### SpeechModelManager
Whisper model lifecycle management:
- **Model Download**: Async download of config.json and weights.npz from Hugging Face
- **Installation Tracking**: Persistent storage of installed speech models
- **Storage Directory**: Models stored in `Application Support/speech-models/`
- **Progress Reporting**: Download progress with state tracking (idle, downloading, completed, failed)
- **Storage Validation**: Pre-download space availability checking
- **Model Verification**: Post-download integrity validation

Supported Models:
- **Whisper Tiny**: ~300MB, fastest inference, lowest memory footprint
- **Whisper Small**: ~800MB, higher accuracy with multilingual support

#### WhisperKitTranscriber
Production-ready on-device transcription using WhisperKit:
- **Automatic Model Management**: Models auto-download on first use from Argmax/WhisperKit
- **Simple API**: Single method call for transcription with audio file path
- **Multiple Models**: Support for tiny, base, small, medium, large-v3, distil-large-v3
- **Singleton Pattern**: Shared instance for memory efficiency and pre-loading
- **Original Language Preservation**: Uses DecodingTask.transcribe to prevent translation
- **Pre-warm Configuration**: prewarm: true and load: true for instant availability
- **Zero Config**: No manual preprocessing, feature extraction, or model optimization needed
- **Language Detection**: Automatic language detection built-in
- **Performance Metrics**: Track transcription duration and model used

#### WhisperKitCoordinator
High-level orchestration using WhisperKit backend:
- **State Machine**: Coordinates between recording and transcription phases
- **Permission Flow**: Manages microphone permission requests
- **Progress Tracking**: Unified progress for both capture and transcription
- **Error Handling**: Centralizes error messages from capture and transcription
- **Model Management**: Ensures correct model is loaded before transcription
- **Pre-initialization Support**: Factory method for immediate model loading
- **Temporary File Cleanup**: Auto-cleanup of audio files after transcription
- **Result Delivery**: Provides transcribed text for UI injection

Workflow:
1. User taps mic → request permission → start recording
2. User taps again → stop recording → save audio file
3. Load speech model (if needed) → preprocess audio → transcribe
4. Clean up temp files → deliver transcript text → auto-reset state

## ViewModels

### ChatViewModel
- **State Management**: Chat interface state and user interactions
- **Input Processing**: Message validation and formatting
- **Error Handling**: Generation failure recovery
- **UI Coordination**: Progress indicators, focus management

### ModelViewModel
- **Model Selection**: Available/installed model management
- **Performance Metrics**: Inference speed monitoring
- **Memory Usage**: GPU memory tracking and optimization
- **Switching Logic**: Hot-swapping between models

## Data Persistence

### SwiftData Integration
- **Persistent Container**: Automatic SwiftData setup
- **Model Relationships**: Thread-Message relationship management
- **Query Optimization**: Efficient data fetching patterns
- **Migration Handling**: Schema evolution support

### UserDefaults Usage
Settings and preferences stored in UserDefaults:
- **AppStorage Properties**: Reactive settings binding
- **JSON Serialization**: Complex data types (installed models array)
- **Migration Support**: Default value handling

## Performance Optimizations

### Memory Management
- **GPU Cache Limiting**: 20MB buffer cache restriction
- **Model Unloading**: Automatic model cleanup when switching
- **Memory Monitoring**: Real-time GPU memory tracking

### Generation Performance
- **Streaming Updates**: Incremental token display (every 4 tokens)
- **Batch Processing**: Efficient token batching for display
- **Background Processing**: Non-blocking model operations

### UI Performance
- **Conditional Compilation**: Platform-specific optimizations
- **Efficient Updates**: Minimal view re-renders
- **Lazy Loading**: On-demand view component loading

## Error Handling

### LLMEvaluator Errors
```swift
enum LLMEvaluatorError: Error {
    case modelNotFound(String)
}
```

### Network and Download Errors
- **Retry Logic**: Automatic download retry with exponential backoff
- **Partial Downloads**: Resume capability for large models
- **Storage Warnings**: Insufficient space detection

### User-Facing Error Messages
- **Graceful Degradation**: Fallback options when features fail
- **Recovery Actions**: User guidance for error resolution
- **Logging**: Comprehensive error logging for debugging

## Security and Privacy

### Local Processing
- **No Network Calls**: All inference happens on-device
- **Data Encryption**: Chat history encryption at rest
- **Privacy Controls**: User data management options

### Sandboxing
- **App Sandbox**: macOS App Store compliance
- **File System Access**: Controlled document access
- **Network Isolation**: MLX framework network restrictions

## Internationalization

### Localization Support
- **String Resources**: Localized user-facing text
- **Dynamic Type**: Scalable typography support
- **Right-to-Left**: RTL language support ready
- **Date/Time Formatting**: Locale-appropriate formatting

## Testing Strategy

### Unit Tests
- **Model Logic**: Business rule testing
- **Data Models**: SwiftData model validation
- **Service Classes**: API and service testing

### Integration Tests
- **SwiftData Operations**: Persistence layer testing
- **UI Integration**: View-to-model communication
- **MLX Integration**: Model loading and inference testing

### UI Tests
- **User Flows**: Complete user journey testing
- **Cross-Platform**: Platform-specific UI validation
- **Accessibility**: VoiceOver and accessibility feature testing

## Build Configuration

### Project Settings
- **Bundle Identifier**: com.ag-development.void
- **Version**: 1.2 (current)
- **Build**: 3 (current)
- **Deployment Targets**: iOS 17.6+, macOS 14.0+, visionOS 2.0+
- **Supported Platforms**: iPhone, iPad, Mac, Vision Pro

### Code Signing
- **Development Team**: D35B4DUJMC
- **Automatic Signing**: Enabled
- **Hardened Runtime**: Required
- **Entitlements**: App sandbox and App Groups configuration

### Build Optimizations
- **Swift Compilation**: Whole module optimization for Release
- **Asset Optimization**: App icon and resource optimization
- **Dead Code Elimination**: Unused code removal
- **Bitcode**: Disabled for MLX compatibility

## Development Workflow

### Code Style Guidelines
- **SwiftLint**: Consistent formatting enforcement
- **Documentation**: Comprehensive header comments
- **Naming Conventions**: Descriptive, context-aware naming
- **Error Handling**: Proper try/catch and Result types

### Git Workflow
- **Feature Branches**: Feature-based development
- **Pull Requests**: Code review requirements
- **Commit Messages**: Conventional commit format
- **Tagging**: Semantic versioning for releases

### Release Process
- **TestFlight**: iOS beta distribution
- **Mac App Store**: macOS distribution
- **Version Bumping**: Automated release versioning
- **Changelog**: Automated release notes generation

## Known Limitations

### Model Constraints
- **Memory Requirements**: Large models may not fit in available RAM
- **Performance**: Inference speed varies by model size and device
- **Quantization**: Only 4-bit and 8-bit quantized models supported

### Platform Limitations
- **Apple Silicon Only**: Intel Macs not supported
- **Vision Pro**: Limited spatial UI features
- **iOS Version**: Requires iOS 17.6+ for latest features

### Feature Constraints
- **No Cloud Sync**: Chat history stays local only
- **No Model Training**: Inference-only application
- **Limited Export**: Basic chat export functionality

## Speech-to-Text Feature

### Overview
Privacy-first speech-to-text using on-device MLX-based Whisper models. No cloud services, all processing happens locally.

### Architecture
```
User Tap Mic
     ↓
WhisperKitCoordinator (State Management)
     ↓
SpeechCaptureService (Audio Recording)
     ↓ (Audio File)
WhisperKitTranscriber (WhisperKit API)
     ↓ (Transcript Text)
ChatView (UI Integration)
```

**WhisperKit handles automatically**:
- Model downloading from Argmax repository
- Audio preprocessing and resampling
- Feature extraction (log-Mel spectrograms)
- CoreML optimization for Apple Silicon
- Memory management and caching

### Model Support (via WhisperKit)
- **Tiny**: Fastest, ~39MB, real-time capable on iPhone
- **Base**: Good balance, ~74MB
- **Small**: Better accuracy, ~244MB
- **Medium**: High accuracy, ~769MB, best on iPad/Mac
- **Distil Large v3**: Optimized large model, ~800MB
- **Large v3**: Highest accuracy (also available)

All models auto-download on first use from Argmax/WhisperKit repository

### Privacy & Permissions
- **NSMicrophoneUsageDescription**: Required in Info.plist
- **On-Device Processing**: All audio stays local, never transmitted
- **Temporary Storage**: Audio files auto-deleted after transcription
- **User Control**: Toggle in settings to enable/disable feature

### Performance Characteristics
- **Capture**: 16kHz mono PCM, minimal latency
- **Transcription**: Model-dependent (Tiny ~2-3s, Small ~5-8s for 30s audio)
- **Memory**: Tiny ~74MB, Small ~244MB when loaded
- **Model Loading**: One-time cost per session, ~1-2s

## Future Enhancements

### Planned Features
- **Model Management**: Advanced model installation/removal
- **Chat Export**: Multiple format support
- **Voice Input**: ✅ Speech-to-text integration (implemented)
- **Custom Models**: User-provided model support
- **Streaming Transcription**: Real-time partial results during recording

### Performance Improvements
- **Model Optimization**: Further quantization options
- **Caching**: Enhanced model caching strategies
- **Parallel Processing**: Multi-threaded inference

### Platform Expansion
- **watchOS**: Companion app development
- **tvOS**: Apple TV interface adaptation
- **iPadOS**: Enhanced tablet features

## Key Files for AI Agents

### Critical Configuration Files
- `void.xcodeproj/project.pbxproj`: Project build configuration
- `void.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`: Dependency lock file
- `void/Info.plist`: App configuration and metadata

### Core Implementation Files
- `void/fullmoonApp.swift`: Application entry point
- `void/ContentView.swift`: Main app container
- `void/Models/LLMEvaluator.swift`: Core LLM inference engine
- `void/Models/Data.swift`: AppManager and data models
- `void/Models/Models.swift`: Model configurations

### UI Implementation
- `void/Views/Chat/ChatView.swift`: Main chat interface
- `void/Views/Settings/SettingsView.swift`: Settings hub
- `void/Views/Onboarding/OnboardingView.swift`: First-run experience

### Service Layer
- `void/Services/ChatManager.swift`: Chat operations
- `void/Services/HuggingFaceService.swift`: Repository integration
- `void/Services/SpeechCaptureService.swift`: Audio recording
- `void/Services/WhisperKitTranscriber.swift`: WhisperKit-based transcription
- `void/Services/WhisperKitCoordinator.swift`: Speech workflow orchestration

This codebase represents a sophisticated cross-platform ML application with clean architecture, comprehensive error handling, strong focus on user privacy and performance optimization, and on-device speech-to-text capabilities.