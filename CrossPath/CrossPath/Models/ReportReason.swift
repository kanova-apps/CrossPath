//
//  ReportReason.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated enum ReportReason:
    String,
    Codable,
    CaseIterable,
    Identifiable,
    Sendable {

    case harassment

    case inappropriateContent

    case impersonation

    case spam

    case suspiciousBehaviour

    case other

    var id: String {
        rawValue
    }

    var title: String {

        switch self {

        case .harassment:
            "Harassment or bullying"

        case .inappropriateContent:
            "Inappropriate content"

        case .impersonation:
            "Fake profile or impersonation"

        case .spam:
            "Spam or advertising"

        case .suspiciousBehaviour:
            "Suspicious behaviour"

        case .other:
            "Other"
        }
    }

    var icon: String {

        switch self {

        case .harassment:
            "exclamationmark.bubble"

        case .inappropriateContent:
            "eye.slash"

        case .impersonation:
            "person.crop.circle.badge.questionmark"

        case .spam:
            "envelope.badge"

        case .suspiciousBehaviour:
            "exclamationmark.shield"

        case .other:
            "ellipsis.circle"
        }
    }
}
