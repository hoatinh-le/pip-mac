//
//  BuddyFlight.swift
//  Pip
//
//  The buddy's flight to a target (M3.3), moved out of OverlayWindow: a
//  quadratic bezier arc with smoothstep easing, 0.6-1.4 s depending on
//  distance, the triangle facing its direction of travel and growing to
//  1.3x at the apex. Pure maths, so it can be tested.
//

import CoreGraphics
import Foundation

struct BuddyFlight {
    let start: CGPoint
    let end: CGPoint
    let control: CGPoint
    let duration: TimeInterval

    init(from start: CGPoint, to end: CGPoint) {
        self.start = start
        self.end = end
        let distance = hypot(end.x - start.x, end.y - start.y)
        // Short hops are quick, long flights more dramatic.
        self.duration = min(max(distance / 800.0, 0.6), 1.4)
        // The arc bulges upward (negative y in SwiftUI).
        let midPoint = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
        self.control = CGPoint(x: midPoint.x, y: midPoint.y - min(distance * 0.2, 80))
    }

    struct Frame {
        let position: CGPoint
        /// Degrees; the triangle's tip points up at 0 degrees.
        let rotationDegrees: Double
        let scale: CGFloat
    }

    /// The buddy at linear progress 0...1.
    func frame(at linearProgress: Double) -> Frame {
        let progress = min(max(linearProgress, 0), 1)
        let t = progress * progress * (3 - 2 * progress)   // smoothstep
        let u = 1 - t
        let position = CGPoint(
            x: u * u * start.x + 2 * u * t * control.x + t * t * end.x,
            y: u * u * start.y + 2 * u * t * control.y + t * t * end.y)
        let tangentX = 2 * u * (control.x - start.x) + 2 * t * (end.x - control.x)
        let tangentY = 2 * u * (control.y - start.y) + 2 * t * (end.y - control.y)
        let rotation = atan2(tangentY, tangentX) * 180 / .pi + 90
        let scale = 1 + CGFloat(sin(progress * .pi)) * 0.3
        return Frame(position: position, rotationDegrees: rotation, scale: scale)
    }
}
