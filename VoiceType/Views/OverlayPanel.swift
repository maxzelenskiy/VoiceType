import Cocoa
import SwiftUI

final class OverlayPanel: NSPanel {
    static let shared = OverlayPanel()

    private let overlayState = OverlayState()
    private static let fixedWidth: CGFloat = 160
    private static let fixedHeight: CGFloat = 44

    private init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: Self.fixedWidth, height: Self.fixedHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        let hostingView = NSHostingView(rootView: OverlayContentView(state: overlayState))
        hostingView.frame = NSRect(x: 0, y: 0, width: Self.fixedWidth, height: Self.fixedHeight)
        // Prevent SwiftUI from resizing the window
        hostingView.autoresizingMask = []
        hostingView.translatesAutoresizingMaskIntoConstraints = true

        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        // Fix the size — prevent any auto-resizing
        minSize = NSSize(width: Self.fixedWidth, height: Self.fixedHeight)
        maxSize = NSSize(width: Self.fixedWidth, height: Self.fixedHeight)
        contentView = hostingView
    }

    func showRecording() {
        overlayState.mode = .recording
        placeBottomRight()
        orderFrontRegardless()
    }

    func showProcessing() {
        overlayState.mode = .processing
        // Re-place in case something moved
        placeBottomRight()
    }

    func dismiss() {
        overlayState.mode = .idle
        orderOut(nil)
    }

    private func placeBottomRight() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let vis = screen.visibleFrame
        let rect = NSRect(
            x: vis.maxX - Self.fixedWidth - 20,
            y: vis.minY + 20,
            width: Self.fixedWidth,
            height: Self.fixedHeight
        )
        setFrame(rect, display: true)
    }
}

// MARK: - State

@Observable
final class OverlayState {
    enum Mode: Equatable {
        case idle, recording, processing
    }
    var mode: Mode = .idle
}

// MARK: - SwiftUI

struct OverlayContentView: View {
    let state: OverlayState
    @State private var pulseScale: CGFloat = 1.0
    @State private var wavePhase: CGFloat = 0

    var body: some View {
        ZStack {
            if state.mode == .recording {
                recordingView
                    .transition(.opacity)
            } else if state.mode == .processing {
                processingView
                    .transition(.opacity)
            }
        }
        .frame(width: 160, height: 44)
        .animation(.easeInOut(duration: 0.15), value: state.mode)
    }

    private var recordingView: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(.red)
                .frame(width: 12, height: 12)
                .scaleEffect(pulseScale)
                .onAppear {
                    pulseScale = 1.0
                    withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
                        pulseScale = 1.4
                    }
                }
                .onDisappear { pulseScale = 1.0 }

            HStack(spacing: 3) {
                ForEach(0..<5, id: \.self) { i in
                    SoundBar(index: i, phase: wavePhase)
                }
            }
            .onAppear {
                wavePhase = 0
                withAnimation(.linear(duration: 0.8).repeatForever(autoreverses: false)) {
                    wavePhase = 1.0
                }
            }
            .onDisappear { wavePhase = 0 }

            Text("REC")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(.red)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(width: 160, height: 44)
        .background {
            RoundedRectangle(cornerRadius: 10)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(.red.opacity(0.4), lineWidth: 1)
                }
        }
    }

    private var processingView: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
            Text("Transcribing...")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(width: 160, height: 44)
        .background {
            RoundedRectangle(cornerRadius: 10)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(.blue.opacity(0.3), lineWidth: 1)
                }
        }
    }
}

struct SoundBar: View {
    let index: Int
    let phase: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: 1.5)
            .fill(.red.opacity(0.8))
            .frame(width: 3, height: barHeight)
    }

    private var barHeight: CGFloat {
        let offset = CGFloat(index) * 0.2
        let wave = sin((phase + offset) * .pi * 2)
        return 6 + wave * 8
    }
}
