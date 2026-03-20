import Foundation

struct OpenAIService {
    struct TranscriptionResponse: Decodable {
        let text: String
    }

    struct ChatResponse: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable {
                let content: String?
            }
            let message: Message
        }
        let choices: [Choice]
    }

    func transcribe(audioData: Data, apiKey: String, language: AppSettings.Language) async throws -> String {
        let url = URL(string: "https://api.openai.com/v1/audio/transcriptions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let boundary = UUID().uuidString
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()

        // model field
        body.appendMultipart(name: "model", value: "whisper-1", boundary: boundary)

        // language field (if not auto)
        if language != .auto {
            body.appendMultipart(name: "language", value: language.rawValue, boundary: boundary)
        }

        // Prompt hint: helps Whisper handle mixed-language speech
        body.appendMultipart(name: "prompt", value: "This audio may contain mixed languages (Russian and English). Transcribe all languages accurately, preserving code-switching.", boundary: boundary)

        // response_format
        body.appendMultipart(name: "response_format", value: "json", boundary: boundary)

        // audio file
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"audio.wav\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: audio/wav\r\n\r\n".data(using: .utf8)!)
        body.append(audioData)
        body.append("\r\n".data(using: .utf8)!)

        // closing boundary
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        request.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            let errorText = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw VoiceTypeError.apiError("Transcription failed: \(errorText)")
        }

        let result = try JSONDecoder().decode(TranscriptionResponse.self, from: data)
        return result.text
    }

    func postProcess(text: String, apiKey: String) async throws -> String {
        let url = URL(string: "https://api.openai.com/v1/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": "gpt-4o-mini",
            "messages": [
                [
                    "role": "system",
                    "content": "You are a text post-processor for voice transcription. Fix punctuation, capitalization, and minor errors. Output ONLY the corrected text, nothing else. The text may contain mixed languages (e.g. Russian with English words/phrases) — preserve ALL languages exactly as spoken. Do not translate. Do not remove foreign-language words or phrases. Do not add or remove content."
                ],
                [
                    "role": "user",
                    "content": text
                ]
            ],
            "temperature": 0.1
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            let errorText = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw VoiceTypeError.apiError("Post-processing failed: \(errorText)")
        }

        let result = try JSONDecoder().decode(ChatResponse.self, from: data)
        return result.choices.first?.message.content ?? text
    }
}

enum VoiceTypeError: LocalizedError {
    case apiError(String)
    case noAudio

    var errorDescription: String? {
        switch self {
        case .apiError(let msg): msg
        case .noAudio: "No audio data captured"
        }
    }
}

private extension Data {
    mutating func appendMultipart(name: String, value: String, boundary: String) {
        append("--\(boundary)\r\n".data(using: .utf8)!)
        append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
        append("\(value)\r\n".data(using: .utf8)!)
    }
}
