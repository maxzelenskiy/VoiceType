import SwiftUI

@Observable
final class AppState {
    var isRecording = false
    var isProcessing = false
    var lastTranscription: String?
    var lastError: String?
    var hasAccessibility = false

    let audioRecorder = AudioRecorder()
    let openAIService = OpenAIService()
    let textInserter = TextInserter()
    let hotkeyManager = HotkeyManager()
    var settings = AppSettings()

    init() {
        hotkeyManager.onKeyDown = { [weak self] in
            self?.startRecording()
        }
        hotkeyManager.onKeyUp = { [weak self] in
            self?.stopRecordingAndTranscribe()
        }
        hotkeyManager.onAccessibilityGranted = { [weak self] in
            self?.hasAccessibility = true
        }
        hasAccessibility = HotkeyManager.checkAccessibility()
        hotkeyManager.register(settings: settings)
    }

    func startRecording() {
        guard !isRecording, !isProcessing else { return }
        lastError = nil
        do {
            try audioRecorder.startRecording()
            isRecording = true
            OverlayPanel.shared.showRecording()
        } catch {
            lastError = "Failed to start recording: \(error.localizedDescription)"
        }
    }

    func stopRecordingAndTranscribe() {
        guard isRecording else { return }
        isRecording = false
        isProcessing = true
        OverlayPanel.shared.showProcessing()

        let audioData = audioRecorder.stopRecording()
        guard let audioData, !audioData.isEmpty else {
            isProcessing = false
            lastError = "No audio recorded"
            OverlayPanel.shared.dismiss()
            return
        }

        Task {
            do {
                let apiKey = KeychainHelper.getAPIKey() ?? ""
                guard !apiKey.isEmpty else {
                    await MainActor.run {
                        self.isProcessing = false
                        self.lastError = "API key not set. Open Settings to configure."
                        OverlayPanel.shared.dismiss()
                    }
                    return
                }

                var text = try await openAIService.transcribe(
                    audioData: audioData,
                    apiKey: apiKey,
                    language: settings.language
                )

                if settings.postProcessingEnabled {
                    text = try await openAIService.postProcess(
                        text: text,
                        apiKey: apiKey
                    )
                }

                await MainActor.run {
                    self.lastTranscription = text
                    self.isProcessing = false
                    OverlayPanel.shared.dismiss()
                    self.textInserter.insert(text: text)
                }
            } catch {
                await MainActor.run {
                    self.isProcessing = false
                    self.lastError = error.localizedDescription
                    OverlayPanel.shared.dismiss()
                }
            }
        }
    }
}
