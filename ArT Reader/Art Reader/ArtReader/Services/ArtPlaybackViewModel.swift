import Foundation
import Combine
import SwiftUI

class ArtPlaybackViewModel: ObservableObject {
    // High-frequency Published properties
    @Published var activeWordIndex: Int = 0
    @Published var progress: Double = 0.0

    // Dependencies
    private let audioService = AudioService.shared

    // Data Context
    private var currentChunk: AudioChunk?

    private var cancellables = Set<AnyCancellable>()

    init() {
        setupBindings()
    }

    // Update the context when the chunk changes
    func setContext(chunk: AudioChunk?) {
        self.currentChunk = chunk
        // Reset state if chunk changes
        if chunk == nil {
            activeWordIndex = 0
            progress = 0.0
        }
    }

    private func setupBindings() {
        // Bind to AudioService time updates
        audioService.$currentTime
            .sink { [weak self] time in
                guard let self = self else { return }
                self.calculateState(for: time)
            }
            .store(in: &cancellables)

        // Also observe duration to calculate progress (if AudioService doesn't provide it directly as normalized)
        // Note: AudioService has a computed `progress` property, but we might want to observe the raw values
        // to avoid tight coupling or sync issues.
    }

    private func calculateState(for time: Double) {
        // 1. Calculate Progress
        if audioService.duration > 0 {
            self.progress = time / audioService.duration
        } else {
            self.progress = 0
        }

        // 2. Calculate Active Word
        guard let chunk = currentChunk else { return }

        // Optimization: Check if time is 0 (reset)
        if time < 0.1 {
            updateActiveWordIndex(0)
            return
        }

        // Find the word
        // Optimization: In a real app, we might want to use binary search or keep track of the last index
        // to avoid iterating from 0 every frame. But for now, we stick to the original logic logic
        // but isolated in this VM.
        if let pages = chunk.pages {
            for page in pages {
                if let words = page.words {
                    for word in words {
                        if time >= word.startTime && time <= word.endTime {
                            updateActiveWordIndex(word.index)
                            return
                        }
                    }
                }
            }
        }
    }

    private func updateActiveWordIndex(_ newIndex: Int) {
        if activeWordIndex != newIndex {
            // Ensure UI updates happen on Main Thread
            if Thread.isMainThread {
                self.activeWordIndex = newIndex
            } else {
                DispatchQueue.main.async {
                    self.activeWordIndex = newIndex
                }
            }
        }
    }

    // Helper to force specific index (e.g. at end of session)
    func forceIndex(_ index: Int) {
        self.activeWordIndex = index
    }
}
