import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var store: BudsStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirmForget = false
    @State private var notificationsBlocked = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Low battery alerts", isOn: Binding(get: { store.alertsOn }, set: setAlerts))
                    if store.alertsOn {
                        Picker("Alert at", selection: Binding(
                            get: { store.alertThreshold },
                            set: { store.setAlerts(on: true, threshold: $0) })) {
                            ForEach(BudsStore.thresholds, id: \.self) { Text("\($0)%").tag($0) }
                        }
                    }
                    if notificationsBlocked {
                        Button("Allow notifications in Settings", action: openAppSettings)
                    }
                } footer: {
                    Text("Alerts can arrive in the background while the earbuds are connected to this iPhone. Closing the app from the app switcher stops them until you open it again.")
                }
                Section {
                    if let frame = store.lastFrame {
                        Text(frame).font(.caption.monospaced()).textSelection(.enabled)
                        Button("Copy signal data") { UIPasteboard.general.string = frame }
                    } else {
                        Text("No broadcast received since the app opened.").foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Diagnostics")
                } footer: {
                    Text("The last raw broadcast from your earbuds.")
                }
                Section {
                    Button("Forget earbuds", role: .destructive) { confirmForget = true }
                }
                Section {
                    LabeledContent("Version", value: version)
                    Link("Based on Buds Battery by ZASAonSK (MIT)",
                         destination: URL(string: "https://github.com/ZASAonSK/BudsBattery")!)
                } header: {
                    Text("About")
                } footer: {
                    Text("Unofficial app, not affiliated with Samsung. Nothing is sent from your iPhone.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Forget \(store.deviceName)?", isPresented: $confirmForget, titleVisibility: .visible) {
                Button("Forget earbuds", role: .destructive) {
                    store.forget()
                    dismiss()
                }
            } message: {
                Text("This also deletes the battery history on this iPhone.")
            }
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }

    private func setAlerts(_ on: Bool) {
        guard on else {
            store.setAlerts(on: false, threshold: store.alertThreshold)
            return
        }
        Notifier.shared.requestPermission { granted in
            notificationsBlocked = !granted
            store.setAlerts(on: granted, threshold: store.alertThreshold)
        }
    }
}
