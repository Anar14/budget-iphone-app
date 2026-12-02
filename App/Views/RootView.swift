import SwiftUI
import SwiftData

enum AppTab: Hashable {
    case home, subscriptions, reports, plan, settings
}

struct RootView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(UndoCenter.self) private var undo
    @Environment(AppLock.self) private var lock
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context

    @State private var tab: AppTab = .home
    @State private var showAdd = false

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { HomeView() }
                .tabItem { Label(L.t("tab.home"), systemImage: "house") }
                .tag(AppTab.home)
            NavigationStack { SubscriptionsView() }
                .tabItem { Label(L.t("tab.subscriptions"), systemImage: "arrow.triangle.2.circlepath") }
                .tag(AppTab.subscriptions)
            NavigationStack { ReportsView() }
                .tabItem { Label(L.t("tab.reports"), systemImage: "chart.bar") }
                .tag(AppTab.reports)
            NavigationStack { PlanView() }
                .tabItem { Label(L.t("tab.plan"), systemImage: "target") }
                .tag(AppTab.plan)
            NavigationStack { SettingsView() }
                .tabItem { Label(L.t("tab.settings"), systemImage: "slider.horizontal.3") }
                .tag(AppTab.settings)
        }
        .overlay(alignment: .bottomTrailing) {
            AddButton { showAdd = true }
                .padding(.trailing, 16)
                .padding(.bottom, 64)
        }
        .overlay(alignment: .bottom) {
            if let toast = undo.toast {
                ToastBar(toast: toast) { undo.performUndo() }
                    .padding(.bottom, 130)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: undo.toast?.id)
        .sheet(isPresented: $showAdd) {
            QuickAddView()
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: Binding(get: { !settings.onboardingDone }, set: { _ in })) {
            OnboardingView()
        }
        .overlay {
            if lock.isLocked {
                LockScreen()
            }
        }
        .onAppear { CloudSync.shared.appBecameActive() }
        // Messages from Google sign-in and sync ("Signed in", "Could not sign in" …).
        .onChange(of: CloudSync.shared.message) { _, text in
            guard let text else { return }
            undo.show(text)
            CloudSync.shared.message = nil
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                lock.lockIfNeeded(settings)
                CloudSync.shared.appWentToBackground()
            case .active:
                NotificationService.rescheduleSubscriptions(context)
                CloudSync.shared.appBecameActive()
            default:
                break
            }
        }
    }
}

/// The big "+ Add" button that is always one tap away.
struct AddButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "plus").font(.title3.weight(.bold))
                Text(L.t("common.add")).font(.headline)
            }
            .padding(.leading, 16)
            .padding(.trailing, 22)
            .frame(minHeight: 56)
            .foregroundStyle(.white)
            .background(Color.brandFill, in: Capsule())
            .shadow(color: Color.brandFill.opacity(0.35), radius: 10, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.t("a11y.addEntry"))
    }
}

struct LockScreen: View {
    @Environment(AppLock.self) private var lock

    var body: some View {
        ZStack {
            Color.screen.ignoresSafeArea()
            VStack(spacing: 20) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(Color.brand)
                    .accessibilityHidden(true)
                Text(L.t("lock.title")).font(.title2.bold())
                Button(L.t("lock.unlock")) {
                    Task { await lock.unlock() }
                }
                .buttonStyle(PrimaryButtonStyle(wide: false))
                if let err = lock.lastError {
                    Text(err).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal)
                }
            }
        }
        .task { await lock.unlock() }
    }
}
