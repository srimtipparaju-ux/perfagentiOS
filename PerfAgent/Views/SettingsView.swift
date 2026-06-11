//
//  SettingsView.swift
//  PerfAgent — OpsMind iOS
//
//  API key management. Key is stored in the iOS Keychain
//  (device-only, after-first-unlock) and never leaves the device
//  except in the x-api-key header to api.anthropic.com.
//

import SwiftUI

struct SettingsView: View {
    @State private var apiKeyInput: String = ""
    @State private var savedKey: String? = KeychainHelper.loadAPIKey()
    @State private var showSavedToast = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("sk-ant-…", text: $apiKeyInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(.body, design: .monospaced))

                    Button {
                        let trimmed = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        KeychainHelper.save(apiKey: trimmed)
                        savedKey = trimmed
                        apiKeyInput = ""
                        showSavedToast = true
                    } label: {
                        Label("Save API Key", systemImage: "key.fill")
                    }
                    .disabled(apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } header: {
                    Text("Anthropic API Key")
                } footer: {
                    Text("Stored securely in the iOS Keychain on this device only. Get a key at console.anthropic.com. Without a key, Demo mode still works fully offline.")
                }

                Section("Status") {
                    HStack {
                        Image(systemName: savedKey == nil ? "key.slash" : "checkmark.seal.fill")
                            .foregroundStyle(savedKey == nil ? .orange : .green)
                        Text(savedKey == nil
                             ? "No key saved — demo mode only"
                             : "Key saved (\(masked(savedKey!)))")
                            .font(.subheadline)
                    }

                    if savedKey != nil {
                        Button(role: .destructive) {
                            KeychainHelper.deleteAPIKey()
                            savedKey = nil
                        } label: {
                            Label("Remove API Key", systemImage: "trash")
                        }
                    }
                }

                Section("Engine") {
                    LabeledContent("Model", value: "claude-sonnet-4-5")
                    LabeledContent("Max tokens", value: "8192")
                    LabeledContent("Skills", value: "10")
                    LabeledContent("Parser", value: "4-layer fallback")
                }

                Section("About") {
                    LabeledContent("App", value: "OpsMind — AI SRE Copilot")
                    LabeledContent("Platform", value: "PerfAgent v2")
                    Link(destination: URL(string: "https://sri-m-tipparaju-cloud.vercel.app")!) {
                        Label("Portfolio", systemImage: "globe")
                    }
                    Link(destination: URL(string: "https://github.com/srimtipparaju-ux/perfagent")!) {
                        Label("GitHub — perfagent", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                }
            }
            .navigationTitle("Settings")
            .alert("API key saved", isPresented: $showSavedToast) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private func masked(_ key: String) -> String {
        guard key.count > 10 else { return "••••" }
        return key.prefix(7) + "…" + key.suffix(4)
    }
}

#Preview {
    SettingsView()
}
