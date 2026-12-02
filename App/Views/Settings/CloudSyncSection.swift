import SwiftUI

/// Settings → Sync with Google: sign in, see when it last synced, sync now, sign out.
struct CloudSyncSection: View {
    @State private var cloud = CloudSync.shared
    @State private var askSignOut = false
    @State private var signingIn = false

    var body: some View {
        Section {
            if let account = cloud.account {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.t("cloud.signedInAs", account.email.isEmpty ? account.name : account.email))
                    Text(statusLine).font(.footnote).foregroundStyle(.secondary)
                }
                .frame(minHeight: 48)
                .accessibilityElement(children: .combine)
                Button {
                    Task { await cloud.sync(manual: true) }
                } label: {
                    Label(L.t("cloud.syncNow"), systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(cloud.status == .busy)
                .frame(minHeight: 44)
                Button(L.t("cloud.signOut"), role: .destructive) { askSignOut = true }
                    .frame(minHeight: 44)
                    .confirmationDialog(L.t("cloud.signOutAsk"), isPresented: $askSignOut, titleVisibility: .visible) {
                        Button(L.t("cloud.signOut"), role: .destructive) { cloud.signOut() }
                        Button(L.t("common.cancel"), role: .cancel) {}
                    }
            } else {
                Text(L.t("cloud.hint")).font(.footnote).foregroundStyle(.secondary)
                Button {
                    signingIn = true
                    Task { await cloud.signIn(); signingIn = false }
                } label: {
                    Label(L.t("cloud.signIn"), systemImage: "person.crop.circle.badge.checkmark")
                }
                .disabled(signingIn)
                .frame(minHeight: 44)
            }
        } header: {
            Text(L.t("cloud.title"))
        }
    }

    private var statusLine: String {
        switch cloud.status {
        case .busy: return L.t("cloud.syncing")
        case .offline: return L.t("cloud.offline")
        case .failed(let m): return L.t("cloud.failed", m)
        default:
            guard let d = cloud.lastSync else { return "" }
            return L.t("cloud.syncedAt", d.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(L.locale)))
        }
    }
}

/// On the first screen of setup: bring the data from another device instead of starting empty.
struct CloudSignInOnboardingButton: View {
    @State private var cloud = CloudSync.shared
    @State private var signingIn = false

    var body: some View {
        if CloudConfig.isOn && cloud.account == nil {
            VStack(alignment: .leading, spacing: 6) {
                Text(L.t("cloud.onbHint")).font(.footnote).foregroundStyle(.secondary)
                Button {
                    signingIn = true
                    Task { await cloud.signIn(); signingIn = false }
                } label: {
                    Label(L.t("cloud.signIn"), systemImage: "person.crop.circle.badge.checkmark")
                }
                .buttonStyle(SecondaryButtonStyle(wide: true))
                .disabled(signingIn)
            }
            .padding(.top, 8)
        }
    }
}
