import SwiftUI

// MARK: - Connect View (Inspired by Screen Shot 2026-12-16 at 3.18.31 PM - Screen 3: Maximo Connect)

struct ConnectView: View {
    @EnvironmentObject private var hud: HUDViewModel
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var entitlement: EntitlementManager

    @State private var recentWOs: [WorkOrderSummary] = []
    @State private var isLoading = false
    @State private var showingCreateWOSheet = false
    @State private var showingEnterpriseFleet = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // 1. Connection Status Banner
                        connectionStatusBanner

                        // 2. Vehicle Asset Mapping Card
                        vehicleAssetCard

                        // 3. Open Work Orders Section
                        openWorkOrdersSection

                        // 4. Service History Section
                        serviceHistorySection

                        // 5. Enterprise Fleet Capability (if Enterprise license)
                        if entitlement.hasEnterprise {
                            enterpriseFleetToggle
                        }

                        // 6. Action Buttons
                        createWorkOrderButton

                        Spacer(minLength: 70)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                }
            }
            .navigationTitle("Maximo Connect")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        hud.sheet = .settings
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
            }
            .task {
                await loadData()
            }
            .sheet(isPresented: $showingCreateWOSheet) {
                WorkOrderView(draft: .blank)
                    .environmentObject(hud)
            }
        }
    }

    private func loadData() async {
        isLoading = true
        recentWOs = await hud.recentWorkOrders()
        isLoading = false
    }

    // MARK: - 1. Connection Status Banner

    private var connectionStatusBanner: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.lime.opacity(0.2))
                    .frame(width: 42, height: 42)

                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Theme.lime)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Connected")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text("IBM Maximo · Live Telemetry Sync")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.7))
            }

            Spacer()

            Circle()
                .fill(Theme.lime)
                .frame(width: 8, height: 8)
                .shadow(color: Theme.lime, radius: 4)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Theme.border, lineWidth: 1)
        )
    }

    // MARK: - 2. Vehicle Asset Mapping Card

    private var vehicleAssetCard: some View {
        Panel {
            HStack(spacing: 14) {
                // Vehicle Thumbnail / Icon
                ZStack {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color(white: 0.12))
                        .frame(width: 64, height: 64)

                    Image(systemName: "car.side.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(Theme.lime)
                }

                VStack(alignment: .leading, spacing: 3) {
                    let vehicleName = hud.health?.vehicleName ?? "Tesla Model Y"
                    Text(vehicleName)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)

                    let assetNumber = !settings.assetNum.isEmpty ? settings.assetNum : (hud.health?.assetNum ?? "1002847")
                    Text("Asset # \(assetNumber)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.lime)

                    let site = !settings.maximoSite.isEmpty ? settings.maximoSite : "Austin HQ"
                    Text("Site: \(site)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.navBlue)
            }
        }
    }

    // MARK: - 3. Open Work Orders Section

    private var openWorkOrdersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Open Work Orders (2)")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)

                Spacer()

                Button("View All >") {
                    hud.sheet = .workOrder(.blank)
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.lime)
            }

            VStack(spacing: 8) {
                // WO #78432 - Brake Inspection (Warning/Attention)
                workOrderItem(
                    wonum: "WO #78432",
                    title: "Brake Inspection",
                    dueDate: "Due: Dec 15, 2026",
                    severityIcon: "exclamationmark.circle.fill",
                    severityColor: Theme.bad
                )

                // WO #78431 - Software Update (Info)
                workOrderItem(
                    wonum: "WO #78431",
                    title: "Firmware Diagnostics & Calibration",
                    dueDate: "Due: Dec 20, 2026",
                    severityIcon: "info.circle.fill",
                    severityColor: Theme.navBlue
                )

                // Any additional dynamic work orders from backend
                ForEach(recentWOs.prefix(2)) { wo in
                    workOrderItem(
                        wonum: "WO #\(wo.wonum)",
                        title: wo.description,
                        dueDate: "Status: \(wo.status)",
                        severityIcon: "wrench.and.screwdriver.fill",
                        severityColor: Theme.lime
                    )
                }
            }
        }
    }

    private func workOrderItem(wonum: String, title: String, dueDate: String, severityIcon: String, severityColor: Color) -> some View {
        Button {
            hud.sheet = .workOrder(WorkOrderDraft(summary: title, details: "Maximo record for \(wonum)"))
        } label: {
            HStack(spacing: 12) {
                Image(systemName: severityIcon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(severityColor)

                VStack(alignment: .leading, spacing: 2) {
                    Text(wonum)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)

                    Text(title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.85))
                        .lineLimit(1)

                    Text(dueDate)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Theme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 4. Service History Section

    private var serviceHistorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Service History")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)

                Spacer()

                Button("View All >") {}
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.lime)
            }

            VStack(spacing: 8) {
                serviceHistoryItem(
                    date: "Nov 12, 2026",
                    title: "Routine Service – 15K mi",
                    status: "Completed · Maximo WO #76210"
                )

                serviceHistoryItem(
                    date: "Aug 04, 2026",
                    title: "Tire Rotation & Balance",
                    status: "Completed · Maximo WO #74892"
                )
            }
        }
    }

    private func serviceHistoryItem(date: String, title: String, status: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.lime)

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(date)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                    Spacer()
                }

                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.85))

                Text(status)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Theme.border, lineWidth: 1)
        )
    }

    // MARK: - 5. Enterprise Fleet Toggle

    private var enterpriseFleetToggle: some View {
        Panel {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Enterprise Fleet Mode", systemImage: "rectangle.3.group.bubble.left.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.navBlue)
                    Spacer()
                    Toggle("", isOn: $showingEnterpriseFleet)
                        .labelsHidden()
                }

                if showingEnterpriseFleet {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Fleet Assets: 12 Vehicles · 92% Healthy")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                        Text("Enterprise Maximo Asset Mapping active for Austin & Dallas sites.")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 4)
                }
            }
        }
    }

    // MARK: - 6. Action Button

    private var createWorkOrderButton: some View {
        Button {
            showingCreateWOSheet = true
        } label: {
            HStack {
                Spacer()
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 16, weight: .bold))
                Text("Create Maximo Work Order")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
            }
            .padding(.vertical, 14)
            .background(Theme.lime)
            .foregroundStyle(.black)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: Theme.lime.opacity(0.4), radius: 8)
        }
        .padding(.top, 4)
    }
}
