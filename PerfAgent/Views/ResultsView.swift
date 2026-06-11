//
//  ResultsView.swift
//  PerfAgent — OpsMind iOS
//
//  Renders the analysis: health banner (matching the portfolio's
//  EXCELLENT/GOOD/FAIR/CRITICAL grading), detected skill chips,
//  and severity-sorted finding cards.
//

import SwiftUI

struct ResultsView: View {
    let result: AnalysisResult
    var isDemo: Bool = false

    private var sortedFindings: [Finding] {
        result.findings.sorted { $0.severity.sortOrder < $1.severity.sortOrder }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if isDemo {
                Label("Demo analysis — sample incident data", systemImage: "sparkles")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.purple)
            }

            healthBanner
            summaryCard
            skillChips

            Text("Findings (\(sortedFindings.count))")
                .font(.headline)

            ForEach(sortedFindings) { finding in
                FindingCard(finding: finding)
            }
        }
    }

    private var healthBanner: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(result.gradeColor.opacity(0.25), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: CGFloat(result.healthScore) / 100)
                    .stroke(result.gradeColor,
                            style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(result.healthScore)")
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
            }
            .frame(width: 72, height: 72)

            VStack(alignment: .leading, spacing: 4) {
                Text(result.grade)
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(result.gradeColor)
                Text("System Health Score")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding()
        .background(result.gradeColor.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(result.gradeColor.opacity(0.4), lineWidth: 1)
        )
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Executive Summary", systemImage: "text.alignleft")
                .font(.subheadline.weight(.semibold))
            Text(result.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var skillChips: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Detected Skills")
                .font(.subheadline.weight(.semibold))
            FlowChips(skills: result.detectedSkills.compactMap { SkillName(rawValue: $0) })
        }
    }
}

// MARK: - Finding card

struct FindingCard: View {
    let finding: Finding
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy) { expanded.toggle() }
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: finding.skillEnum?.icon ?? "questionmark.circle")
                        .foregroundStyle(finding.severity.color)
                        .frame(width: 24)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(finding.title)
                            .font(.subheadline.weight(.semibold))
                            .multilineTextAlignment(.leading)
                        HStack(spacing: 6) {
                            severityBadge
                            Text(finding.skillEnum?.displayName ?? finding.skill)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(alignment: .leading, spacing: 10) {
                    detailSection(title: "Evidence", icon: "magnifyingglass",
                                  text: finding.evidence, mono: true)
                    detailSection(title: "Recommendation", icon: "wrench.and.screwdriver.fill",
                                  text: finding.recommendation, mono: false)
                }
                .transition(.opacity)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(finding.severity.color.opacity(0.35), lineWidth: 1)
        )
    }

    private var severityBadge: some View {
        Text(finding.severity.rawValue.uppercased())
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(finding.severity.color.opacity(0.2))
            .foregroundStyle(finding.severity.color)
            .clipShape(Capsule())
    }

    private func detailSection(title: String, icon: String, text: String, mono: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(text)
                .font(mono ? .system(.caption, design: .monospaced) : .caption)
                .foregroundStyle(.primary)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.tertiarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}

// MARK: - Skill chips flow layout

struct FlowChips: View {
    let skills: [SkillName]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8)],
                  alignment: .leading, spacing: 8) {
            ForEach(skills) { skill in
                HStack(spacing: 4) {
                    Image(systemName: skill.icon)
                        .font(.caption2)
                    Text(skill.displayName)
                        .font(.caption2.weight(.medium))
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.green.opacity(0.15))
                .foregroundStyle(.green)
                .clipShape(Capsule())
            }
        }
    }
}

#Preview {
    ScrollView {
        ResultsView(result: DemoData.sampleResult, isDemo: true)
            .padding()
    }
    .preferredColorScheme(.dark)
}
