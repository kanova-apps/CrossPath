import Foundation

enum AppConfiguration {
    nonisolated static let supportEmail = "kanova.support@gmail.com"
    nonisolated static let websiteURL = URL(string: "https://kanova-apps.github.io/")!
    nonisolated static let crossPathURL = websiteURL.appendingPathComponent("crosspath", isDirectory: true)
    nonisolated static let privacyPolicyURL = crossPathURL.appendingPathComponent("privacy", isDirectory: true)
    nonisolated static let termsOfUseURL = crossPathURL.appendingPathComponent("terms", isDirectory: true)
    nonisolated static let communityGuidelinesURL = crossPathURL.appendingPathComponent("community", isDirectory: true)
    nonisolated static let supportURL = crossPathURL.appendingPathComponent("support", isDirectory: true)
}
