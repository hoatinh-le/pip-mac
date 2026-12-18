//
//  HCBuddy.swift
//  Pip
//
//  Styling for what appears next to the cursor buddy, copied from the
//  reference app: the label bubble is a buddy-coloured capsule with bold
//  white text and a soft glow ("right here!"), and the reply card is a
//  white rounded card with a grey hairline, a soft shadow and a small tail
//  pointing back at the triangle.
//

import SwiftUI

extension View {
    /// Buddy-coloured capsule label used for pointing, welcome and error lines.
    func hcBuddyBubble(color: Color, glow: CGFloat = 0) -> some View {
        self
            .font(.system(size: 12.5, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .fill(color)
                    .shadow(color: color.opacity(0.5 + glow), radius: 6 + glow * 16, x: 0, y: 0)
            )
    }
}

/// Speech-tail shape: a small rounded triangle pointing down-left.
struct HCCardTail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.minX + rect.width * 0.35, y: rect.minY + rect.height * 0.35))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.25, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

extension View {
    /// White reply card next to the buddy: 14 pt radius, grey hairline, soft
    /// shadow and a small tail at the top-left pointing back at the triangle.
    func hcReplyCard(maxWidth: CGFloat = 300) -> some View {
        self
            .font(.system(size: 13.5))
            .foregroundColor(Color(hex: "#3A3A3A"))
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: maxWidth, alignment: .leading)
            .padding(.leading, 15)
            .padding(.trailing, 18)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(hex: "#FBFBFB"))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color(hex: "#DADADA"), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.18), radius: 14, x: 0, y: 6)
            )
            .overlay(alignment: .topLeading) {
                HCCardTail()
                    .fill(Color(hex: "#FBFBFB"))
                    .frame(width: 12, height: 10)
                    .scaleEffect(x: 1, y: -1)
                    .offset(x: 10, y: -8)
            }
    }
}
