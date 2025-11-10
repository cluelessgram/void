//
//  ChatView.swift
//  fullmoon
//
//  Created by Jordan Singer on 12/3/24.
//

import MarkdownUI
import SwiftUI

struct ChatView: View {
    @EnvironmentObject var appManager: AppManager
    @Environment(\.modelContext) var modelContext
    @Binding var currentThread: Thread?
    @Environment(LLMEvaluator.self) var llm
    @Namespace var bottomID
    @State var showModelPicker = false
    @State var prompt = ""
    @FocusState.Binding var isPromptFocused: Bool
    @Binding var showChats: Bool
    @Binding var showSettings: Bool
    
    @State var thinkingTime: TimeInterval?
    
    @State private var generatingThreadID: UUID?
    
    // Speech-to-text with WhisperKit
    @StateObject private var speechCoordinator = WhisperKitCoordinatorFactory.create()
    
    @State private var showSpeechError = false
    @State private var speechErrorMessage = ""

    var isPromptEmpty: Bool {
        prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    let platformBackgroundColor: Color = {
        #if os(iOS)
        return Color(UIColor.secondarySystemBackground)
        #elseif os(visionOS)
        return Color(UIColor.separator)
        #elseif os(macOS)
        return Color(NSColor.secondarySystemFill)
        #endif
    }()

    var chatInput: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ZStack {
                // Keep TextField always in hierarchy to preserve keyboard state
                TextField("message", text: $prompt, axis: .vertical)
                    .focused($isPromptFocused)
                    .textFieldStyle(.plain)
                #if os(iOS) || os(visionOS)
                    .padding(.horizontal, 16)
                #elseif os(macOS)
                    .padding(.horizontal, 12)
                    .onSubmit {
                        handleShiftReturn()
                    }
                    .submitLabel(.send)
                #endif
                    .padding(.vertical, 8)
                #if os(iOS) || os(visionOS)
                    .frame(minHeight: 48)
                #elseif os(macOS)
                    .frame(minHeight: 32)
                #endif
                #if os(iOS)
                .onSubmit {
                    isPromptFocused = true
                    generate()
                }
                #endif
                    .opacity(speechCoordinator.state.isRecording ? 0 : 1)
                
                // Overlay recording UI when active
                if speechCoordinator.state.isRecording {
                    recordingOverlay
                }
            }

            // Right side buttons
            if llm.running {
                stopButton
            } else if speechCoordinator.state.isRecording {
                stopRecordingButton
            } else if speechCoordinator.state.isTranscribing {
                transcribingIndicator
            } else {
                // Mic button (only on iOS/visionOS)
                #if os(iOS) || os(visionOS)
                if appManager.speechToTextEnabled {
                    micButton
                }
                #endif
                
                generateButton
            }
        }
        #if os(iOS) || os(visionOS)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(platformBackgroundColor)
        )
        #elseif os(macOS)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(platformBackgroundColor)
        )
        #endif
    }
    
    var micButton: some View {
        Button {
            appManager.playHaptic()
            // Don't change focus state - keep keyboard visible if it was showing
            Task {
                await speechCoordinator.startRecording()
            }
        } label: {
            Image(systemName: "mic.circle.fill")
                .resizable()
                .aspectRatio(contentMode: .fit)
            #if os(iOS) || os(visionOS)
                .frame(width: 24, height: 24)
            #else
                .frame(width: 16, height: 16)
            #endif
        }
        #if os(iOS) || os(visionOS)
            .padding(.trailing, 8)
            .padding(.bottom, 12)
        #else
            .padding(.trailing, 4)
            .padding(.bottom, 8)
        #endif
        #if os(macOS) || os(visionOS)
        .buttonStyle(.plain)
        #endif
    }
    
    var recordingOverlay: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform")
                .foregroundColor(.red)
                .symbolEffect(.variableColor.iterative.reversing, isActive: true)
            
            if case .recording(_, let audioLevel) = speechCoordinator.state {
                Text(speechCoordinator.formattedElapsed())
                    .font(.system(.body, design: .monospaced))
                    .foregroundColor(.secondary)
                
                Spacer()
                
                // Simple audio level indicator
                HStack(spacing: 2) {
                    ForEach(0..<5) { index in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(audioLevel > Float(index) * 0.2 ? Color.red : Color.gray.opacity(0.3))
                        #if os(iOS) || os(visionOS)
                            .frame(width: 3, height: CGFloat(8 + index * 4))
                        #else
                            .frame(width: 2, height: CGFloat(6 + index * 3))
                        #endif
                    }
                }
            }
            
            Text("Tap to stop")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            appManager.playHaptic()
            Task {
                await speechCoordinator.stopRecording()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
    
    var stopRecordingButton: some View {
        Button {
            appManager.playHaptic()
            Task {
                await speechCoordinator.stopRecording()
            }
        } label: {
            Image(systemName: "stop.circle.fill")
                .resizable()
                .aspectRatio(contentMode: .fit)
            #if os(iOS) || os(visionOS)
                .frame(width: 24, height: 24)
            #else
                .frame(width: 16, height: 16)
            #endif
                .foregroundColor(.red)
        }
        #if os(iOS) || os(visionOS)
            .padding(.trailing, 12)
            .padding(.bottom, 12)
        #else
            .padding(.trailing, 8)
            .padding(.bottom, 8)
        #endif
        #if os(macOS) || os(visionOS)
        .buttonStyle(.plain)
        #endif
    }
    
    var transcribingIndicator: some View {
        HStack {
            ProgressView()
            #if os(iOS) || os(visionOS)
                .frame(width: 20, height: 20)
            #else
                .frame(width: 16, height: 16)
            #endif
            
            if case .transcribing(let progress, let model) = speechCoordinator.state {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Int(progress * 100))%")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(model)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        #if os(iOS) || os(visionOS)
            .padding(.trailing, 12)
            .padding(.bottom, 12)
        #else
            .padding(.trailing, 8)
            .padding(.bottom, 8)
        #endif
    }

    var modelPickerButton: some View {
        Button {
            appManager.playHaptic()
            showModelPicker.toggle()
        } label: {
            Group {
                Image(systemName: "chevron.up")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                #if os(iOS) || os(visionOS)
                    .frame(width: 16)
                #elseif os(macOS)
                    .frame(width: 12)
                #endif
                    .tint(.primary)
            }
            #if os(iOS) || os(visionOS)
            .frame(width: 48, height: 48)
            #elseif os(macOS)
            .frame(width: 32, height: 32)
            #endif
            .background(
                Circle()
                    .fill(platformBackgroundColor)
            )
        }
        #if os(macOS) || os(visionOS)
        .buttonStyle(.plain)
        #endif
    }

    var generateButton: some View {
        Button {
            generate()
        } label: {
            Image(systemName: "arrow.up.circle.fill")
                .resizable()
                .aspectRatio(contentMode: .fit)
            #if os(iOS) || os(visionOS)
                .frame(width: 24, height: 24)
            #else
                .frame(width: 16, height: 16)
            #endif
        }
        .disabled(isPromptEmpty)
        #if os(iOS) || os(visionOS)
            .padding(.trailing, 12)
            .padding(.bottom, 12)
        #else
            .padding(.trailing, 8)
            .padding(.bottom, 8)
        #endif
        #if os(macOS) || os(visionOS)
        .buttonStyle(.plain)
        #endif
    }

    var stopButton: some View {
        Button {
            llm.stop()
        } label: {
            Image(systemName: "stop.circle.fill")
                .resizable()
                .aspectRatio(contentMode: .fit)
            #if os(iOS) || os(visionOS)
                .frame(width: 24, height: 24)
            #else
                .frame(width: 16, height: 16)
            #endif
        }
        .disabled(llm.cancelled)
        #if os(iOS) || os(visionOS)
            .padding(.trailing, 12)
            .padding(.bottom, 12)
        #else
            .padding(.trailing, 8)
            .padding(.bottom, 8)
        #endif
        #if os(macOS) || os(visionOS)
        .buttonStyle(.plain)
        #endif
    }

    var chatTitle: String {
        if let currentThread = currentThread {
            if let firstMessage = currentThread.sortedMessages.first {
                return firstMessage.content
            }
        }

        return "chat"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let currentThread = currentThread {
                    ConversationView(thread: currentThread, generatingThreadID: generatingThreadID)
                } else {
                    Spacer()
                    Image(systemName: appManager.getMoonPhaseIcon())
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 32, height: 32)
                        .foregroundStyle(.quaternary)
                    Spacer()
                }

                HStack(alignment: .bottom) {
                    modelPickerButton
                    chatInput
                }
                .padding()
            }
            .onAppear {
                // Inject the real AppManager once view appears
                speechCoordinator.setAppManager(appManager)
                
                // FIX 2: Pre-initialize speech model on app launch for instant first use
                if appManager.speechToTextEnabled {
                    Task {
                        guard let modelName = appManager.currentSpeechModelName else { return }
                        // Use the singleton's preinitialize method for better startup performance
                        await speechCoordinator.transcriber.preinitialize(model: modelName)
                    }
                }
            }
            .onChange(of: speechCoordinator.state) { oldValue, newValue in
                handleSpeechStateChange(newValue)
            }
            .alert("Speech Error", isPresented: $showSpeechError) {
                Button("OK", role: .cancel) {
                    speechCoordinator.reset()
                }
            } message: {
                Text(speechErrorMessage)
            }
            .navigationTitle(chatTitle)
            #if os(iOS) || os(visionOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
                .sheet(isPresented: $showModelPicker) {
                    NavigationStack {
                        ModelsSettingsView()
                            .environment(llm)
                        #if os(visionOS)
                            .toolbar {
                                ToolbarItem(placement: .topBarLeading) {
                                    Button(action: { showModelPicker.toggle() }) {
                                        Image(systemName: "xmark")
                                    }
                                }
                            }
                        #endif
                    }
                    #if os(iOS)
                    .presentationDragIndicator(.visible)
                    .if(appManager.userInterfaceIdiom == .phone) { view in
                        view.presentationDetents([.fraction(0.4)])
                    }
                    #elseif os(macOS)
                    .toolbar {
                        ToolbarItem(placement: .destructiveAction) {
                            Button(action: { showModelPicker.toggle() }) {
                                Text("close")
                            }
                        }
                    }
                    #endif
                }
                .toolbar {
                    #if os(iOS) || os(visionOS)
                    if appManager.userInterfaceIdiom == .phone {
                        ToolbarItem(placement: .topBarLeading) {
                            Button(action: {
                                appManager.playHaptic()
                                showChats.toggle()
                            }) {
                                Image(systemName: "list.bullet")
                            }
                        }
                    }

                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: {
                            appManager.playHaptic()
                            showSettings.toggle()
                        }) {
                            Image(systemName: "gear")
                        }
                    }
                    #elseif os(macOS)
                    ToolbarItem(placement: .primaryAction) {
                        Button(action: {
                            appManager.playHaptic()
                            showSettings.toggle()
                        }) {
                            Label("settings", systemImage: "gear")
                        }
                    }
                    #endif
                }
        }
    }

    private func generate() {
        if !isPromptEmpty {
            if currentThread == nil {
                let newThread = Thread()
                currentThread = newThread
                modelContext.insert(newThread)
                try? modelContext.save()
            }

            if let currentThread = currentThread {
                generatingThreadID = currentThread.id
                Task {
                    let message = prompt
                    prompt = ""
                    appManager.playHaptic()
                    sendMessage(Message(role: .user, content: message, thread: currentThread))
                    isPromptFocused = true
                    if let modelName = appManager.currentModelName {
                        let output = await llm.generate(modelName: modelName, thread: currentThread, systemPrompt: appManager.systemPrompt)
                        sendMessage(Message(role: .assistant, content: output, thread: currentThread, generatingTime: llm.thinkingTime))
                        generatingThreadID = nil
                    }
                }
            }
        }
    }

    private func sendMessage(_ message: Message) {
        appManager.playHaptic()
        modelContext.insert(message)
        try? modelContext.save()
    }

    private func handleSpeechStateChange(_ state: WhisperKitCoordinator.CoordinatorState) {
        switch state {
        case .completed(let text):
            // Inject transcript into prompt
            if !text.isEmpty {
                prompt = text
                isPromptFocused = true
            }
            
        case .error(let message):
            speechErrorMessage = message
            showSpeechError = true
            
        default:
            break
        }
    }
    
    #if os(macOS)
    private func handleShiftReturn() {
        if NSApp.currentEvent?.modifierFlags.contains(.shift) == true {
            prompt.append("\n")
            isPromptFocused = true
        } else {
            generate()
        }
    }
    #endif
}

// Factory to create WhisperKitCoordinator with all dependencies
@MainActor
class WhisperKitCoordinatorFactory {
    static func create() -> WhisperKitCoordinator {
        let captureService = SpeechCaptureService()
        
        // FIX 2: Use singleton for transcriber and handle pre-initialization
        let coordinator = WhisperKitCoordinator(
            captureService: captureService,
            transcriber: WhisperKitTranscriber.shared,  // Use singleton
            appManager: nil  // Will be injected in onAppear
        )
        
        return coordinator
    }
}

#Preview {
    @FocusState var isPromptFocused: Bool
    ChatView(currentThread: .constant(nil), isPromptFocused: $isPromptFocused, showChats: .constant(false), showSettings: .constant(false))
}
