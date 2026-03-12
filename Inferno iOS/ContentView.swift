import SwiftUI
import MetalKit
import AVFoundation

struct ContentView: View {
    @StateObject private var inputManager = InputManager()
    @State private var uiState: UIState = .menu
    @State private var isGameActive: Bool = false
    @State private var gameSessionID = UUID()
    @State private var currentLevel: Int = 1
    @State private var isEndlessMode: Bool = false

    var body: some View {
        ZStack {
            GameView(
                inputManager: inputManager,
                isGameActive: isGameActive,
                level: currentLevel,
                isEndless: isEndlessMode,
                onVictory: {
                    // Go to next level if there is one, otherwise show final victory.
                    if currentLevel < 4 {
                        currentLevel += 1
                        gameSessionID = UUID()
                        uiState = .loading
                    } else {
                        uiState = .victory
                    }
                },
                onDeath: {
                    // On death, always return to menu and reset back to level 1.
                    currentLevel = 1
                    uiState = .menu
                }
            )
            .id(gameSessionID)
                .ignoresSafeArea()

            TouchControlsView(inputManager: inputManager)

            overlayUI
        }
        .onAppear {
            // First launch: show menu and start intro music.
            uiState = .menu
            MusicPlayer.shared.play(trackName: "intro")
        }
        .onChange(of: uiState) { newValue in
            switch newValue {
            case .menu:
                // Main menu: game paused, play intro music (intro.m4a).
                isGameActive = false
                MusicPlayer.shared.play(trackName: "intro")
            case .loading, .victory:
                // No gameplay during loading / victory; stop music for now.
                isGameActive = false
                MusicPlayer.shared.stop()
            case .playing:
                // In-game: run logic and play per-level soundtrack.
                isGameActive = true
                let track: String
                switch currentLevel {
                case 1:
                    track = "Inferno"
                case 2:
                    track = "Mechanical"
                case 3:
                    track = "The Gate"
                default:
                    track = "Inferno"
                }
                MusicPlayer.shared.play(trackName: track)
            }
        }
    }
}

private enum UIState {
    case menu
    case loading
    case playing
    case victory
}

private extension ContentView {
    @ViewBuilder
    var overlayUI: some View {
        switch uiState {
        case .menu:
            Color.black.opacity(0.7).ignoresSafeArea()
            MenuView(
                onStart: {
                    // Start a brand new game session from level 1.
                    isEndlessMode = false
                    currentLevel = 1
                    gameSessionID = UUID()
                    uiState = .loading
                },
                onStartEndless: {
                    // For now, endless uses level 1 as its arena; we can expand later.
                    isEndlessMode = true
                    currentLevel = 1
                    gameSessionID = UUID()
                    uiState = .loading
                }
            )
            .transition(.opacity)
        case .loading:
            let (imageName, duration): (String, Double) = {
                switch currentLevel {
                case 1:
                    return ("cutscene_whistleblower", 7.0)
                case 2:
                    return ("cutscene_containment", 7.0)
                case 3:
                    return ("cutscene_mercs", 7.0)
                case 4:
                    return ("cutscene_gate", 7.0)
                default:
                    return ("cutscene_whistleblower", 7.0)
                }
            }()
            LoadingView(imageName: imageName, duration: duration) {
                uiState = .playing
            }
        case .playing:
            EmptyView()
        case .victory:
            VictoryView {
                uiState = .menu
            }
        }
    }
}

