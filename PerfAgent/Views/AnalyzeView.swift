//
//  AnalyzeView.swift
//  PerfAgent — OpsMind iOS
//
//  Log input: upload a file (.log/.txt), paste text, or load the
//  bundled demo incident. Analysis runs against the Anthropic API,
//  or fully offline in Demo mode.
//

import SwiftUI
import UniformTypeIdentifiers

struct AnalyzeView: View {
    @State private var logText: String = ""
    @State private var state: AnalysisState = .idle
    @State private var showFileImporter = false
    @State private var importError: String?
    @State private var isDemo = false

    private var hasAPIKey: Bool {
        !(KeychainHelper.loadAPIKey() ?? "").isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    inputCard

                    actionButtons

                    if let importError {
                        Text(importError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }

                    switch state {
                    case .idle:
                        EmptyView()
                    case .analyzing:
                        analyzingCard
                    case .done(let result):
                        ResultsView(result: result, isDemo: isDemo)
                    case .failed(let message):
                        errorCard(message)
                    }
                }
                .padding()
            }
            .navigationTitle("OpsMind")
            .navigationBarTitleDisplayMode(.large)
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.plainText, .log, .text, .data],
                allowsMultipleSelection: false
            ) { result in
                handleFileImport(result)
            }
        }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("AI SRE Copilot")
                .font(.headline)
                .foregroundStyle(.green)
            Text("Upload infrastructure or database logs and OpsMind will classify issues across 10 SRE skills, score system health, and recommend fixes.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Log input", systemImage: "doc.text.fill")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if !logText.isEmpty {
                    Text("\(logText.count) chars")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Button {
                        logText = ""
                        state = .idle
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            TextEditor(text: $logText)
                .font(.system(.caption, design: .monospaced))
                .frame(minHeight: 140, maxHeight: 220)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.green.opacity(0.3), lineWidth: 1)
                )
                .overlay(alignment: .topLeading) {
                    if logText.isEmpty {
                        Text("Paste logs here, or use the buttons below…")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .padding(16)
                            .allowsHitTesting(false)
                    }
                }
        }
    }

    private var actionButtons: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    showFileImporter = true
                } label: {
                    Label("Upload Log File", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    loadDemo()
                } label: {
                    Label("Load Demo", systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.purple)
            }

            Button {
                Task { await runAnalysis() }
            } label: {
                if case .analyzing = state {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else {
                    Label("Analyze with OpsMind", systemImage: "brain.head.profile")
                        .frame(maxWidth: .infinity)
                        .fontWeight(.semibold)
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(logText.isEmpty || isAnalyzing)

            if !hasAPIKey {
                Label("No API key set — live analysis disabled. Demo mode works offline.",
                      systemImage: "key.slash")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    private var analyzingCard: some View {
        HStack(spacing: 12) {
            ProgressView()
            VStack(alignment: .leading, spacing: 2) {
                Text("Analyzing logs…")
                    .font(.subheadline.weight(.semibold))
                Text("claude-sonnet-4-5 · max_tokens 8192")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func errorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Analysis failed", systemImage: "exclamationmark.octagon.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.red)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.red.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Logic

    private var isAnalyzing: Bool {
        if case .analyzing = state { return true }
        return false
    }

    private func loadDemo() {
        logText = DemoData.sampleLog
        importError = nil
        state = .idle
        isDemo = true
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        importError = nil
        isDemo = false
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                guard let text = String(data: data, encoding: .utf8)
                        ?? String(data: data, encoding: .ascii) else {
                    importError = "File is not readable text."
                    return
                }
                logText = text
                state = .idle
            } catch {
                importError = "Could not read file: \(error.localizedDescription)"
            }
        case .failure(let error):
            importError = "Import failed: \(error.localizedDescription)"
        }
    }

    private func runAnalysis() async {
        state = .analyzing

        // Demo mode: if demo log is loaded and no API key, return the
        // pre-baked analysis (offline). With a key, demo runs live too.
        if isDemo && !hasAPIKey {
            try? await Task.sleep(for: .seconds(1.2))
            state = .done(DemoData.sampleResult)
            return
        }

        do {
            let result = try await AnthropicClient.analyze(logText: logText)
            state = .done(result)
        } catch {
            // Demo fallback even on live failure, so the demo always works
            if isDemo {
                state = .done(DemoData.sampleResult)
            } else {
                state = .failed(error.localizedDescription)
            }
        }
    }
}

extension UTType {
    static var log: UTType {
        UTType(filenameExtension: "log") ?? .plainText
    }
}

#Preview {
    AnalyzeView()
}
