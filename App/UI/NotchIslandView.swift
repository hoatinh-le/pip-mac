//
//  NotchIslandView.swift
//  Pip
//
//  The black island that hangs over the camera notch while Pip works.
//  Measured from 2x captures of the reference app:
//    idle    185.5 x 33 pt, plain black, flat top, rounded bottom
//    active  345.5 x 33 pt (80 pt wings on both sides), label 11 pt
//            semibold at 23 pt from the left, indicator 22 pt from the
//            right, a glow in the state colour across the last ~44 pt
//    listening  cyan  #5FE8F5  4 level bars (2 pt wide, 4 pt pitch)
//    thinking   magenta #EC7CD8  3 pulsing dots (3 pt, 7 pt pitch)
//    speaking   orange #FCA858  4 level bars
//  App/UI/Notch/NotchShellView.swift drives it from CompanionManager.voiceState.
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

    /// The glow at the right end. Thinking's glow is a deeper violet than
    /// its dots (pixel-sampled).
    var glow: Color {
        switch self {
        case .thinking: return Color(hex: "#8C2AA8")
        default: return tint
        }
    }
}

/// The island's black shape: flat top (square on a notch, rounded on the
/// floating pill), rounded bottom. Corner radii animate.
struct NotchIslandShape: Shape {
    var topRadius: CGFloat = 0
    var bottomRadius: CGFloat = NotchIslandView.bottomRadius
    /// Concave flares at the top corners, so the shape melts into the top
    /// edge of the screen like the hardware notch. Measured: 5 pt on the
    /// island, 6 pt on the open panel. The body is inset by this much on
    /// each side; the top edge spans the full rect.
    var earRadius: CGFloat = 0

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
        get { AnimatablePair(AnimatablePair(topRadius, bottomRadius), earRadius) }
        set { topRadius = newValue.first.first; bottomRadius = newValue.first.second; earRadius = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let e = max(0, min(earRadius, rect.width / 4, rect.height / 2))
        let body = rect.insetBy(dx: e, dy: 0)
        let maxRadius = min(body.width, body.height) / 2
        if e < 0.01 {
            return UnevenRoundedRectangle(
                topLeadingRadius: min(topRadius, maxRadius),
                bottomLeadingRadius: min(bottomRadius, maxRadius),
                bottomTrailingRadius: min(bottomRadius, maxRadius),
                topTrailingRadius: min(topRadius, maxRadius),
                style: .circular
            ).path(in: rect)
        }
        let r = min(bottomRadius, maxRadius)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        // Right ear: from the top edge curving in and down to the body. The
        // control point sits on the diagonal, which gives the reference taper
        // (out by 5, 3, 2, 1.25, 1, 0 pt over the first 5 pt on the island).
        path.addQuadCurve(to: CGPoint(x: body.maxX, y: rect.minY + e), control: CGPoint(x: body.maxX + 0.35 * e, y: rect.minY + 0.35 * e))
        path.addLine(to: CGPoint(x: body.maxX, y: body.maxY - r))
        path.addArc(tangent1End: CGPoint(x: body.maxX, y: body.maxY), tangent2End: CGPoint(x: body.maxX - r, y: body.maxY), radius: r)
        path.addLine(to: CGPoint(x: body.minX + r, y: body.maxY))
        path.addArc(tangent1End: CGPoint(x: body.minX, y: body.maxY), tangent2End: CGPoint(x: body.minX, y: body.maxY - r), radius: r)
        path.addLine(to: CGPoint(x: body.minX, y: rect.minY + e))
        // Left ear.
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY), control: CGPoint(x: body.minX - 0.35 * e, y: rect.minY + 0.35 * e))
        path.closeSubpath()
        return path
    }
}

/// A fixed-size island for previews and snapshot tests. The live notch home
/// (App/UI/Notch/NotchShellView.swift) draws the shape itself and puts
/// `NotchIslandContent` inside it.
struct NotchIslandView: View {
    var state: NotchIslandState
    var level: CGFloat = 0.5
    var phase: Double? = nil

    static let height: CGFloat = 33
    static let idleWidth: CGFloat = 185.5
    static let activeWidth: CGFloat = 345.5
    static let bottomRadius: CGFloat = 13
    static let earRadius: CGFloat = 5

    private var width: CGFloat { state == .idle ? Self.idleWidth : Self.activeWidth }

    var body: some View {
        ZStack {
            NotchIslandShape().fill(Color.black)
            NotchIslandContent(state: state, level: level, phase: phase)
        }
        .frame(width: width, height: Self.height)
        .clipShape(NotchIslandShape())
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: state)
    }
}

/// What sits inside the island: state label left, indicator right, a glow in
/// the state colour from the right end. Fills whatever frame it gets.
struct NotchIslandContent: View {
    var state: NotchIslandState
    var level: CGFloat = 0.5
    var phase: Double? = nil
    /// Floating-pill mode shows the buddy triangle on the left while idle.
    var buddyColor: Color? = nil

    var body: some View {
        ZStack {
            if state != .idle {
                // Measured: the state colour at ~40% over the last ~20 pt,
                // fading to nothing ~38 pt in (live capture: the dark run ends ~32 pt from the right edge).
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: state.glow.opacity(0.34), location: 0.45),
                            .init(color: state.glow.opacity(0.43), location: 1),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 38)
                }

                HStack(spacing: 0) {
                    Text(state.title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Color(hex: "#EBEBED"))
                        .shadow(color: state.tint.opacity(0.25), radius: 3)
                        .fixedSize()
                        .padding(.leading, 22.5)
                    Spacer(minLength: 0)
                    indicator
                        .frame(width: 26, height: 14)
                        .shadow(color: state.tint.opacity(0.6), radius: 3)
                        .padding(.trailing, 16)
                }
                .padding(.top, 1)
                .transition(.opacity)
            } else if let buddyColor {
                HStack {
                    Triangle()
                        .fill(buddyColor)
                        .frame(width: 9, height: 9)
                        .rotationEffect(.degrees(-35))
                        .shadow(color: buddyColor.opacity(0.8), radius: 3)
                        .padding(.leading, 14)
                    Spacer(minLength: 0)
                }
                .transition(.opacity)
            }
        }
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
                        .opacity(0.35 + 0.65 * NotchIslandView.pulse(t: t, index: i))
                }
            }
        case .listening, .speaking:
            HStack(alignment: .center, spacing: 2) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule()
                        .fill(state.tint)
                        .frame(width: 2, height: NotchIslandView.barHeight(t: t, index: i, level: level))
                }
            }
        }
    }

}

extension NotchIslandView {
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
