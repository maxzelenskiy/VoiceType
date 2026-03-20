# VoiceType

A lightweight macOS menu bar app that converts speech to text and pastes it wherever your cursor is. Hold a hotkey, speak, release — your words appear as text.

## Features

- **Global hotkey** — Default: Option + Space (customizable)
- **Hold-to-record** — Hold the hotkey to record, release to transcribe
- **Auto-paste** — Transcribed text is pasted at your cursor position
- **Multi-language** — Auto-detect, English, Russian
- **LLM post-processing** — Optional punctuation and formatting cleanup via GPT-4o-mini
- **Menu bar app** — Lives in the menu bar, no Dock icon
- **Recording overlay** — Visual indicator when recording or processing

## Requirements

- macOS 14.0 (Sonoma) or later
- OpenAI API key (for Whisper transcription)
- Accessibility permission (for global hotkey)
- Microphone permission

## Installation

### Download DMG

1. Go to [Releases](../../releases)
2. Download the latest `VoiceType.dmg`
3. Open the DMG and drag VoiceType to Applications
4. On first launch, grant Accessibility and Microphone permissions
5. Open Settings and enter your OpenAI API key

### Build from Source

Requires [XcodeGen](https://github.com/yonaskolb/XcodeGen) and Xcode 16+.

```bash
git clone https://github.com/maxzelenskiy/VoiceType.git
cd VoiceType
make build
```

To create a DMG:

```bash
make dmg
```

## Usage

1. Click the microphone icon in the menu bar
2. Enter your OpenAI API key in Settings
3. Place your cursor in any text field
4. Hold **Option + Space** (or your custom hotkey) and speak
5. Release — your speech is transcribed and pasted

## Cost

- Whisper transcription: ~$0.006/minute
- GPT-4o-mini post-processing (optional): ~$0.001/request

## Tech Stack

- SwiftUI + AppKit
- AVFoundation (audio capture)
- OpenAI Whisper API (transcription)
- OpenAI GPT-4o-mini (post-processing)
- No third-party dependencies

## Privacy & Security

- **API key** is stored in macOS Keychain — never saved to disk or included in the repository
- **Audio** is sent directly to OpenAI's API over HTTPS and is not stored locally after transcription
- **No telemetry** — the app makes no network requests other than to `api.openai.com`
- **No sandbox** — the app requires full Accessibility access to capture global hotkeys and paste text. This is standard for keyboard-driven utilities on macOS
- **Open source** — you can audit every line of code

## License

MIT
