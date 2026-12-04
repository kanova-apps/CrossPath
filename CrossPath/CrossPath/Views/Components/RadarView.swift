//
//  RadarView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//


import SwiftUI

struct RadarView: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let users: [NearbyUser]
    let isDiscovering: Bool

    var onUserSelected: ((NearbyUser) -> Void)? = nil


    private let glow = Color(red: 0.25, green: 0.90, blue: 0.83)

    // MARK: - Body

    var body: some View {
        VStack(spacing: 16) {
            radarContent
                .padding(12)
                .background(CrossPathTheme.radarBackground, in: RoundedRectangle(cornerRadius: CrossPathTheme.Radius.large))

            statusView

            legendView
        }
        .padding(.vertical, 12)
    }

    // MARK: - Radar Content

    private var radarContent: some View {

        GeometryReader { geometry in

            let size = min(
                geometry.size.width,
                geometry.size.height
            )

            let center = CGPoint(
                x: geometry.size.width / 2,
                y: geometry.size.height / 2
            )

            ZStack {

                radarBackground(size: size)

                radarGrid(size: size)

                if isDiscovering {

                    RadarSweepView(size: size)
                }

                centerMarker

                if isDiscovering {

                    ForEach(users, id: \.profile.id) { user in

                        userMarker(user)
                            .position(
                                position(
                                    for: user,
                                    center: center,
                                    size: size
                                )
                            )
                    }
                }
            }
            .frame(
                width: geometry.size.width,
                height: geometry.size.height
            )
        }
        .aspectRatio(1, contentMode: .fit)
    }

    // MARK: - Background

    private func radarBackground(
        size: CGFloat
    ) -> some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        glow.opacity(0.16),
                        CrossPathTheme.radarBackground
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: size / 2
                )
            )
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    // MARK: - Grid

    private func radarGrid(
        size: CGFloat
    ) -> some View {
        ZStack {
            ForEach(1...3, id: \.self) { ring in
                Circle()
                    .stroke(
                        glow.opacity(0.38),
                        style: StrokeStyle(
                            lineWidth: 1,
                            dash: [4, 5]
                        )
                    )
                    .frame(
                        width: size * CGFloat(ring) / 3,
                        height: size * CGFloat(ring) / 3
                    )
            }

            Path { path in
                path.move(
                    to: CGPoint(x: size / 2, y: 0)
                )

                path.addLine(
                    to: CGPoint(x: size / 2, y: size)
                )

                path.move(
                    to: CGPoint(x: 0, y: size / 2)
                )

                path.addLine(
                    to: CGPoint(x: size, y: size / 2)
                )
            }
            .stroke(
                glow.opacity(0.20),
                style: StrokeStyle(
                    lineWidth: 1,
                    dash: [4, 5]
                )
            )
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }


    // MARK: - Current User

    private var centerMarker: some View {
        VStack(spacing: 3) {
            Image(systemName: "person.fill")
                .font(.system(size: 18))

            Text("YOU")
                .font(.system(
                    size: 9,
                    weight: .bold
                ))
        }
        .foregroundStyle(CrossPathTheme.radarBackground)
        .frame(width: 52, height: 52)
        .background(glow)
        .clipShape(Circle())
        .overlay {
            Circle()
                .stroke(
                    Color.white.opacity(0.8),
                    lineWidth: 2
                )
        }
        .shadow(
            color: .teal.opacity(0.3),
            radius: 8
        )
        .accessibilityLabel("Your position")
    }

    // MARK: - Nearby User Marker

    private func userMarker(
        _ user: NearbyUser
    ) -> some View {
        Button {
            onUserSelected?(user)
        } label: {
            VStack(spacing: 3) {
                Text(
                    user.profile.initials.isEmpty
                        ? "?"
                        : user.profile.initials
                )
                .font(.system(
                    size: 13,
                    weight: .bold
                ))
                .foregroundStyle(CrossPathTheme.radarBackground)
                .frame(width: 38, height: 38)
                .background(proximityColor(for: user))
                .clipShape(Circle())
                .overlay {
                    Circle()
                        .stroke(
                            Color.white.opacity(0.8),
                            lineWidth: 2
                        )
                }
                .shadow(
                    color: proximityColor(for: user)
                        .opacity(0.3),
                    radius: 5
                )

                Text("\(user.matchScore)%")
                    .font(.system(
                        size: 10,
                        weight: .semibold
                    ))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(CrossPathTheme.radarBackground)
                    .clipShape(Capsule())
            }
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(user.profile.name)
        .accessibilityValue(
            "\(user.matchScore) percent match, " +
            proximityTitle(for: user)
        )
        .accessibilityHint(
            onUserSelected == nil
                ? ""
                : "Opens nearby user profile"
        )
    }

    // MARK: - Position Calculation

    private func position(
        for user: NearbyUser,
        center: CGPoint,
        size: CGFloat
    ) -> CGPoint {

        let angle = stableAngle(
            for: user.profile.id
        )

        let maximumRadius = max(
            0,
            size / 2 - 38
        )

        let radius: CGFloat

        switch user.proximity {

        case .immediate:

            radius = maximumRadius * 0.45

        case .near:

            radius = maximumRadius * 0.72

        case .far:

            radius = maximumRadius
        }

        return CGPoint(
            x: center.x + CGFloat(cos(angle)) * radius,
            y: center.y + CGFloat(sin(angle)) * radius
        )
    }

    private func stableAngle(
        for id: UUID
    ) -> Double {
        let seed = id.uuidString.utf8.reduce(
            UInt64(0)
        ) { result, byte in
            (result &* 31) &+ UInt64(byte)
        }

        let degrees = Double(seed % 360)

        return degrees * .pi / 180
    }

    // MARK: - Proximity

    private func proximityColor(
        for user: NearbyUser
    ) -> Color {
        switch user.proximity {
        case .immediate:
            return glow

        case .near:
            return Color(red: 0.45, green: 0.73, blue: 1)

        case .far:
            return Color(red: 1, green: 0.73, blue: 0.38)
        }
    }

    private func proximityTitle(
        for user: NearbyUser
    ) -> String {
        user.proximity.title
    }

    // MARK: - Discovery Status

    private var statusView: some View {
        VStack(spacing: 5) {
            HStack(spacing: 7) {
                Circle()
                    .fill(
                        isDiscovering
                            ? Color.green
                            : Color.secondary
                    )
                    .frame(width: 8, height: 8)

                Text(
                    isDiscovering
                        ? "Discovering nearby people"
                        : "Discovery inactive"
                )
                .font(.subheadline.weight(.medium))
            }

            Text(statusMessage)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.2),
            value: isDiscovering
        )
    }

    private var statusMessage: String {
        guard isDiscovering else {
            return "Start discovery to find people nearby"
        }

        switch users.count {
        case 0:
            return "Searching for nearby users..."

        case 1:
            return "1 person nearby"

        default:
            return "\(users.count) people nearby"
        }
    }

    // MARK: - Legend

    private var legendView: some View {
        VStack(spacing: 8) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(spacing: 18))
            layout {
                legendItem(
                    title: "Very close",
                    color: glow
                )

                legendItem(
                    title: "Nearby",
                    color: Color(red: 0.45, green: 0.73, blue: 1)
                )

                legendItem(
                    title: "Within range",
                    color: Color(red: 1, green: 0.73, blue: 0.38)
                )
            }

            Text("Approximate proximity, not actual direction.")
                .multilineTextAlignment(.center)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
    }
    

    private func legendItem(
        title: String,
        color: Color
    ) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)

            Text(title)
        }
    }
}
