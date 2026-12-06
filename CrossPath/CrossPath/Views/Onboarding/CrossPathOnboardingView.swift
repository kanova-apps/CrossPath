import SwiftUI

struct CrossPathOnboardingView: View {
    let onFinish: () -> Void
    @State private var page = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Kind { case discovery, networking, connections, safety, profile }
    private struct Page {
        let kind: Kind
        let title: String
        let detail: String
        let note: String
    }

    private var pages: [Page] {
        var items = [Page(kind: .discovery, title: "Discover people.\nCreate opportunities.", detail: "Meet nearby people with shared interests and complementary goals.", note: "Local networking needs no email account. Accepted connections can exchange Bluetooth messages when compatible devices are in range.")]
        if NetworkingBuildConfiguration.experimentalDiscoveryEnabled {
            items.append(Page(kind: .networking, title: "Discover your way", detail: "Explore Bluetooth, Wi-Fi and optional location discovery.", note: "Development services require an email account for cloud networking. Location discovery sends rounded coordinates when enabled. Cloud profiles and messages are stored online. Supported devices can use Nearby Interaction and NFC reading. Use test data only."))
        } else if NetworkingBuildConfiguration.cloudNetworkingEnabled {
            items.append(Page(kind: .networking, title: "Discover your way", detail: "Find nearby people through Bluetooth, Wi-Fi or optional location discovery.", note: "Online networking requires an email account. Location discovery sends rounded coordinates when enabled. Cloud profiles and messages may be stored online."))
        }
        items.append(Page(kind: .connections, title: "Build meaningful connections", detail: "Send connection requests and continue the conversation with accepted connections.", note: "Nearby messaging requires a compatible nearby connection. You decide who to connect with."))
        items.append(Page(kind: .safety, title: "Connect with confidence", detail: "Control your visibility, choose what you share and block or report unwanted contacts.", note: "Your local profile shares selected information during discovery. Safety reports require internet access and may create a pseudonymous account and send report details and identifiers online. Visit the Safety Center for support and data controls."))
        items.append(Page(kind: .profile, title: "Your next connection\nstarts here", detail: "Create your profile with your interests and networking goals.", note: "Review sharing preferences before discovery. Bluetooth access supports nearby networking; camera access is used for QR scanning."))
        return items
    }
    private let navy = Color(red: 11/255, green: 19/255, blue: 36/255)
    private let teal = Color(red: 121/255, green: 223/255, blue: 211/255)
    private var isLastPage: Bool { page == pages.count - 1 }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Label("CrossPath", systemImage: "antenna.radiowaves.left.and.right").font(.headline)
                Spacer()
                Button("Skip", action: onFinish).frame(minWidth: 44, minHeight: 44)
            }
            .padding(.horizontal, 24)
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { index in
                    ScrollView {
                        VStack(spacing: 18) {
                            illustration(pages[index].kind)
                            Text(pages[index].title)
                                .font(.largeTitle.bold())
                                .accessibilityAddTraits(.isHeader)
                            Text(pages[index].detail)
                                .font(.body)
                                .foregroundStyle(.secondary)
                            Text(pages[index].note)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .padding(14)
                                .frame(maxWidth: .infinity)
                                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                        }
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 480)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                    }
                    .scrollIndicators(.hidden)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            VStack(spacing: 12) {
                Text("Step \(page + 1) of \(pages.count)")
                    .font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    ForEach(pages.indices, id: \.self) { index in
                        Capsule().fill(index == page ? CrossPathTheme.accent : Color.secondary.opacity(0.25))
                            .frame(width: index == page ? 24 : 8, height: 8)
                    }
                }.accessibilityHidden(true)
                Button {
                    if isLastPage { onFinish() } else { navigate(to: page + 1) }
                } label: {
                    Text(isLastPage ? "Get Started" : "Continue")
                }.buttonStyle(CrossPathPrimaryButtonStyle())
                if page > 0 {
                    Button("Back") { navigate(to: page - 1) }
                        .frame(minWidth: 44, minHeight: 44)
                } else {
                    Color.clear.frame(height: 44).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 8)
        }
        .background(CrossPathTheme.background.ignoresSafeArea())
        .tint(CrossPathTheme.accent)
    }

    private func navigate(to index: Int) {
        guard pages.indices.contains(index) else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { page = index }
    }

    private func illustration(_ kind: Kind) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24).fill(navy)
            switch kind {
            case .discovery:
                ZStack {
                    ForEach([64.0, 112.0, 160.0], id: \.self) { diameter in
                        Circle().strokeBorder(teal.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 5])).frame(width: diameter, height: diameter)
                    }
                    node("person.fill", size: 56, prominent: true)
                    node("person.fill", size: 36).offset(x: -66, y: -45)
                    node("person.fill", size: 36).offset(x: 66, y: -45)
                    node("person.fill", size: 36).offset(x: 48, y: 61)
                    node("person.fill", size: 36).offset(x: -48, y: 61)
                }
            case .networking:
                VStack(spacing: 12) {
                    node("location.fill", size: 64, prominent: true)
                    HStack(spacing: 12) {
                        feature("antenna.radiowaves.left.and.right", "Bluetooth")
                        feature("wifi", "Wi-Fi")
                        feature("location.circle", "Location")
                    }
                }
            case .connections:
                HStack(spacing: 16) {
                    node("person.fill", size: 48)
                    node("bubble.left.and.bubble.right.fill", size: 72, prominent: true)
                    node("person.fill", size: 48)
                }
            case .safety:
                ZStack {
                    Circle().fill(teal.opacity(0.13)).frame(width: 142, height: 142)
                    Image(systemName: "checkmark.shield.fill").font(.system(size: 86)).foregroundStyle(teal)
                }
            case .profile:
                VStack(spacing: 9) {
                    node("person.fill", size: 52, prominent: true)
                    Capsule().fill(teal).frame(width: 76, height: 7)
                    Capsule().fill(Color.white.opacity(0.35)).frame(width: 52, height: 5)
                    HStack(spacing: 6) {
                        ForEach(0..<2) { _ in Capsule().fill(teal.opacity(0.16)).frame(width: 36, height: 13) }
                    }
                }
                .padding(16)
                .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 18))
                .overlay(alignment: .bottomTrailing) { node("plus", size: 34, prominent: true).offset(x: 12, y: 8) }
            }
        }
        .frame(height: 184)
        .accessibilityHidden(true)
    }

    private func node(_ symbol: String, size: CGFloat, prominent: Bool = false) -> some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(prominent ? navy : teal)
            .frame(width: size, height: size)
            .background(prominent ? teal : Color.white.opacity(0.09), in: Circle())
    }

    private func feature(_ symbol: String, _ title: String) -> some View {
        VStack(spacing: 5) {
            node(symbol, size: 38)
            Text(title).font(.caption2).foregroundStyle(Color.white.opacity(0.85))
        }
    }
}

#Preview("Light Mode") {
    CrossPathOnboardingView { }.preferredColorScheme(.light)
}
#Preview("Dark Mode") {
    CrossPathOnboardingView { }.preferredColorScheme(.dark)
}
