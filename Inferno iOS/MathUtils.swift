import Foundation

enum MathUtils {
    static func deg2rad(_ degrees: Float) -> Float {
        return degrees * .pi / 180.0
    }

    static func normalizeAngle(_ angle: Float) -> Float {
        var a = angle
        let twoPi = Float.pi * 2
        while a < 0 { a += twoPi }
        while a >= twoPi { a -= twoPi }
        return a
    }
}

