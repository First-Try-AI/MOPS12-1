import SwiftUI

struct ReaderView: View {
    @ObservedObject var sessionManager: SessionManager
    
    // Removed direct observation of AudioService to prevent excessive redraws
    // @ObservedObject private var audioService = AudioService.shared
    
    var body: some View {
        ZStack {
            // LAYER 1: Header (and Progress)
            VStack(spacing: 0) {
                
                // HEADER CONTENT WRAPPER
                VStack(spacing: 0) {
                    AppHeaderView(state: .inactive)
                    
                    if let response = sessionManager.currentResponse {
                        ProgressHeaderView(
                            playbackVM: sessionManager.playbackViewModel,
                            totalChunks: response.chunks.count,
                            currentChunkIndex: $sessionManager.currentChunkIndex,
                            // Removed isPlaying arg
                            isInPlaybackMode: sessionManager.state == .listening,
                            onHeaderTap: handleHeaderTap
                        )
                        .padding(.top, 0)
                        .padding(.bottom, 10)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    handleHeaderTap()
                }
                // 2. Visual Dimming (Scoped ONLY to this block)
                .overlay(
                    HeaderDimmingOverlay(
                        playbackVM: sessionManager.playbackViewModel,
                        sessionState: sessionManager.state
                    )
                )
                
                Spacer()
            }
            .zIndex(3)
            
            // LAYER 2: Dimming Layer (Background Context)
            if sessionManager.state == .listening {
                Color.black.opacity(0.85)
                    .ignoresSafeArea()
                    .transition(.opacity.animation(.easeInOut))
                    .zIndex(1)
            }
            
            // LAYER 3: Content (Text + Controls)
            VStack(spacing: 0) {
                Spacer()
                    .frame(height: 160) // Fixed top anchor
                
                ZStack {
                    if let chunk = currentChunk {
                        if sessionManager.state == .listening {
                            // Immersive Mode
                            PageViewMode(
                                sessionManager: sessionManager,
                                playbackVM: sessionManager.playbackViewModel,
                                chunk: chunk,
                                activeColor: currentHighlightColor
                            )
                            .transition(.opacity.animation(.easeInOut))
                            
                        } else {
                            // Reading Mode
                            FullChunkDisplayView(
                                sessionManager: sessionManager,
                                chunk: chunk
                            )
                            .transition(.opacity.animation(.easeInOut))
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .zIndex(2)
        }
        .ignoresSafeArea(edges: .top)
        .onChange(of: sessionManager.currentChunkIndex) { _ in
            if sessionManager.state == .listening {
               sessionManager.playCurrentChunk()
            }
        }
        // SWIPE NAVIGATION (Reader Mode Only)
        .gesture(
            DragGesture()
                .onEnded { value in
                    guard sessionManager.state == .reading else { return }
                    
                    let horizontalAmount = value.translation.width
                    let verticalAmount = value.translation.height
                    
                    if abs(horizontalAmount) > abs(verticalAmount) {
                        if horizontalAmount < -50 {
                            sessionManager.nextChunk()
                        } else if horizontalAmount > 50 {
                            sessionManager.previousChunk()
                        }
                    }
                }
        )
    }
    
    // MARK: - Interaction Logic
    
    private func handleHeaderTap() {
        if sessionManager.state == .listening {
            print("LOG: [Navigation] Header tapped. Returning to Reader Mode.")
            let impactMed = UIImpactFeedbackGenerator(style: .medium)
            impactMed.impactOccurred()
            
            sessionManager.state = .reading
            // Access audioService via sessionManager or directly (singleton) without observing
            sessionManager.audioService.pause()
        }
    }
    
    // MARK: - Helpers
    
    private var currentChunk: AudioChunk? {
        guard let response = sessionManager.currentResponse,
              response.chunks.indices.contains(sessionManager.currentChunkIndex) else { return nil }
        return response.chunks[sessionManager.currentChunkIndex]
    }
    
    private var currentHighlightColor: Color {
        let index = sessionManager.currentChunkIndex % 4
        switch index {
        case 0: return Theme.accent // Gold
        case 1: return Theme.highlightOrange
        case 2: return Theme.highlightBlue
        case 3: return Theme.highlightWhite
        default: return Theme.accent
        }
    }
}

// Subview to isolate high-frequency updates for opacity animation
struct HeaderDimmingOverlay: View {
    @ObservedObject var playbackVM: ArtPlaybackViewModel
    let sessionState: SessionState

    var body: some View {
        Group {
            if sessionState == .listening {
                Color.black.opacity(playbackVM.isPlaying ? 0.85 : 0.75)
                    .allowsHitTesting(false)
                    .animation(.easeInOut(duration: 0.3), value: playbackVM.isPlaying)
            }
        }
    }
}
