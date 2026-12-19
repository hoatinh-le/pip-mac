//
//  NotchController.swift
//  Pip
//
//  Owns the window behind Pip's notch home (M4.1, M4.3, M4.5):
//  - one borderless, non-activating panel above the menu bar, on every Space,
//    sized to everything the home can become;
//  - click-through except over the visible shape (a mouse-moved monitor
//    toggles ignoresMouseEvents);
//  - hover the island to open the Home panel, move away to close it; click
//    to open it until you click outside or press Esc;
//  - follows voice state, screen changes, full-screen apps, lock and sleep.
//

import AppKit
import Combine
import PipCore
import SwiftUI

extension Notification.Name {
    /// Closes the Home panel (posted by Settings and others).
    static let clickyDismissPanel = Notification.Name("clickyDismissPanel")
}

/// A non-activating panel that can still take keyboard focus (Esc, text).
final class NotchWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// AppKit moves windows that overlap the menu bar down below it. The
    /// home must sit over the notch, flush with the top of the screen, so
    /// keep the frame exactly as asked.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

@MainActor
final class NotchController {
    static let forcePillDefaultsKey = "pip.forcePillMode"

    /// Hover this long before the panel opens, and leave it this long before it closes.
    /// Measured live: the reference opens ~0.4 s after the cursor reaches the notch.
    static let hoverOpenDelay: TimeInterval = 0.4
    static let hoverCloseDelay: TimeInterval = 0.35

    private let companionManager: CompanionManager
    private let model: NotchViewModel
    private var window: NotchWindow?
    private var cancellables = Set<AnyCancellable>()
    private var monitors: [Any] = []
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    /// Opened by hovering (closes when the cursor leaves) or by a click (stays).
    private var openedByHover = false
    private var hoverOpenWork: DispatchWorkItem?
    private var hoverCloseWork: DispatchWorkItem?

    init(companionManager: CompanionManager) {
        self.companionManager = companionManager
        self.model = NotchViewModel(geometry: Self.currentGeometry())
        model.onTapClosed = { [weak self] in self?.open(byHover: false) }
        makeWindow()
        bindVoiceState()
        installMouseMonitors()
        installObservers()
        refreshFullScreenState()
    }

    /// DEBUG only (App/UI/DebugUIHooks.swift): shows an island state without
    /// the microphone, for live visual checks. nil follows the voice state.
    var debugIslandOverride: NotchIslandState? {
        didSet {
            model.islandState = debugIslandOverride ?? Self.islandState(for: companionManager.voiceState)
            if model.islandState == .listening { model.level = 0.7 }
        }
    }

    // MARK: - Open / close

    var isOpen: Bool { model.isOpen }

    func open(byHover: Bool = false) {
        hoverOpenWork?.cancel()
        hoverCloseWork?.cancel()
        openedByHover = byHover
        model.isPeeking = false
        model.isOpen = true
        window?.ignoresMouseEvents = false
        if !byHover {
            window?.makeKey()
        }
    }

    func close() {
        hoverOpenWork?.cancel()
        hoverCloseWork?.cancel()
        guard model.isOpen else { return }
        model.isOpen = false
        openedByHover = false
        if window?.isKeyWindow == true { window?.resignKey() }
        updateMouseState(at: NSEvent.mouseLocation)
    }

    func toggle() {
        model.isOpen ? close() : open(byHover: false)
    }

    // MARK: - Window

    private func makeWindow() {
        let panel = Self.makePanel(frame: model.geometry.windowRect)
        panel.appearance = NSAppearance(named: .darkAqua)

        let hostingView = NSHostingView(rootView: NotchShellView(model: model, companionManager: companionManager))
        hostingView.frame = NSRect(origin: .zero, size: model.geometry.windowRect.size)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = .clear
        panel.contentView = hostingView
        panel.setFrame(model.geometry.windowRect, display: true)
        panel.orderFrontRegardless()
        window = panel
    }

    /// Above the menu bar, on every Space, click-through until the cursor is
    /// over the shape. Its frame is kept exactly as asked (flush with the top).
    static let windowLevel = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)

    static func makePanel(frame: CGRect) -> NotchWindow {
        let panel = NotchWindow(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isExcludedFromWindowsMenu = true
        panel.isMovable = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        // Set last: isFloatingPanel or style changes reset the level to
        // .floating, and AppKit then pushes the window below the menu bar.
        panel.level = windowLevel
        return panel
    }

    private func relayout() {
        let geometry = Self.currentGeometry()
        guard geometry != model.geometry else { return }
        model.geometry = geometry
        window?.setFrame(geometry.windowRect, display: true)
        window?.contentView?.frame = NSRect(origin: .zero, size: geometry.windowRect.size)
        refreshFullScreenState()
    }

    /// Geometry for the screen that gets Pip's home.
    static func currentGeometry() -> NotchGeometry {
        let screens = NSScreen.screens
        let forcePill = UserDefaults.standard.bool(forKey: forcePillDefaultsKey)
        let mouse = NSEvent.mouseLocation
        let index = NotchGeometry.homeScreenIndex(
            hasNotch: screens.map { $0.safeAreaInsets.top > 0 },
            cursorScreenIndex: screens.firstIndex { $0.frame.contains(mouse) },
            forcePill: forcePill
        )
        guard let index, let screen = Optional(screens[index]) else {
            return NotchGeometry(screenFrame: CGRect(x: 0, y: 0, width: 1440, height: 900), safeAreaTop: 0,
                                 auxiliaryTopLeft: nil, auxiliaryTopRight: nil, menuBarHeight: 25)
        }
        return geometry(for: screen, forcePill: forcePill)
    }

    static func geometry(for screen: NSScreen, forcePill: Bool) -> NotchGeometry {
        NotchGeometry(
            screenFrame: screen.frame,
            safeAreaTop: screen.safeAreaInsets.top,
            auxiliaryTopLeft: screen.auxiliaryTopLeftArea,
            auxiliaryTopRight: screen.auxiliaryTopRightArea,
            menuBarHeight: screen.frame.maxY - screen.visibleFrame.maxY,
            forcePill: forcePill
        )
    }

    private var homeScreen: NSScreen? {
        NSScreen.screens.first { $0.frame == model.geometry.screenFrame }
    }

    // MARK: - Voice state

    private func bindVoiceState() {
        companionManager.$voiceState
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                guard let self else { return }
                self.model.islandState = self.debugIslandOverride ?? Self.islandState(for: state)
                if state != .idle { self.refreshFullScreenState() }
                self.updateMouseState(at: NSEvent.mouseLocation)
            }
            .store(in: &cancellables)

        companionManager.$currentAudioPowerLevel
            .combineLatest(companionManager.$voiceState)
            .receive(on: RunLoop.main)
            .sink { [weak self] level, state in
                // The mic level drives the bars while listening; speech has a steady level.
                self?.model.level = state == .listening ? min(1, max(0.08, level)) : 0.9
            }
            .store(in: &cancellables)
    }

    static func islandState(for voiceState: CompanionVoiceState) -> NotchIslandState {
        switch voiceState {
        case .idle: return .idle
        case .listening: return .listening
        case .processing: return .thinking
        case .responding: return .speaking
        }
    }

    // MARK: - Mouse: click-through, hover, click outside, Esc

    private func installMouseMonitors() {
        let moved: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: moved, handler: { [weak self] _ in
            Task { @MainActor in self?.updateMouseState(at: NSEvent.mouseLocation) }
        }) { monitors.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: moved, handler: { [weak self] event in
            self?.updateMouseState(at: NSEvent.mouseLocation)
            return event
        }) { monitors.append(local) }

        // A click outside closes the panel.
        if let outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            Task { @MainActor in self?.handleClickOutside() }
        }) { monitors.append(outside) }

        // A click inside makes a hover-opened panel stay; Esc closes it.
        if let inside = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .keyDown], handler: { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown, event.keyCode == 53, self.model.isOpen {
                self.close()
                return nil
            }
            if event.type == .leftMouseDown, event.window === self.window {
                self.openedByHover = false
                self.hoverCloseWork?.cancel()
            }
            return event
        }) { monitors.append(inside) }
    }

    /// The area that takes the mouse right now, in screen coordinates.
    private var interactiveRect: CGRect {
        let rect = model.isOpen ? model.geometry.panelRect : model.shapeRect
        return rect.insetBy(dx: -2, dy: -2)
    }

    private func updateMouseState(at point: CGPoint) {
        guard let window else { return }
        guard model.isVisible else {
            window.ignoresMouseEvents = true
            model.isPeeking = false
            return
        }
        let inside = interactiveRect.contains(point)
        window.ignoresMouseEvents = !inside

        if model.isOpen {
            if inside {
                hoverCloseWork?.cancel()
            } else if openedByHover, hoverCloseWork == nil || hoverCloseWork?.isCancelled == true {
                let work = DispatchWorkItem { [weak self] in
                    guard let self, self.openedByHover, !self.interactiveRect.contains(NSEvent.mouseLocation) else { return }
                    self.close()
                }
                hoverCloseWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.hoverCloseDelay, execute: work)
            }
            return
        }

        if inside != model.isPeeking { model.isPeeking = inside }
        if inside {
            if hoverOpenWork == nil || hoverOpenWork?.isCancelled == true {
                let work = DispatchWorkItem { [weak self] in
                    guard let self, !self.model.isOpen, self.interactiveRect.contains(NSEvent.mouseLocation) else { return }
                    self.open(byHover: true)
                }
                hoverOpenWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.hoverOpenDelay, execute: work)
            }
        } else {
            hoverOpenWork?.cancel()
            hoverOpenWork = nil
        }
    }

    private func handleClickOutside() {
        guard model.isOpen, !model.geometry.panelRect.contains(NSEvent.mouseLocation) else { return }
        // A permission dialog may have taken the click during setup: keep the panel then.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self, self.model.isOpen else { return }
            if !self.companionManager.allPermissionsGranted && !NSApp.isActive { return }
            self.close()
        }
    }

    // MARK: - Screens, Spaces, full screen, lock and sleep

    private func installObservers() {
        let center = NotificationCenter.default
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()

        func observe(_ nc: NotificationCenter, _ name: Notification.Name, _ handler: @escaping @MainActor () -> Void) {
            let token = nc.addObserver(forName: name, object: nil, queue: .main) { _ in
                Task { @MainActor in handler() }
            }
            observers.append((nc, token))
        }

        observe(center, NSApplication.didChangeScreenParametersNotification) { [weak self] in self?.relayout() }
        observe(center, UserDefaults.didChangeNotification) { [weak self] in self?.relayout() }
        observe(center, .clickyDismissPanel) { [weak self] in self?.close() }
        observe(workspace, NSWorkspace.activeSpaceDidChangeNotification) { [weak self] in
            self?.refreshFullScreenState()
            // Full-screen transitions settle a moment after the Space changes.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { self?.refreshFullScreenState() }
        }
        observe(workspace, NSWorkspace.didActivateApplicationNotification) { [weak self] in self?.refreshFullScreenState() }
        observe(workspace, NSWorkspace.screensDidSleepNotification) { [weak self] in self?.setSuspended(true) }
        observe(workspace, NSWorkspace.screensDidWakeNotification) { [weak self] in self?.setSuspended(false) }
        observe(distributed, Notification.Name("com.apple.screenIsLocked")) { [weak self] in self?.setSuspended(true) }
        observe(distributed, Notification.Name("com.apple.screenIsUnlocked")) { [weak self] in self?.setSuspended(false) }
    }

    private func setSuspended(_ suspended: Bool) {
        if suspended { close() }
        model.isSuspended = suspended
        if !suspended {
            relayout()
            window?.orderFrontRegardless()
        }
        updateMouseState(at: NSEvent.mouseLocation)
    }

    private func refreshFullScreenState() {
        guard let screen = homeScreen else { return }
        let fullScreen = Self.frontmostAppIsFullScreen(on: screen)
        if model.isFullScreenAppInFront != fullScreen {
            model.isFullScreenAppInFront = fullScreen
            updateMouseState(at: NSEvent.mouseLocation)
        }
    }

    /// True when the frontmost app has a window covering the whole screen
    /// (a full-screen app or game). Window bounds need no permission.
    static func frontmostAppIsFullScreen(on screen: NSScreen) -> Bool {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        let size = screen.frame.size
        for info in windows {
            guard (info[kCGWindowOwnerPID as String] as? pid_t) == app.processIdentifier,
                  (info[kCGWindowLayer as String] as? Int) == 0,
                  let boundsDictionary = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary)
            else { continue }
            if abs(bounds.width - size.width) < 1 && abs(bounds.height - size.height) < 1 { return true }
        }
        return false
    }
}
