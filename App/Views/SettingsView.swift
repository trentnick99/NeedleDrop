import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var context
    @State private var draftKey = ""
    @State private var editingKey = false
    @State private var confirmClear = false

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section {
                    if settings.hasAPIKey && !editingKey {
                        LabeledContent("API key", value: masked(settings.apiKey))
                        Button("Change key") {
                            draftKey = ""
                            editingKey = true
                        }
                        Button("Remove key", role: .destructive) { settings.apiKey = "" }
                    } else {
                        SecureField("sk-ant-…", text: $draftKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Save key") {
                            settings.apiKey = draftKey.trimmingCharacters(in: .whitespacesAndNewlines)
                            draftKey = ""
                            editingKey = false
                        }
                        .disabled(draftKey.trimmingCharacters(in: .whitespacesAndNewlines).count < 20)
                        if editingKey {
                            Button("Cancel") { editingKey = false }
                        }
                    }
                    Link("Get a key at console.anthropic.com", destination: URL(string: "https://console.anthropic.com/settings/keys")!)
                } header: {
                    Text("Claude API key")
                } footer: {
                    Text("Used only to search for scenes. It's stored in this iPhone's Keychain and sent only to api.anthropic.com. The Claude API is billed separately from a Claude subscription.")
                }

                Section {
                    Picker("Model", selection: $settings.model) {
                        ForEach(ClaudeModel.allCases) { model in
                            Text(model.name).tag(model)
                        }
                    }
                } header: {
                    Text("Search quality")
                } footer: {
                    Text("\(settings.model.costNote) Each lookup runs a few web searches (1¢ each) plus the model's reading.")
                }

                Section {
                    Button("Clear history", role: .destructive) { confirmClear = true }
                } footer: {
                    Text("Saved results reopen for free; clearing them means searching again.")
                }

                Section("About") {
                    LabeledContent("Version", value: Self.version)
                    Text("Song recognition by ShazamKit. Previews from Apple Music. Scene research by Claude with web search — check the sources, since scene details can be wrong.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .confirmationDialog("Clear all history?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Clear history", role: .destructive) {
                    try? context.delete(model: LookupRecord.self)
                }
            }
        }
    }

    private func masked(_ key: String) -> String {
        guard key.count > 10 else { return "••••" }
        return String(key.prefix(7)) + "…" + String(key.suffix(4))
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}
