//
//  WhisperKitSettingsView.swift
//  fullmoon
//
//  WhisperKit model selection and configuration
//

import SwiftUI

struct WhisperKitSettingsView: View {
    @EnvironmentObject var appManager: AppManager
    
    // FIX 2: Use the singleton for consistency and memory efficiency
    @StateObject private var transcriber = WhisperKitTranscriber.shared
    
    // Only multilingual models - NO .en variants to ensure language preservation
    var availableModels: [(name: String, display: String, description: String)] {
        [
            ("base", "Base", "Good balance of speed and accuracy. ~74MB. 99 languages."),
            ("small", "Small", "Better accuracy with reasonable speed. ~244MB. 99 languages."),
            ("distil-whisper_distil-large-v3_turbo_600MB", "Distil Large v3 Turbo", "Most optimized lightweight large model. Fastest inference while maintaining accuracy. 600MB. 99 languages.")
        ]
    }
    
    var currentModelName: String {
        appManager.currentSpeechModelName ?? "tiny"
    }
    
    var body: some View {
        Form {
            // Feature toggle
            Section {
                Toggle("Enable Speech-to-Text", isOn: $appManager.speechToTextEnabled)
                    .tint(appManager.appTintColor.getColor())
            } header: {
                Text("Feature")
            } footer: {
                Text("Enable the microphone button in chat. All processing happens on-device using WhisperKit. Transcribes in original language (Russian→Russian, French→French, etc.)")
            }
            
            // Current model status with loading indicator
            if case .initializing(let model) = transcriber.state {
                Section {
                    HStack {
                        ProgressView()
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Downloading \(transcriber.getModelDisplayName(model))...")
                                .font(.body)
                            Text("This happens once per model")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                } header: {
                    Text("Status")
                        .textCase(nil)
                }
            } else if case .ready(let model) = transcriber.state {
                Section {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text("\(transcriber.getModelDisplayName(model)) Ready")
                            .foregroundColor(.secondary)
                    }
                } header: {
                    Text("Status")
                        .textCase(nil)
                }
            }
            
            // Model selection with download status
            Section {
                ForEach(availableModels, id: \.name) { model in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(model.display)
                                    .font(.body)
                                    .fontWeight(currentModelName == model.name ? .semibold : .regular)
                                
                                // Download status indicator
                                if transcriber.isModelDownloaded(model.name) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.green)
                                        .font(.caption)
                                } else {
                                    Image(systemName: "arrow.down.circle")
                                        .foregroundColor(.secondary)
                                        .font(.caption)
                                }
                            }
                            
                            Text(model.description)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        if currentModelName == model.name {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(appManager.appTintColor.getColor())
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        handleModelTap(model: model)
                    }
                }
            } header: {
                Text("Model Selection (Manual Download)")
                    .textCase(nil)
            } footer: {
                Text("All models support 99 languages and preserve the original language. Tap to download/select. Downloaded: \(transcriber.installedSpeechModels.count) models")
            }
            
            // Recommendations
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    RecommendationRow(
                        device: "iPhone",
                        model: "Base or Small",
                        reason: "Real-time performance"
                    )
                    
                    RecommendationRow(
                        device: "iPad",
                        model: "Small or Turbo",
                        reason: "More memory available"
                    )
                    
                    RecommendationRow(
                        device: "Mac",
                        model: "Turbo",
                        reason: "Desktop performance"
                    )
                }
                .font(.caption)
            } header: {
                Text("Recommendations")
                    .textCase(nil)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Speech Models")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
    
    // MARK: - Model Selection Handler (Fix 4: Manual download only)
    private func handleModelTap(model: (name: String, display: String, description: String)) {
        let previousModel = appManager.currentSpeechModelName
        appManager.currentSpeechModelName = model.name
        appManager.playHaptic()
        
        if !transcriber.isModelDownloaded(model.name) {
            // Start download for new model (shows progress in UI above)
            Task {
                await transcriber.loadIntoMemory(model: model.name)
                // Mark as downloaded when successfully loaded
                transcriber.markModelAsDownloaded(model.name)
            }
        } else if previousModel != model.name {
            // Load already downloaded model into memory
            Task {
                await transcriber.loadIntoMemory(model: model.name)
            }
        }
    }
}

struct RecommendationRow: View {
    let device: String
    let model: String
    let reason: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: deviceIcon)
                .foregroundColor(.secondary)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(device)
                        .fontWeight(.medium)
                    Text("→")
                        .foregroundStyle(.tertiary)
                    Text(model)
                        .fontWeight(.semibold)
                }
                Text(reason)
                    .foregroundStyle(.secondary)
            }
        }
    }
    
    var deviceIcon: String {
        switch device {
        case "iPhone": return "iphone"
        case "iPad": return "ipad"
        case "Mac": return "desktopcomputer"
        default: return "questionmark.circle"
        }
    }
}

#Preview {
    NavigationStack {
        WhisperKitSettingsView()
            .environmentObject(AppManager())
    }
}