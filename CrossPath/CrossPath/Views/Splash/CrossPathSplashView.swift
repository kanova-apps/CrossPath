//
//  CrossPathSplashView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import SwiftUI

struct CrossPathSplashView: View {

    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @State private var showLogo = false
    @State private var showRadar = false
    @State private var showTitle = false
    @State private var showTagline = false

    private let backgroundColor = Color(
        red: 11 / 255,
        green: 20 / 255,
        blue: 37 / 255
    )

    private let brandColor = Color(
        red: 64 / 255,
        green: 230 / 255,
        blue: 212 / 255
    )

    var body: some View {
        ZStack {
            backgroundColor
                .ignoresSafeArea()

            VStack(spacing: 24) {

                Spacer()

                logoView

                brandTitle

                tagline

                Spacer()
            }
            .padding(24)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "CrossPath. Discover people. Create opportunities."
        )
        .task {
            await animateSplash()
        }
    }
}

// MARK: - Logo

private extension CrossPathSplashView {

    var logoView: some View {
        ZStack {

            radarRings

            Image("CrossPathLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 150, height: 150)
                .scaleEffect(showLogo ? 1 : 0.80)
                .opacity(showLogo ? 1 : 0)
        }
        .frame(width: 240, height: 240)
        .accessibilityHidden(true)
    }

    var radarRings: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in

                Circle()
                    .stroke(
                        brandColor.opacity(
                            0.30 - Double(index) * 0.08
                        ),
                        lineWidth: 1.5
                    )
                    .frame(
                        width: 160 + CGFloat(index) * 40,
                        height: 160 + CGFloat(index) * 40
                    )
                    .scaleEffect(showRadar ? 1 : 0.55)
                    .opacity(showRadar ? 1 : 0)
            }
        }
    }
}

// MARK: - Branding

private extension CrossPathSplashView {

    var brandTitle: some View {
        (
            Text("Cross")
                .foregroundColor(.white)
            +
            Text("Path")
                .foregroundColor(brandColor)
        )
        .font(.system(size: 44, weight: .bold))
        .tracking(-1.5)
        .scaleEffect(showTitle ? 1 : 0.95)
        .offset(y: showTitle ? 0 : 8)
        .opacity(showTitle ? 1 : 0)
    }

    var tagline: some View {
        Text("Discover people. Create opportunities.")
            .font(.subheadline)
            .foregroundStyle(.white.opacity(0.7))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .offset(y: showTagline ? 0 : 8)
            .opacity(showTagline ? 1 : 0)
    }
}


// MARK: - Animation

private extension CrossPathSplashView {

    @MainActor
    func animateSplash() async {

        guard !Task.isCancelled else {
            return
        }

        if reduceMotion {
            showLogo = true
            showRadar = true
            showTitle = true
            showTagline = true

            onFinish()
            return
        }

        withAnimation(.easeOut(duration: 0.65)) {
            showLogo = true
        }

        withAnimation(.easeOut(duration: 1.0)) {
            showRadar = true
        }

        withAnimation(
            .easeOut(duration: 0.50).delay(0.25)
        ) {
            showTitle = true
        }

        withAnimation(
            .easeOut(duration: 0.50).delay(0.50)
        ) {
            showTagline = true
        }

        do {
            try await Task.sleep(for: .seconds(2))
        } catch {
            return
        }

        guard !Task.isCancelled else {
            return
        }

        withAnimation(.easeInOut(duration: 0.35)) {
            onFinish()
        }
    }
}

// MARK: - Preview

#Preview {
    CrossPathSplashView {
        print("Splash completed")
    }
}
