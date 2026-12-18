//
//  NotchIslandView.swift
//  Pip
//
//  The black island that hangs over the camera notch while Pip works.
//  Measured from 2x captures of the reference app:
//    idle    185.5 x 33 pt, plain black, flat top, rounded bottom
//    active  321.5 x 33 pt, label 11 pt semibold at 23 pt from the left,
//            state indicator 14 pt from the right, a soft glow in the
//            state colour spilling in from the right end
//    listening  cyan  #5FE8F5  4 level bars (2 pt wide, 4 pt pitch)
//    thinking   magenta #EC7CD8  3 pulsing dots (3 pt, 7 pt pitch)
//    speaking   orange #FCA858  4 level bars
//  Standalone for now; M4 wires it to CompanionManager.voiceState.
//

import SwiftUI

enum NotchIslandState: Equatable {
    case idle
    case listening
    case thinking
    case speaking

    var title: String {
        switch self {
        case .idle: return ""
        case .listening: return "Listening"
        case .thinking: return "Thinking"
        case .speaking: return "Speaking"
        }
    }

    var tint: Color {
        switch self {
        case .idle: return .clear
        case .listening: return HC.Colors.islandListening
        case .thinking: return HC.Colors.islandThinking
        case .speaking: return HC.Colors.islandSpeaking
        }
    }
}

struct NotchIslandView: View {
    var state: NotchIslandState
    /// 0...1 audio level for the bars (mic level when listening, TTS level when speaking).
    var level: CGFloat = 0.5
    /// Fixed animation phase for snapshot tests; nil animates with the clock.
    var phase: Double? = nil

    static let height: CGFloat = 33
    static let idleWidth: CGFloat = 185.5
    static let activeWidth: CGFloat = 321.5
    static let bottomRadius: CGFloat = 13

    private var width: CGFloat { state == .idle ? Self.idleWidth : Self.activeWidth }

    var body: some View {
        ZStack {
            UnevenRoundedRectangle(
                bottomLeadingRadius: Self.bottomRadius,
                bottomTrailingRadius: Self.bottomRadius,
                style: .circular
            )
            .fill(Color.black)

            if state != .idle {
                // Soft light spilling in from the right end, in the state colour.
                RadialGradient(
                    colors: [state.tint.opacity(0.26), state.tint.opacity(0.07), .clear],
                    center: .trailing,
                    startRadius: 0,
                    endRadius: 72
                )
                .scaleEffect(x: 1, y: 0.7, anchor: .trailing)

                HStack(spacing: 0) {
                    Text(state.title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Color(hex: "#EBEBED"))
                        .shadow(color: state.tint.opacity(0.25), radius: 3)
                        .padding(.leading, 24.5)
                    Spacer(minLength: 0)
                    indicator
                        .frame(width: 26, height: 14)
                        .shadow(color: state.tint.opacity(0.6), radius: 3)
                        .padding(.trailing, 14)
                }
                .padding(.top, 1)
                .transition(.opacity)
            }
        }
        .frame(width: width, height: Self.height)
        .clipShape(
            UnevenRoundedRectangle(
                bottomLeadingRadius: Self.bottomRadius,
                bottomTrailingRadius: Self.bottomRadius,
                style: .circular
            )
        )
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: state)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state == .idle ? "Pip is idle" : "Pip is \(state.title.lowercased())")
    }

    @ViewBuilder private var indicator: some View {
        if let phase {
            indicatorBody(t: phase)
        } else {
            TimelineView(.animation) { context in
                indicatorBody(t: context.date.timeIntervalSinceReferenceDate)
            }
        }
    }

    @ViewBuilder private func indicatorBody(t: Double) -> some View {
        switch state {
        case .idle:
            EmptyView()
        case .thinking:
            HStack(spacing: 3.5) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(state.tint)
                        .frame(width: 2.5, height: 2.5)
                        .opacity(0.35 + 0.65 * Self.pulse(t: t, index: i))
                }
            }
        case .listening, .speaking:
            HStack(alignment: .center, spacing: 2) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule()
                        .fill(state.tint)
                        .frame(width: 2, height: Self.barHeight(t: t, index: i, level: level))
                }
            }
        }
    }

    /// 0...1 brightness of thinking dot `index`, a wave travelling left to right.
    static func pulse(t: Double, index: Int) -> Double {
        let x = sin((t * 2 * .pi / 1.2) - Double(index) * 0.9)
        return (x + 1) / 2
    }

    /// Bar height in pt: 2 pt at silence, up to 10 pt at full level.
    static func barHeight(t: Double, index: Int, level: CGFloat) -> CGFloat {
        let shape: [Double] = [0.55, 1.0, 0.75, 0.45]
        let wobble = 0.75 + 0.25 * sin(t * 9 + Double(index) * 1.7)
        let h = 2 + 8 * Double(max(0, min(1, level))) * shape[index] * wobble
        return CGFloat(h)
    }
}
