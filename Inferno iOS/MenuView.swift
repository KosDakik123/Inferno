import SwiftUI

struct MenuView: View {
    var onStart: () -> Void
    var onStartEndless: () -> Void = {}

    @State private var showSettings = false
    @ObservedObject private var settings = GameSettings.shared

    var body: some View {
        ZStack {
            // Inferno title as full-screen background.
            Image("menu_title")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
            // Darken slightly so text/buttons pop.
            Color.black.opacity(0.45).ignoresSafeArea()

            VStack {
                Spacer()

                // Main vertical menu panel centered on screen.
                VStack(spacing: 18) {
                    Button(action: onStart) {
                        HStack(spacing: 12) {
                            Image("menu_skull_left")
                                .resizable()
                                .interpolation(.none)
                                .frame(width: 32, height: 32)
                            Text("NEW GAME")
                                .font(.system(size: 24, weight: .bold, design: .monospaced))
                                .foregroundColor(.red)
                            Image("menu_skull_right")
                                .resizable()
                                .interpolation(.none)
                                .frame(width: 32, height: 32)
                        }
                    }

                    Button(action: onStartEndless) {
                        HStack(spacing: 12) {
                            Image("menu_skull_left")
                                .resizable()
                                .interpolation(.none)
                                .frame(width: 28, height: 28)
                            Text("ENDLESS")
                                .font(.system(size: 22, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                            Image("menu_skull_right")
                                .resizable()
                                .interpolation(.none)
                                .frame(width: 28, height: 28)
                        }
                    }

                    Button(action: { showSettings = true }) {
                        HStack(spacing: 10) {
                            Image("icon_settings")
                                .resizable()
                                .interpolation(.none)
                                .frame(width: 22, height: 22)
                            Text("SETTINGS")
                                .font(.system(size: 20, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                    }
                }
                .padding(.vertical, 24)
                .padding(.horizontal, 32)
                .frame(maxWidth: 360)
                .background(
                    Color.black.opacity(0.75)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.red.opacity(0.9), lineWidth: 2)
                        )
                )
                .cornerRadius(10)
                .padding(.bottom, 80)

                Spacer()
            }

            // Settings overlay (still simple for now).
            if showSettings {
                Color.black.opacity(0.8).ignoresSafeArea()
                VStack(spacing: 20) {
                    Text("SETTINGS")
                        .font(.system(size: 22, weight: .bold, design: .monospaced))
                        .foregroundColor(.red)

                    // Look sensitivity slider
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Image("icon_mouse")
                                .interpolation(.none)
                            Text("LOOK SENSITIVITY")
                                .font(.system(size: 14, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                        Slider(
                            value: Binding(
                                get: { Double(settings.lookSensitivity) },
                                set: { settings.lookSensitivity = Float($0) }
                            ),
                            in: 0.5...2.5
                        )
                    }

                    // Volume sliders
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Image("icon_sound")
                                .interpolation(.none)
                            Text("MUSIC VOLUME")
                                .font(.system(size: 14, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                        Slider(
                            value: Binding(
                                get: { Double(settings.musicVolume) },
                                set: {
                                    settings.musicVolume = Float($0)
                                    MusicPlayer.shared.updateVolume()
                                }
                            ),
                            in: 0.0...1.0
                        )
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("SFX VOLUME")
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                        Slider(
                            value: Binding(
                                get: { Double(settings.sfxVolume) },
                                set: { settings.sfxVolume = Float($0) }
                            ),
                            in: 0.0...1.0
                        )
                    }

                    Button(action: { showSettings = false }) {
                        Text("BACK")
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                            .foregroundColor(.red)
                            .padding(.horizontal, 32)
                            .padding(.vertical, 10)
                            .background(Color.black.opacity(0.9))
                            .cornerRadius(6)
                    }
                }
                .padding(32)
            }
        }
    }
}

