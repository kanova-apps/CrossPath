//
//  DiscoverySessionService.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation
import Combine

@MainActor
final class DiscoverySessionService: ObservableObject {

    // MARK: - Published Properties

    @Published private(set) var session: DiscoverySession?

    // MARK: - Private Properties

    private var expirationTask: Task<Void, Never>?

    // MARK: - Callbacks

    var onSessionExpired: (() -> Void)?

    // MARK: - Start

    func start(duration: DiscoveryDuration) {
        stop()

        let newSession = DiscoverySession(
            duration: duration
        )

        session = newSession

        scheduleExpiration(for: newSession)
    }

    // MARK: - Stop

    func stop() {
        expirationTask?.cancel()
        expirationTask = nil

        session = nil
    }

    // MARK: - Validation

    func validateSession() {
        guard let session,
              session.isExpired else {
            return
        }

        expireSession()
    }

    // MARK: - Expiration

    private func scheduleExpiration(
        for session: DiscoverySession
    ) {
        guard let remainingTime = session.remainingTime else {
            return
        }

        expirationTask = Task { [weak self] in
            do {
                try await Task.sleep(
                    for: .seconds(remainingTime)
                )
            } catch {
                return
            }

            guard !Task.isCancelled,
                  let self,
                  self.session?.id == session.id else {
                return
            }

            self.expireSession()
        }
    }

    private func expireSession() {
        guard session != nil else {
            return
        }

        stop()

        onSessionExpired?()
    }
}
