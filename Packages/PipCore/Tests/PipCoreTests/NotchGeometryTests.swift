import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import PipCore

struct NotchGeometryTests {
    /// 14" MacBook Pro at the default 1512 x 982 pt: notch 185 pt wide, 32 pt tall.
    private func mbp14(forcePill: Bool = false) -> NotchGeometry {
        NotchGeometry(
            screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            safeAreaTop: 32,
            auxiliaryTopLeft: CGRect(x: 0, y: 950, width: 663.5, height: 32),
            auxiliaryTopRight: CGRect(x: 848.5, y: 950, width: 663.5, height: 32),
            menuBarHeight: 37,
            forcePill: forcePill
        )
    }

    @Test func macBookPro14MatchesTheReferenceCaptures() {
        let g = mbp14()
        #expect(g.mode == .notch)
        #expect(g.idleRect.width == 185.5)
        #expect(g.idleRect.height == 33)
        #expect(g.idleRect.maxY == 982)
        #expect(g.idleRect.midX == 756)
        #expect(g.activeRect.width == 345.5)
        // Measured: 80 pt wings on both sides.
        #expect(g.activeRect.minX == g.idleRect.minX - 80)
        #expect(g.activeRect.maxX == g.idleRect.maxX + 80)
        #expect(g.activeRect.height == 33)
        #expect(g.panelRect.size == CGSize(width: 516, height: 403))
        #expect(g.panelRect.maxY == 982)
        #expect(g.panelRect.midX == 756)
    }

    @Test func macBookPro16() {
        let g = NotchGeometry(
            screenFrame: CGRect(x: 0, y: 0, width: 1728, height: 1117),
            safeAreaTop: 32,
            auxiliaryTopLeft: CGRect(x: 0, y: 1085, width: 771, height: 32),
            auxiliaryTopRight: CGRect(x: 957, y: 1085, width: 771, height: 32),
            menuBarHeight: 37
        )
        #expect(g.mode == .notch)
        #expect(g.idleRect.width == 186.5)
        #expect(g.idleRect.midX == 864)
        #expect(g.idleRect.maxY == 1117)
    }

    @Test func macBookAirWithAnOffsetScreen() {
        // A notch screen placed right of another display: x starts at 1920.
        let g = NotchGeometry(
            screenFrame: CGRect(x: 1920, y: 0, width: 1470, height: 956),
            safeAreaTop: 33,
            auxiliaryTopLeft: CGRect(x: 1920, y: 923, width: 642, height: 33),
            auxiliaryTopRight: CGRect(x: 2748, y: 923, width: 642, height: 33),
            menuBarHeight: 37
        )
        #expect(g.mode == .notch)
        #expect(g.idleRect.midX == 2655)
        #expect(g.idleRect.height == 34)
        #expect(g.panelRect.midX == 2655)
    }

    @Test func noNotchGivesAFloatingPillBelowTheMenuBar() {
        let g = NotchGeometry(
            screenFrame: CGRect(x: 0, y: 0, width: 1920, height: 1080),
            safeAreaTop: 0,
            auxiliaryTopLeft: nil,
            auxiliaryTopRight: nil,
            menuBarHeight: 25
        )
        #expect(g.mode == .pill)
        #expect(g.idleRect.size == CGSize(width: 200, height: 32))
        #expect(abs(g.idleRect.maxY - 1049) < 0.001)
        #expect(g.idleRect.midX == 960)
        #expect(g.activeRect.width == 360)
        #expect(g.activeRect.minX == 780)
        #expect(g.panelRect.maxY == 1080)
    }

    @Test func forcePillIgnoresTheNotch() {
        let g = mbp14(forcePill: true)
        #expect(g.mode == .pill)
        #expect(abs(g.idleRect.maxY - 939) < 0.001)
    }

    @Test func windowCoversEverythingAndLocalRectsAreTopLeft() {
        let g = mbp14()
        let window = g.windowRect
        #expect(window.contains(g.idleRect))
        #expect(window.contains(g.activeRect))
        #expect(window.contains(g.panelRect))
        #expect(window.maxY == 982)
        let local = g.localRect(g.panelRect)
        #expect(local.minY == 0)
        #expect(local.minX == 30)
        #expect(g.localRect(g.idleRect).minY == 0)
    }

    @Test func homeScreenPrefersTheNotch() {
        #expect(NotchGeometry.homeScreenIndex(hasNotch: [false, true], cursorScreenIndex: 0) == 1)
        #expect(NotchGeometry.homeScreenIndex(hasNotch: [false, false], cursorScreenIndex: 1) == 1)
        #expect(NotchGeometry.homeScreenIndex(hasNotch: [false, true], cursorScreenIndex: 0, forcePill: true) == 0)
        #expect(NotchGeometry.homeScreenIndex(hasNotch: [false], cursorScreenIndex: nil) == 0)
        #expect(NotchGeometry.homeScreenIndex(hasNotch: [], cursorScreenIndex: nil) == nil)
    }
}
