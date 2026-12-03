//
//  RadarSweepView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import SwiftUI

struct RadarSweepView: View {

    let size: CGFloat

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    private let glow = Color(red: 0.25, green: 0.90, blue: 0.83)

    private enum Configuration {

        static let duration: TimeInterval = 5

        static let frameInterval: TimeInterval = 1.0 / 30.0
    }

    // MARK: - Body

    var body: some View {

        Group {

            if reduceMotion {

                sweepContent

            } else {

                TimelineView(
                    .animation(
                        minimumInterval: Configuration.frameInterval
                    )
                ) { context in

                    sweepContent
                        .rotationEffect(
                            .degrees(
                                rotationAngle(at: context.date)
                            )
                        )
                }
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Sweep Content

    private var sweepContent: some View {

        ZStack {

            Circle()
                .fill(
                    AngularGradient(
                        gradient: Gradient(stops: [
                            .init(
                                color: .clear,
                                location: 0
                            ),
                            .init(
                                color: .clear,
                                location: 0.72
                            ),
                            .init(
                                color: glow.opacity(0.05),
                                location: 0.80
                            ),
                            .init(
                                color: glow.opacity(0.35),
                                location: 1
                            )
                        ]),
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360)
                    )
                )

            Rectangle()
                .fill(glow.opacity(0.8))
                .frame(
                    width: size / 2,
                    height: 2
                )
                .offset(x: size / 4)
        }
        .frame(width: size, height: size)
    }

    // MARK: - Rotation

    private func rotationAngle(
        at date: Date
    ) -> Double {

        let elapsed = date
            .timeIntervalSinceReferenceDate
            .truncatingRemainder(
                dividingBy: Configuration.duration
            )

        return elapsed / Configuration.duration * 360
    }
}
