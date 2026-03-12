import SwiftUI

struct TouchControlsView: View {
    @ObservedObject var inputManager: InputManager
    @ObservedObject private var settings = GameSettings.shared

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Left: movement joystick
                VStack {
                    Spacer()
                    HStack {
                        JoystickView { dx, dy in
                            inputManager.moveForward = dy < -0.05
                            inputManager.moveBackward = dy > 0.05
                            inputManager.strafeLeft = dx < -0.05
                            inputManager.strafeRight = dx > 0.05
                        }
                        .frame(width: 150, height: 150)
                        .padding(.leading, 30)
                        .padding(.bottom, 40)
                        Spacer()
                    }
                }

                // Right: look area (drag to turn) confined to right half
                HStack(spacing: 0) {
                    Spacer()
                    Color.clear
                        .frame(width: geometry.size.width / 2)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    // Map horizontal drag within right half to turn amount
                                    let halfWidth = geometry.size.width / 2
                                    var normalized = Float(value.translation.width / halfWidth)
                                    // Apply user-configurable sensitivity and clamp a bit wider
                                    normalized *= settings.lookSensitivity
                                    if normalized > 2 { normalized = 2 }
                                    if normalized < -2 { normalized = -2 }
                                    inputManager.turnAmount = normalized
                                }
                                .onEnded { _ in
                                    inputManager.turnAmount = 0.0
                                }
                        )
                }

                // FIRE and SWITCH buttons in bottom-right
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        // WEAPON switch button (cycle available weapons)
                        Button(action: {
                            inputManager.switchWeaponRequested = true
                        }) {
                            Image("btn_switch")
                                .resizable()
                                .interpolation(.none)
                                .frame(width: 88, height: 44)
                        }
                        .padding(.trailing, 8)

                        // FIRE button (larger)
                        Button(action: {
                            inputManager.fireRequested = true
                        }) {
                            Image("btn_fire")
                                .resizable()
                                .interpolation(.none)
                                .frame(width: 96, height: 96)
                        }
                        .padding(.trailing, 30)
                        .padding(.bottom, 40)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(true)
    }
}

struct JoystickView: View {
    let onMove: (Float, Float) -> Void
    @State private var dragOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.15))
                .frame(width: 150, height: 150)

            Circle()
                .fill(Color.white.opacity(0.4))
                .frame(width: 60, height: 60)
                .offset(dragOffset)
        }
        .gesture(
            DragGesture()
                .onChanged { value in
                    let maxRadius: CGFloat = 45
                    var offset = value.translation
                    let distance = sqrt(offset.width * offset.width + offset.height * offset.height)
                    if distance > maxRadius {
                        offset.width *= maxRadius / distance
                        offset.height *= maxRadius / distance
                    }
                    dragOffset = offset
                    onMove(Float(offset.width / maxRadius), Float(offset.height / maxRadius))
                }
                .onEnded { _ in
                    dragOffset = .zero
                    onMove(0, 0)
                }
        )
    }
}

