//
//  AnthropicClient.swift
//  PerfAgent — OpsMind iOS
//
//  Calls the Anthropic Messages API directly from device.
//  Constants match the perf-agent production server:
//    model: claude-sonnet-4-5
//    max_tokens: 8192  (correlator — NEVER lower this; truncation
//                       mid-findings-array was the root cause of the
//                       "0 findings / FAIR banner" bug)
//

import Foundation

struct AnthropicClient {

    static let model = "claude-sonnet-4-5"
    static let maxTokens = 8192
    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    static let apiVersion = "2023-06-01"

    // System prompt mirrors prompts.ts correlator: classify across all
    // 10 skills and return strict JSON only.
    static let systemPrompt = """
    You are OpsMind, an AI SRE copilot that analyzes infrastructure and \
    database logs. Classify issues across these 10 skills: slow-query, \
    lock-contention, connection-pool, memory-pressure, disk-io, \
    replication-lag, index-health, network-latency, app-errors, kubernetes.

    Respond with ONLY a JSON object — no preamble, no markdown fences — \
    in exactly this shape:
    {
      "summary": "2-3 sentence executive summary of system health",
      "health_score": <integer 0-100>,
      "detected_skills": ["skill-name", ...],
      "findings": [
        {
          "skill": "<one of the 10 skill names>",
          "severity": "critical|high|medium|low|info",
          "title": "short finding title",
          "evidence": "the specific log lines or patterns supporting this",
          "recommendation": "concrete remediation steps"
        }
      ]
    }

    Order findings by severity (critical first). Cite real log evidence. \
    If logs are healthy, return an empty findings array and a high score.
    """

    enum ClientError: LocalizedError {
        case missingAPIKey
        case httpError(Int, String)
        case emptyResponse
        case unparseable

        var errorDescription: String? {
            switch self {
            case .missingAPIKey:
                return "No API key set. Add your Anthropic API key in Settings."
            case .httpError(let code, let body):
                return "API error \(code): \(body)"
            case .emptyResponse:
                return "The API returned an empty response."
            case .unparseable:
                return "Could not parse analysis JSON after all fallback layers."
            }
        }
    }

    static func analyze(logText: String) async throws -> AnalysisResult {
        guard let apiKey = KeychainHelper.loadAPIKey(), !apiKey.isEmpty else {
            throw ClientError.missingAPIKey
        }

        // Truncate very large logs client-side to keep requests sane.
        let maxChars = 120_000
        let trimmedLog = logText.count > maxChars
            ? String(logText.suffix(maxChars))
            : logText

        let body: [String: Any] = [
            "model": model,
            "max_tokens": maxTokens,
            "system": systemPrompt,
            "messages": [
                ["role": "user",
                 "content": "Analyze these logs:\n\n\(trimmedLog)"]
            ]
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(apiVersion, forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.timeoutInterval = 120

        let (data, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            let bodyText = String(data: data, encoding: .utf8) ?? "unknown"
            throw ClientError.httpError(http.statusCode, bodyText)
        }

        // Extract the text block from the Messages API response.
        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let content = json["content"] as? [[String: Any]],
            let text = content.compactMap({ $0["text"] as? String }).first,
            !text.isEmpty
        else {
            throw ClientError.emptyResponse
        }

        return try parseWithFallback(text)
    }

    // MARK: - 4-layer fallback parser (parse → repair → sanitize → regex)
    // Ported from the perf-agent server's JSON resilience strategy.

    static func parseWithFallback(_ raw: String) throws -> AnalysisResult {
        let decoder = JSONDecoder()

        // Layer 1: direct parse
        if let data = raw.data(using: .utf8),
           let result = try? decoder.decode(AnalysisResult.self, from: data) {
            return result
        }

        // Layer 2: repair — strip markdown fences and surrounding prose
        var repaired = raw
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let data = repaired.data(using: .utf8),
           let result = try? decoder.decode(AnalysisResult.self, from: data) {
            return result
        }

        // Layer 3: sanitize — extract from first { to last }
        if let first = repaired.firstIndex(of: "{"),
           let last = repaired.lastIndex(of: "}") {
            repaired = String(repaired[first...last])
            if let data = repaired.data(using: .utf8),
               let result = try? decoder.decode(AnalysisResult.self, from: data) {
                return result
            }
        }

        // Layer 4: regex extraction of a truncated findings array —
        // close any unterminated array/object and retry.
        var patched = repaired
        let openBraces = patched.filter { $0 == "{" }.count
        let closeBraces = patched.filter { $0 == "}" }.count
        let openBrackets = patched.filter { $0 == "[" }.count
        let closeBrackets = patched.filter { $0 == "]" }.count
        // Trim trailing partial token after the last complete object
        if let lastComplete = patched.range(of: "}", options: .backwards) {
            patched = String(patched[..<lastComplete.upperBound])
        }
        patched += String(repeating: "]", count: max(0, openBrackets - closeBrackets))
        patched += String(repeating: "}", count: max(0, openBraces - closeBraces))
        if let data = patched.data(using: .utf8),
           let result = try? decoder.decode(AnalysisResult.self, from: data) {
            return result
        }

        throw ClientError.unparseable
    }
}
