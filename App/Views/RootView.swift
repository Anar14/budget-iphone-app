import SwiftUI
import SwiftData
import PhotosUI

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
    @State private var reportsMonth: Date?
    @State private var addKind: EntryKind?
    @State private var summaryMonth: Date?
    @State private var pickedPhoto: PhotosPickerItem?
    private var inbox: BankImportInbox { .shared }

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { HomeView() }
                .tabItem { Label(L.t("tab.home"), systemImage: "house") }
                .tag(AppTab.home)
            NavigationStack { SubscriptionsView() }
                .tabItem { Label(L.t("tab.subscriptions"), systemImage: "arrow.triangle.2.circlepath") }
                .tag(AppTab.subscriptions)
            NavigationStack { ReportsView(jump: $reportsMonth) }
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
            if !undo.hidesAddButton {
                AddButton(onScreenshot: { inbox.pickingScreenshot = true }) { addKind = $0 }
                    .padding(.trailing, 16)
                    .padding(.bottom, 64)
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = undo.toast {
                ToastBar(toast: toast) { undo.performUndo() }
                    .padding(.bottom, 130)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: undo.toast?.id)
        .sheet(item: $addKind) { k in
            QuickAddView(initialKind: k)
                .presentationDragIndicator(.visible)
        }
        .sheet(item: Binding(get: { summaryMonth.map(MonthRef.init) }, set: { summaryMonth = $0?.start })) { m in
            MonthlySummaryView(monthStart: m.start) { start in
                summaryMonth = nil
                reportsMonth = start
                tab = .reports
            }
        }
        // A Birbank screenshot from the photo picker or the Shortcuts action. Not over the Face ID lock.
        .sheet(item: Binding(get: { lock.isLocked ? nil : inbox.pending }, set: { inbox.pending = $0 })) { request in
            BankImportView(request: request)
                .presentationDragIndicator(.visible)
        }
        .photosPicker(isPresented: Binding(get: { inbox.pickingScreenshot }, set: { inbox.pickingScreenshot = $0 }),
                      selection: $pickedPhoto, matching: .images)
        .onChange(of: pickedPhoto) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    inbox.pending = BankImportInbox.Request(imageData: data)
                }
                pickedPhoto = nil
            }
        }
        .environment(\.openMonthlySummary, OpenMonthlySummary { summaryMonth = $0 })
        .onOpenURL { url in
            // qepikqurus://add from the Home Screen widget.
            if url.host == "add" { addKind = .expense }
        }
        .task {
            EntryService.repairFakeCurrencies(context)
            EntryService.repairDoubledMerchants(context)
            showSummaryIfDue()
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
                WidgetSnapshot.refresh(context, settings: settings)
                CloudSync.shared.appWentToBackground()
            case .active:
                NotificationService.rescheduleSubscriptions(context)
                NotificationService.scheduleMonthlySummary(settings)
                WidgetSnapshot.refresh(context, settings: settings)
                CloudSync.shared.appBecameActive()
                showSummaryIfDue()
            default:
                break
            }
        }
    }

    /// On the 1st, the first time the app opens, show last month's summary once.
    private func showSummaryIfDue() {
        // Not with sample data: screenshots and tests start on Home (the Home card still offers it).
        guard settings.onboardingDone, summaryMonth == nil, !DemoData.isOn,
              let month = MonthlySummary.dueMonth(context, settings: settings) else { return }
        settings.lastSummaryShown = month
        summaryMonth = month
    }
}

private struct MonthRef: Identifiable {
    let start: Date
    var id: Date { start }
}

/// Lets the Home card open the monthly summary sheet that RootView owns.
struct OpenMonthlySummary {
    var action: (Date) -> Void = { _ in }
    func callAsFunction(_ month: Date) { action(month) }
}

private struct OpenMonthlySummaryKey: EnvironmentKey {
    static let defaultValue = OpenMonthlySummary()
}

extension EnvironmentValues {
    var openMonthlySummary: OpenMonthlySummary {
        get { self[OpenMonthlySummaryKey.self] }
        set { self[OpenMonthlySummaryKey.self] = newValue }
    }
}

/// The big "+ Add" button that is always one tap away. Touch and hold to pick income or a transfer.
struct AddButton: View {
    var onScreenshot: () -> Void = {}
    let action: (EntryKind) -> Void

    var body: some View {
        Button { action(.expense) } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus").font(.title3.weight(.bold))
                Text(L.t("common.add")).font(.headline)
            }
            .padding(.leading, 16)
            .padding(.trailing, 22)
            .frame(minHeight: 54)
            .foregroundStyle(.white)
            .background(Color.brandFill, in: Capsule())
            .shadow(color: Color.brandFill.opacity(0.35), radius: 10, y: 6)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button { action(.expense) } label: { Label(L.t("kind.expense"), systemImage: "minus.circle") }
            Button { action(.income) } label: { Label(L.t("kind.income"), systemImage: "plus.circle") }
            Button { action(.transfer) } label: { Label(L.t("kind.transfer"), systemImage: "arrow.left.arrow.right") }
            Button(action: onScreenshot) { Label(L.t("bank.fromScreenshot"), systemImage: "text.viewfinder") }
        }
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
