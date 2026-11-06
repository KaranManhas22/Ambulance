import SwiftUI

private struct AdminCount: Decodable, Identifiable {
    let id: String
    let count: Int
    enum CodingKeys: String, CodingKey { case id = "_id", count }
}

private struct AdminFareTotals: Decodable {
    let grossFarePaise: Int?
    let patientPayablePaise: Int?
    let subsidyPaise: Int?
}

private struct AdminAnalytics: Decodable {
    let bookingStatuses: [AdminCount]
    let fareTotals: AdminFareTotals
    let driverStatuses: [AdminCount]
}

private struct AdminDistanceBand: Codable, Identifiable {
    var id: Double { upToKm }
    let upToKm: Double
    let perKmFarePaise: Int
}

private struct AdminFacilityMaximum: Codable, Identifiable {
    var id: String { facilityCode }
    let facilityCode: String
    let displayName: String
    let maximumPaise: Int
    let chargeWhen: String
    let reservationChargePaise: Int
}

private struct AdminPricingPolicy: Decodable, Identifiable {
    let id: String
    let region: String
    let state: String
    let ambulanceCategory: String
    let baseFarePaise: Int
    let perKmFarePaise: Int
    let includedKm: Double
    let distanceBands: [AdminDistanceBand]
    let maximumPatientFarePaise: Int
    let facilityMaximums: [AdminFacilityMaximum]
    let capSettlementRule: String
    let subsidyProgramCode: String
    let policyVersion: Int
    let active: Bool

    enum CodingKeys: String, CodingKey {
        case id = "_id", region, state, ambulanceCategory, baseFarePaise, perKmFarePaise
        case includedKm, distanceBands, maximumPatientFarePaise, facilityMaximums
        case capSettlementRule, subsidyProgramCode, policyVersion, active
    }
}

private struct AdminDriver: Decodable, Identifiable {
    let id: String
    let fullName: String
    let email: String
    let operatorName: String?
    let providerType: String?
    let category: String
    let verificationStatus: String?
    let isOnline: Bool
    let availableFacilities: [DriverAvailableFacility]?

    enum CodingKeys: String, CodingKey {
        case id = "_id", fullName, email, operatorName, providerType, category
        case verificationStatus, isOnline, availableFacilities
    }
}

private struct AdminRateCardDriver: Decodable {
    let id: String
    let fullName: String
    let operatorName: String?
    enum CodingKeys: String, CodingKey { case id = "_id", fullName, operatorName }
}

private struct AdminRate: Decodable, Identifiable {
    var id: String { facilityCode }
    let facilityCode: String
    let proposedRatePaise: Int
}

private struct AdminRateCard: Decodable, Identifiable {
    let id: String
    let driverId: AdminRateCardDriver
    let ambulanceCategory: String
    let facilityRates: [AdminRate]
    enum CodingKeys: String, CodingKey { case id = "_id", driverId, ambulanceCategory, facilityRates }
}

private struct AdminDisputePatient: Decodable { let fullName: String? }
private struct AdminDispute: Decodable, Identifiable {
    let id: String
    let patientId: AdminDisputePatient
    let reasonCode: String
    let details: String
    let status: String
    enum CodingKeys: String, CodingKey { case id = "_id", patientId, reasonCode, details, status }
}

private struct AdminAvailabilityResponse: Decodable { let isOnline: Bool }
private struct AdminRateMutationResponse: Decodable { let status: String }
private struct AdminDisputeMutationResponse: Decodable { let status: String }

private struct AdminAccount: Decodable {
    let fullName: String
    let email: String
}

struct AdminHomeScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingLogoutAlert = false
    @State private var account: AdminAccount?
    @State private var accessError: String?
    @State private var isCheckingAccess = true

    var body: some View {
        Group {
            if isCheckingAccess {
                AppLoadingView(title: "Checking administrator access")
            } else if account != nil {
                TabView {
                    AdminOverviewView().tabItem { Label("Overview", systemImage: "chart.bar.fill") }
                    AdminPricingView().tabItem { Label("Pricing", systemImage: "indianrupeesign.circle.fill") }
                    AdminVerificationView().tabItem { Label("Providers", systemImage: "checkmark.seal.fill") }
                    AdminDisputesView().tabItem { Label("Disputes", systemImage: "exclamationmark.bubble.fill") }
                }
            } else {
                AppRetryView(title: "Administrator access unavailable", message: accessError ?? "Please sign in again.") {
                    Task { await verifyAccess() }
                }
                .padding(24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppPageBackground())
        .tint(AppTheme.accent)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Label("RESQ Admin", systemImage: "waveform.path.ecg").font(.headline)
                    if let account {
                        Text("\(account.fullName) · \(account.email)")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer()
                Button("Log out", systemImage: "rectangle.portrait.and.arrow.right") { showingLogoutAlert = true }
                    .font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 18).padding(.vertical, 10).background(.bar)
        }
        .alert("Log out?", isPresented: $showingLogoutAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Log out", role: .destructive) { AuthManager.shared.signOut() }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await verifyAccess() }
        }
    }

    @MainActor
    private func verifyAccess() async {
        isCheckingAccess = true
        accessError = nil
        defer { isCheckingAccess = false }
        do {
            let verified: AdminAccount = try await NetworkManager.shared.request(path: "/admin/me")
            guard !Task.isCancelled else { return }
            account = verified
        } catch {
            account = nil
            if !Task.isCancelled { accessError = error.localizedDescription }
        }
    }
}

private struct AdminOverviewView: View {
    @State private var analytics: AdminAnalytics?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                if let analytics {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Live operations").font(.largeTitle.bold())
                        countGrid(analytics.bookingStatuses, title: "Bookings")
                        countGrid(analytics.driverStatuses, title: "Provider verification")
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Finalized fares").font(.headline)
                            adminMoneyRow("Gross fares", analytics.fareTotals.grossFarePaise ?? 0)
                            adminMoneyRow("Patient payable", analytics.fareTotals.patientPayablePaise ?? 0)
                            adminMoneyRow("Verified subsidy", analytics.fareTotals.subsidyPaise ?? 0)
                        }.appCard()
                    }.padding(20)
                } else if let error {
                    AppRetryView(title: "Analytics unavailable", message: error) { Task { await load() } }.padding(.top, 80)
                } else {
                    AppLoadingView(title: "Loading operations").padding(.top, 100)
                }
            }
            .background(AppPageBackground()).task { await load() }.refreshable { await load() }
        }
    }

    private func countGrid(_ counts: [AdminCount], title: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140))], spacing: 10) {
                ForEach(counts) { item in
                    VStack(alignment: .leading) {
                        Text("\(item.count)").font(.title.bold())
                        Text(item.id.replacingOccurrences(of: "_", with: " ").capitalized)
                            .font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading).appCard()
                }
            }
        }
    }

    private func load() async {
        do {
            let value: AdminAnalytics = try await NetworkManager.shared.request(path: "/admin/analytics")
            await MainActor.run { analytics = value; error = nil }
        } catch { await MainActor.run { self.error = error.localizedDescription } }
    }
}

private struct AdminPricingView: View {
    @State private var policies: [AdminPricingPolicy] = []
    @State private var editingPolicy: AdminPricingPolicy?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                ForEach(policies.filter(\.active)) { policy in
                    Button { editingPolicy = policy } label: {
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Text(policy.ambulanceCategory).font(.headline).foregroundStyle(.primary)
                                Spacer(); Text("v\(policy.policyVersion)").font(.caption.bold())
                            }
                            Text("\(policy.region), \(policy.state) · includes \(policy.includedKm.formatted()) km")
                                .font(.caption).foregroundStyle(.secondary)
                            HStack {
                                Text("Base \(adminPaise(policy.baseFarePaise))")
                                Spacer(); Text("Cap \(adminPaise(policy.maximumPatientFarePaise))")
                            }.font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.accentText)
                        }.padding(.vertical, 5)
                    }
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Regional pricing")
            .task { await load() }.refreshable { await load() }
            .sheet(item: $editingPolicy) { policy in AdminPolicyEditor(policy: policy) { await load() } }
        }
    }

    private func load() async {
        do {
            let value: [AdminPricingPolicy] = try await NetworkManager.shared.request(path: "/admin/pricing-policies")
            await MainActor.run { policies = value; error = nil }
        } catch { await MainActor.run { self.error = error.localizedDescription } }
    }
}

private struct AdminPolicyEditor: View {
    let policy: AdminPricingPolicy
    let onSaved: () async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var baseFare: String
    @State private var perKmFare: String
    @State private var includedKm: String
    @State private var maximumFare: String
    @State private var bandLimit: String
    @State private var capRule: String
    @State private var subsidyCode: String
    @State private var facilityRates: [String: String]
    @State private var isSaving = false
    @State private var error: String?

    init(policy: AdminPricingPolicy, onSaved: @escaping () async -> Void) {
        self.policy = policy; self.onSaved = onSaved
        _baseFare = State(initialValue: String(policy.baseFarePaise / 100))
        _perKmFare = State(initialValue: String(policy.perKmFarePaise / 100))
        _includedKm = State(initialValue: String(policy.includedKm))
        _maximumFare = State(initialValue: String(policy.maximumPatientFarePaise / 100))
        _bandLimit = State(initialValue: String(policy.distanceBands.first?.upToKm ?? 15))
        _capRule = State(initialValue: policy.capSettlementRule)
        _subsidyCode = State(initialValue: policy.subsidyProgramCode)
        _facilityRates = State(initialValue: Dictionary(uniqueKeysWithValues: policy.facilityMaximums.map { ($0.facilityCode, String($0.maximumPaise / 100)) }))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("\(policy.ambulanceCategory) · next policy version") {
                    TextField("Base fare ₹", text: $baseFare).keyboardType(.numberPad)
                    TextField("Per kilometre ₹", text: $perKmFare).keyboardType(.numberPad)
                    TextField("Included kilometres", text: $includedKm).keyboardType(.decimalPad)
                    TextField("First distance-band limit", text: $bandLimit).keyboardType(.decimalPad)
                    TextField("Maximum patient fare ₹", text: $maximumFare).keyboardType(.numberPad)
                }
                Section("Cap settlement and assistance") {
                    Picker("Rule", selection: $capRule) {
                        Text("Provider accepts cap").tag("provider_accepts_cap")
                        Text("Verified subsidy").tag("verified_subsidy")
                        Text("Do not offer").tag("do_not_offer")
                    }
                    TextField("Subsidy program code", text: $subsidyCode)
                }
                Section("Facility maximums") {
                    ForEach(policy.facilityMaximums) { facility in
                        TextField("\(facility.displayName) ₹", text: Binding(
                            get: { facilityRates[facility.facilityCode] ?? "" },
                            set: { facilityRates[facility.facilityCode] = $0.filter(\.isNumber) }
                        )).keyboardType(.numberPad)
                    }
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Edit pricing policy").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(isSaving ? "Saving…" : "Publish") { save() }.disabled(isSaving) }
            }
        }
    }

    private func save() {
        isSaving = true
        Task {
            do {
                let facilities: [[String: Any]] = policy.facilityMaximums.map { facility in
                    ["facilityCode": facility.facilityCode, "displayName": facility.displayName,
                     "maximumPaise": (Int(facilityRates[facility.facilityCode] ?? "") ?? 0) * 100,
                     "chargeWhen": facility.chargeWhen, "reservationChargePaise": facility.reservationChargePaise]
                }
                let body: [String: Any] = [
                    "baseFarePaise": (Int(baseFare) ?? 0) * 100,
                    "perKmFarePaise": (Int(perKmFare) ?? 0) * 100,
                    "includedKm": Double(includedKm) ?? 0,
                    "maximumPatientFarePaise": (Int(maximumFare) ?? 0) * 100,
                    "distanceBands": [["upToKm": Double(bandLimit) ?? 0, "perKmFarePaise": (Int(perKmFare) ?? 0) * 100]],
                    "facilityMaximums": facilities, "capSettlementRule": capRule, "subsidyProgramCode": subsidyCode
                ]
                let data = try JSONSerialization.data(withJSONObject: body)
                let _: AdminPricingPolicy = try await NetworkManager.shared.request(path: "/admin/pricing-policies/\(policy.id)", method: "PUT", body: data)
                await onSaved(); await MainActor.run { isSaving = false; dismiss() }
            } catch { await MainActor.run { isSaving = false; self.error = error.localizedDescription } }
        }
    }
}

private struct AdminVerificationView: View {
    @State private var drivers: [AdminDriver] = []
    @State private var rateCards: [AdminRateCard] = []
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                Section("Provider verification") {
                    ForEach(drivers) { driver in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(driver.fullName).font(.headline)
                                    Text(driver.operatorName ?? driver.email).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text((driver.verificationStatus ?? "pending_verification").replacingOccurrences(of: "_", with: " ").capitalized)
                                    .font(.caption.bold()).foregroundStyle(AppTheme.accentText)
                            }
                            Text("\(driver.providerType ?? "provider") · \(driver.category) · \(driver.availableFacilities?.count ?? 0) submitted facilities")
                                .font(.caption).foregroundStyle(.secondary)
                            HStack {
                                Button("Approve") { updateDriver(driver, status: "approved") }.buttonStyle(.borderedProminent)
                                Button("Suspend", role: .destructive) { updateDriver(driver, status: "suspended") }.buttonStyle(.bordered)
                                Spacer()
                                Toggle("Online", isOn: Binding(get: { driver.isOnline }, set: { setAvailability(driver, $0) }))
                                    .labelsHidden().disabled(driver.verificationStatus != "approved")
                            }
                        }.padding(.vertical, 5)
                    }
                }
                Section("Pending rate cards") {
                    ForEach(rateCards) { card in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(card.driverId.operatorName ?? card.driverId.fullName).font(.headline)
                            Text("\(card.ambulanceCategory) · \(card.facilityRates.count) facility rates").font(.caption).foregroundStyle(.secondary)
                            HStack {
                                Button("Approve") { reviewRateCard(card, approve: true) }.buttonStyle(.borderedProminent)
                                Button("Reject", role: .destructive) { reviewRateCard(card, approve: false) }.buttonStyle(.bordered)
                            }
                        }.padding(.vertical, 5)
                    }
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Verified providers").task { await load() }.refreshable { await load() }
        }
    }

    private func load() async {
        do {
            async let driverRequest: [AdminDriver] = NetworkManager.shared.request(path: "/admin/drivers")
            async let rateRequest: [AdminRateCard] = NetworkManager.shared.request(path: "/admin/rate-cards/pending")
            let values = try await (driverRequest, rateRequest)
            await MainActor.run { drivers = values.0; rateCards = values.1; error = nil }
        } catch { await MainActor.run { self.error = error.localizedDescription } }
    }

    private func updateDriver(_ driver: AdminDriver, status: String) {
        Task {
            do {
                let facilities = (driver.availableFacilities ?? []).map { ["facilityCode": $0.facilityCode, "verified": status == "approved"] as [String: Any] }
                let data = try JSONSerialization.data(withJSONObject: ["verificationStatus": status, "facilities": facilities])
                let _: AdminDriver = try await NetworkManager.shared.request(path: "/admin/drivers/\(driver.id)/verification", method: "PUT", body: data)
                await load()
            } catch { await MainActor.run { self.error = error.localizedDescription } }
        }
    }

    private func setAvailability(_ driver: AdminDriver, _ online: Bool) {
        Task {
            do {
                let data = try JSONSerialization.data(withJSONObject: ["isOnline": online])
                let _: AdminAvailabilityResponse = try await NetworkManager.shared.request(path: "/admin/drivers/\(driver.id)/availability", method: "PUT", body: data)
                await load()
            } catch { await MainActor.run { self.error = error.localizedDescription } }
        }
    }

    private func reviewRateCard(_ card: AdminRateCard, approve: Bool) {
        Task {
            do {
                let data = approve ? nil : try JSONSerialization.data(withJSONObject: ["reason": "Rates require revision by the provider."])
                let _: AdminRateMutationResponse = try await NetworkManager.shared.request(path: "/admin/rate-cards/\(card.id)/\(approve ? "approve" : "reject")", method: "PUT", body: data)
                await load()
            } catch { await MainActor.run { self.error = error.localizedDescription } }
        }
    }
}

private struct AdminDisputesView: View {
    @State private var disputes: [AdminDispute] = []
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                ForEach(disputes) { dispute in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(dispute.patientId.fullName ?? "Patient").font(.headline)
                        Text(dispute.reasonCode.replacingOccurrences(of: "_", with: " ").capitalized)
                            .font(.caption.bold()).foregroundStyle(AppTheme.accentText)
                        Text(dispute.details).font(.subheadline)
                        HStack {
                            Button("Resolve") { resolve(dispute, status: "resolved") }.buttonStyle(.borderedProminent)
                            Button("Reject", role: .destructive) { resolve(dispute, status: "rejected") }.buttonStyle(.bordered)
                        }
                    }.padding(.vertical, 6)
                }
                if disputes.isEmpty { Text("No open fare disputes").foregroundStyle(.secondary) }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Fare disputes").task { await load() }.refreshable { await load() }
        }
    }

    private func load() async {
        do {
            let value: [AdminDispute] = try await NetworkManager.shared.request(path: "/admin/fare-disputes?status=open")
            await MainActor.run { disputes = value; error = nil }
        } catch { await MainActor.run { self.error = error.localizedDescription } }
    }

    private func resolve(_ dispute: AdminDispute, status: String) {
        Task {
            do {
                let data = try JSONSerialization.data(withJSONObject: ["status": status, "resolution": "Reviewed by RESQ operations."])
                let _: AdminDisputeMutationResponse = try await NetworkManager.shared.request(path: "/admin/fare-disputes/\(dispute.id)/resolve", method: "PUT", body: data)
                await load()
            } catch { await MainActor.run { self.error = error.localizedDescription } }
        }
    }
}

private func adminPaise(_ paise: Int) -> String {
    (Double(paise) / 100).formatted(.currency(code: "INR").precision(.fractionLength(0)))
}

private func adminMoneyRow(_ title: String, _ paise: Int) -> some View {
    HStack { Text(title).foregroundStyle(.secondary); Spacer(); Text(adminPaise(paise)).fontWeight(.bold) }
}
