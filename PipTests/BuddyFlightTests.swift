//
//  BuddyFlightTests.swift
//  PipTests
//
//  The buddy's flight maths (M3.3, moved out of OverlayWindow).
//

import CoreGraphics
import Testing
@testable import Pip

struct BuddyFlightTests {

    @Test func durationScalesWithDistanceWithinLimits() {
        #expect(BuddyFlight(from: .zero, to: CGPoint(x: 10, y: 0)).duration == 0.6)
        #expect(abs(BuddyFlight(from: .zero, to: CGPoint(x: 800, y: 0)).duration - 1.0) < 0.0001)
        #expect(BuddyFlight(from: .zero, to: CGPoint(x: 5000, y: 0)).duration == 1.4)
    }

    @Test func startsAndEndsOnTheTargets() {
        let flight = BuddyFlight(from: CGPoint(x: 100, y: 500), to: CGPoint(x: 900, y: 200))
        #expect(flight.frame(at: 0).position == CGPoint(x: 100, y: 500))
        #expect(flight.frame(at: 1).position == CGPoint(x: 900, y: 200))
        #expect(flight.frame(at: 0).scale == 1 && flight.frame(at: 1).scale == 1)
        #expect(abs(flight.frame(at: 0.5).scale - 1.3) < 0.0001)
    }

    @Test func arcsUpwardAndFacesTravel() {
        let flight = BuddyFlight(from: CGPoint(x: 0, y: 300), to: CGPoint(x: 600, y: 300))
        // Above the straight line at the midpoint (SwiftUI y grows downward).
        #expect(flight.frame(at: 0.5).position.y < 300)
        // Flying right: tangent points right -> 90 degrees with the tip-up convention.
        #expect(abs(flight.frame(at: 0.5).rotationDegrees - 90) < 0.5)
    }
}
