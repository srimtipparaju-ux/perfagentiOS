//
//  Models.swift
//  PerfAgent — OpsMind iOS
//
//  Mirrors types.ts from the perf-agent production server.
//

import Foundation
import SwiftUI

// MARK: - Skills (10 skills, matching perf-agent classifier.ts)

enum SkillName: String, Codable, CaseIterable, Identifiable {
    case slowQuery = "slow-query"
    case lockContention = "lock-contention"
    case connectionPool = "connection-pool"
    case memoryPressure = "memory-pressure"
    case diskIO = "disk-io"
    case replicationLag = "replication-lag"
    case indexHealth = "index-health"
    case networkLatency = "network-latency"
    case appErrors = "app-errors"
    case kubernetes = "kubernetes"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .slowQuery:      return "Slow Query"
        case .lockContention: return "Lock Contention"
        case .connectionPool: return "Connection Pool"
        case .memoryPressure: return "Memory Pressure"
        case .diskIO:         return "Disk I/O"
        case .replicationLag: return "Replication Lag"
        case .indexHealth:    return "Index Health"
        case .networkLatency: return "Network Latency"
        case .appErrors:      return "App Errors"
        case .kubernetes:     return "Kubernetes"
        }
    }

    var icon: String {
        switch self {
        case .slowQuery:      return "tortoise.fill"
        case .lockContention: return "lock.fill"
        case .connectionPool: return "point.3.connected.trianglepath.dotted"
        case .memoryPressure: return "memorychip.fill"
        case .diskIO:         return "internaldrive.fill"
        case .replicationLag: return "arrow.triangle.2.circlepath"
        case .indexHealth:    return "list.bullet.indent"
        case .networkLatency: return "wifi.exclamationmark"
        case .appErrors:      return "exclamationmark.triangle.fill"
        case .kubernetes:     return "shippingbox.fill"
        }
    }
}

// MARK: - Severity

enum Severity: String, Codable, CaseIterable {
    case critical, high, medium, low, info

    var color: Color {
        switch self {
        case .critical: return .red
        case .high:     return .orange
        case .medium:   return .yellow
        case .low:      return .blue
        case .info:     return .gray
        }
    }

    var sortOrder: Int {
        switch self {
        case .critical: return 0
        case .high:     return 1
        case .medium:   return 2
        case .low:      return 3
        case .info:     return 4
        }
    }
}

// MARK: - Analysis result

struct Finding: Codable, Identifiable {
    var id: UUID = UUID()
    let skill: String
    let severity: Severity
    let title: String
    let evidence: String
    let recommendation: String

    enum CodingKeys: String, CodingKey {
        case skill, severity, title, evidence, recommendation
    }

    var skillEnum: SkillName? { SkillName(rawValue: skill) }
}

struct AnalysisResult: Codable {
    let summary: String
    let healthScore: Int          // 0–100
    let findings: [Finding]
    let detectedSkills: [String]

    enum CodingKeys: String, CodingKey {
        case summary
        case healthScore = "health_score"
        case findings
        case detectedSkills = "detected_skills"
    }

    var grade: String {
        switch healthScore {
        case 90...: return "EXCELLENT"
        case 75..<90: return "GOOD"
        case 50..<75: return "FAIR"
        default: return "CRITICAL"
        }
    }

    var gradeColor: Color {
        switch healthScore {
        case 90...: return .green
        case 75..<90: return .mint
        case 50..<75: return .orange
        default: return .red
        }
    }
}

// MARK: - App state

enum AnalysisState {
    case idle
    case analyzing
    case done(AnalysisResult)
    case failed(String)
}
