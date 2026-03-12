import simd

enum DoorState {
    case closed
    case opening
    case open
    case closing
}

/// Simple sliding door occupying a single map tile.
class Door {
    let tileX: Int
    let tileY: Int

    private(set) var state: DoorState = .closed
    /// 0 = fully closed, 1 = fully open.
    private(set) var openAmount: Float = 0.0

    init(tileX: Int, tileY: Int) {
        self.tileX = tileX
        self.tileY = tileY
    }

    var isFullyOpen: Bool { openAmount >= 0.99 }
    /// Convenience flag used by collision/LOS: treat the door as open once it's mostly slid away.
    var isOpen: Bool { openAmount >= 0.9 }

    func update(deltaTime dt: Float) {
        let speed: Float = 1.5
        switch state {
        case .closed:
            openAmount = 0
        case .opening:
            openAmount += speed * dt
            if openAmount >= 1 {
                openAmount = 1
                state = .open
            }
        case .open:
            openAmount = 1
        case .closing:
            openAmount -= speed * dt
            if openAmount <= 0 {
                openAmount = 0
                state = .closed
            }
        }
    }

    func toggle() {
        switch state {
        case .closed, .closing:
            state = .opening
        case .open, .opening:
            state = .closing
        }
    }
}

