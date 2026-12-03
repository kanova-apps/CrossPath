//
//  CrossPathLaunchView.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import SwiftUI

struct CrossPathLaunchView<Content: View>: View {

    @State private var showSplash = true

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ZStack {

            content
                .allowsHitTesting(!showSplash)
                .accessibilityHidden(showSplash)

            if showSplash {
                CrossPathSplashView {
                    showSplash = false
                }
                .transition(
                    reduceMotion ? .identity : .opacity
                )
                .zIndex(1)
            }
        }
    }
}
