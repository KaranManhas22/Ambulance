import SwiftUI

private struct DriverRateFacility: Decodable, Identifiable {
    var id: String { facilityCode }
    let facilityCode: String
    let verified: Bool
    let platformMaximumPaise: Int
    let proposedRatePaise: Int
    let approvedRatePaise: Int?
    let status: String
    let rejectionReason: String

    var title: String {
        facilityCode.replacingOccurrences(of: "_", with: " ").capitalized
    }
}

private struct DriverRateCardResponse: Decodable {
    let status: String
    let submittedAt: Date?
    let rejectionReason: String
    let policyVersion: Int
    let verifiedFacilities: [DriverRateFacility]
}

private struct RateCardSubmissionResponse: Decodable {
    let id: String
    let status: String

    enum CodingKeys: String, CodingKey {
        case id = "_id", status
    }
}

struct DriverRateCardView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var card: DriverRateCardResponse?
    @State private var proposedRates: [String: String] = [:]
    @State private var isLoading = true
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var confirmationMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if isLoading {
                        AppLoadingView(title: "Loading verified facilities")
                            .frame(maxWidth: .infinity, minHeight: 280)
                    } else if let errorMessage, card == nil {
                        AppRetryView(title: "Couldn’t load your rate card", message: errorMessage) {
                            Task { await load() }
                        }
                    } else if let card {
                        statusCard(card)
                        if card.verifiedFacilities.isEmpty {
                            AppEmptyStateView(
                                icon: "checkmark.seal",
                                title: "No verified facilities yet",
                                message: "RESQ must verify your equipment before you can propose facility rates."
                            )
                        } else {
                            ForEach(card.verifiedFacilities) { facility in
                                facilityRow(facility)
                            }
                            Button(action: submit) {
                                HStack {
                                    if isSubmitting { ProgressView().tint(.white) }
                                    Text(isSubmitting ? "Submitting…" : "Submit rates for approval")
                                }
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                                .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: 14))
                            }
                            .disabled(isSubmitting || !ratesAreValid(card))
                        }
                    }
                }
                .padding(20)
            }
            .background(AppPageBackground())
            .navigationTitle("Provider rate card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .task { await load() }
        .alert("Rate card", isPresented: Binding(
            get: { confirmationMessage != nil || (errorMessage != nil && card != nil) },
            set: { if !$0 { confirmationMessage = nil; errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { confirmationMessage = nil; errorMessage = nil }
        } message: {
            Text(confirmationMessage ?? errorMessage ?? "")
        }
    }

    private func statusCard(_ card: DriverRateCardResponse) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(card.status.replacingOccurrences(of: "_", with: " ").capitalized, systemImage: "checkmark.seal.fill")
                .font(.headline)
                .foregroundStyle(card.status == "approved" ? AppTheme.successText : AppTheme.accentText)
            Text("Rates are checked against Jalandhar pricing policy v\(card.policyVersion). They cannot exceed the RESQ maximum.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if !card.rejectionReason.isEmpty {
                Text(card.rejectionReason).font(.footnote).foregroundStyle(.red)
            }
        }
        .appCard()
    }

    private func facilityRow(_ facility: DriverRateFacility) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(facility.title).font(.headline)
                    Label("Verified facility", systemImage: "checkmark.seal.fill")
                        .font(.caption).foregroundStyle(AppTheme.successText)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text("RESQ maximum").font(.caption).foregroundStyle(.secondary)
                    Text(formatPaise(facility.platformMaximumPaise)).font(.subheadline.weight(.bold))
                }
            }
            TextField("Your proposed price in rupees", text: Binding(
                get: { proposedRates[facility.facilityCode] ?? "" },
                set: { proposedRates[facility.facilityCode] = $0.filter(\.isNumber) }
            ))
            .appKeyboardType(.numberPad)
            .textFieldStyle(.roundedBorder)
            if let approved = facility.approvedRatePaise {
                Text("Approved: \(formatPaise(approved))")
                    .font(.caption.weight(.semibold)).foregroundStyle(AppTheme.successText)
            }
            if !facility.rejectionReason.isEmpty {
                Text(facility.rejectionReason).font(.caption).foregroundStyle(.red)
            }
        }
        .appCard()
    }

    private func ratesAreValid(_ card: DriverRateCardResponse) -> Bool {
        !card.verifiedFacilities.isEmpty && card.verifiedFacilities.allSatisfy { facility in
            guard let rupees = Int(proposedRates[facility.facilityCode] ?? "") else { return false }
            return rupees >= 0 && rupees * 100 <= facility.platformMaximumPaise
        }
    }

    private func load() async {
        isLoading = true
        do {
            let response: DriverRateCardResponse = try await NetworkManager.shared.request(path: "/driver/rate-card")
            await MainActor.run {
                card = response
                proposedRates = Dictionary(uniqueKeysWithValues: response.verifiedFacilities.map {
                    ($0.facilityCode, String(($0.approvedRatePaise ?? $0.proposedRatePaise) / 100))
                })
                isLoading = false
                errorMessage = nil
            }
        } catch {
            await MainActor.run { isLoading = false; errorMessage = error.localizedDescription }
        }
    }

    private func submit() {
        guard let card, ratesAreValid(card) else { return }
        isSubmitting = true
        Task {
            do {
                let facilityRates = card.verifiedFacilities.map { facility in
                    ["facilityCode": facility.facilityCode,
                     "proposedRatePaise": (Int(proposedRates[facility.facilityCode] ?? "") ?? 0) * 100] as [String: Any]
                }
                let body = try JSONSerialization.data(withJSONObject: ["facilityRates": facilityRates])
                let _: RateCardSubmissionResponse = try await NetworkManager.shared.request(
                    path: "/driver/rate-card", method: "PUT", body: body
                )
                await MainActor.run {
                    isSubmitting = false
                    confirmationMessage = "Your proposed rates were submitted for administrator approval."
                }
                await load()
            } catch {
                await MainActor.run { isSubmitting = false; errorMessage = error.localizedDescription }
            }
        }
    }

    private func formatPaise(_ paise: Int) -> String {
        (Double(paise) / 100).formatted(.currency(code: "INR").precision(.fractionLength(0)))
    }
}
