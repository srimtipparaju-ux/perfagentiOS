# OpsMind iOS — PerfAgent Mobile Client

Native SwiftUI iOS client for the PerfAgent → OpsMind AI SRE Copilot Platform. Upload infrastructure/database logs, analyze them with Claude across the same 10 SRE skills as the production server, and view a health-scored incident report — all from your phone.

## Features

- **Log upload** — import `.log`/`.txt` files via the iOS Files picker, or paste logs directly
- **Live AI analysis** — calls the Anthropic Messages API directly from device (`claude-sonnet-4-5`, `max_tokens: 8192`, matching the production correlator)
- **Demo mode** — bundled sample incident (cascading checkout failure across Postgres, PgBouncer, and Kubernetes) with a pre-baked analysis, so the app works fully offline with no API key
- **Secure key storage** — API key lives in the iOS Keychain (device-only), never in UserDefaults
- **Same engine semantics as perfagent server**:
  - 10 skills including `kubernetes` (SkillName enum mirrors `types.ts`)
  - EXCELLENT / GOOD / FAIR / CRITICAL health grading
  - 4-layer JSON fallback parser (parse → repair → sanitize → bracket-balance), ported from the server's resilience strategy — including protection against the truncation bug class

## Project structure

```
PerfAgent/
├── PerfAgentApp.swift          # App entry point
├── Models/
│   └── Models.swift            # SkillName, Severity, Finding, AnalysisResult
├── Services/
│   ├── AnthropicClient.swift   # Messages API client + fallback parser
│   ├── KeychainHelper.swift    # Secure API key storage
│   └── DemoData.swift          # Sample log + offline demo analysis
├── Views/
│   ├── ContentView.swift       # Tab navigation
│   ├── AnalyzeView.swift       # Log input, upload, demo, analyze
│   ├── ResultsView.swift       # Health banner, skill chips, finding cards
│   └── SettingsView.swift      # API key management + engine info
└── Resources/
    └── sample-incident.log     # Same incident as DemoData (for file-import testing)
```

## Setup (Xcode 16+, iOS 17+)

You're on Windows for the main project, so you'll need a Mac (or a cloud Mac like MacStadium/Xcode Cloud) to build:

1. Open Xcode → **File → New → Project → iOS App**
   - Product Name: `PerfAgent`
   - Interface: SwiftUI, Language: Swift
2. Delete the generated `ContentView.swift` and `PerfAgentApp.swift`
3. Drag the `PerfAgent/` folder contents from this package into the project navigator (check "Copy items if needed", add to target `PerfAgent`)
4. Add `sample-incident.log` to the target if you want it available for file-import testing via the Files app
5. Build and run (⌘R) — works in Simulator immediately via Demo mode

No third-party dependencies. No CocoaPods, no SPM packages — pure SwiftUI + Foundation + Security.

## Using the app

1. **Demo first**: tap **Load Demo** → **Analyze with OpsMind**. With no API key, the pre-baked analysis appears (offline). With a key saved, the demo log is analyzed live.
2. **Live analysis**: go to Settings → paste your Anthropic API key (from console.anthropic.com) → Save. Then upload or paste any log and analyze.
3. Findings are sorted critical-first; tap a card to expand evidence and remediation.

## Security note

The API key is sent only in the `x-api-key` header directly to `api.anthropic.com` over TLS. For an App Store release you'd typically proxy through your own backend (the perfagent TypeScript server is the natural fit — add a `/analyze` endpoint and point `AnthropicClient.endpoint` at it) so keys never live on devices. For a portfolio demo build, direct device → API is fine.

## Constants (do not change)

| Constant | Value | Why |
|---|---|---|
| Model | `claude-sonnet-4-5` | Matches all three codebases |
| max_tokens | `8192` | Lower values truncate the findings array mid-stream → "0 findings / FAIR banner" bug |
| Skills | 10 incl. `kubernetes` | Matches `types.ts` / `classifier.ts` |
