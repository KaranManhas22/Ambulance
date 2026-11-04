import SwiftUI

struct FinalInvoiceView: View {
    let bookingId: String
    @State private var response: InvoiceResponse?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showingDispute = false

    var body: some View {
        ScrollView {
            if isLoading {
                AppLoadingView(title: "Loading final invoice")
                    .frame(maxWidth: .infinity, minHeight: 320)
            } else if let errorMessage {
                AppRetryView(title: "Invoice unavailable", message: errorMessage) {
                    Task { await load() }
                }
                .padding(.top, 80)
            } else if let response {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(spacing: 8) {
                        Image(systemName: "doc.text.fill")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(AppTheme.accent)
                        Text(response.invoice.invoiceNumber).font(.headline)
                        Text(response.invoice.issuedAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .appCard()

                    invoiceSection("Journey") {
                        invoiceRow("Pickup", response.pickupTitle)
                        invoiceRow("Destination", response.dropOffTitle)
                        invoiceRow("Provider", response.driverName ?? "Assigned provider")
                    }

                    invoiceSection("Fare breakdown") {
                        moneyRow("Base fare", response.invoice.baseFarePaise)
                        moneyRow("Distance fare", response.invoice.distanceFarePaise)
                        moneyRow("Facilities used", response.invoice.facilityFarePaise)
                        moneyRow("Waiting charge", response.invoice.waitingChargePaise)
                        moneyRow("Night charge", response.invoice.nightChargePaise)
                        Divider()
                        moneyRow("Gross fare", response.invoice.grossFarePaise, emphasized: true)
                        moneyRow("Maximum patient fare", response.invoice.maximumPatientFarePaise)
                        if response.invoice.subsidyPaise > 0 {
                            moneyRow("Assistance / subsidy", -response.invoice.subsidyPaise)
                        }
                        if response.invoice.providerContractDiscountPaise > 0 {
                            moneyRow("Provider cap adjustment", -response.invoice.providerContractDiscountPaise)
                        }
                        moneyRow("Patient payable", response.invoice.patientPayablePaise, emphasized: true)
                    }

                    if !response.usedFacilities.isEmpty {
                        invoiceSection("Facilities used") {
                            ForEach(response.usedFacilities) { facility in
                                moneyRow(facility.displayName, facility.finalChargePaise)
                            }
                        }
                    }

                    Label("Payment method: \(response.invoice.paymentMethod.replacingOccurrences(of: "_", with: " ").capitalized)", systemImage: "indianrupeesign.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .appCard()

                    Button {
                        showingDispute = true
                    } label: {
                        Label("Report a fare problem", systemImage: "exclamationmark.bubble.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.accent)
                }
                .padding(20)
            }
        }
        .background(AppPageBackground())
        .navigationTitle("Final invoice")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .sheet(isPresented: $showingDispute) {
            FareDisputeForm(bookingId: bookingId)
        }
    }

    @ViewBuilder
    private func invoiceSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            content()
        }
        .appCard()
    }

    private func invoiceRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).fontWeight(.medium).multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }

    private func moneyRow(_ title: String, _ paise: Int, emphasized: Bool = false) -> some View {
        HStack {
            Text(title).foregroundColor(emphasized ? .primary : .secondary)
            Spacer()
            Text(formatInvoicePaise(paise)).fontWeight(emphasized ? .bold : .medium)
        }
        .font(.subheadline)
    }

    private func load() async {
        isLoading = true
        do {
            let invoice = try await BookingManager.shared.fetchInvoice(bookingId: bookingId)
            await MainActor.run { response = invoice; errorMessage = nil; isLoading = false }
        } catch {
            await MainActor.run { errorMessage = error.localizedDescription; isLoading = false }
        }
    }
}

private struct FareDisputeForm: View {
    let bookingId: String
    @Environment(\.dismiss) private var dismiss
    @State private var reasonCode = "unexpected_charge"
    @State private var details = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    private let reasons = [
        ("incorrect_distance", "Incorrect distance"),
        ("facility_not_used", "Facility was not used"),
        ("unexpected_charge", "Unexpected charge"),
        ("payment_issue", "Payment issue"),
        ("other", "Other")
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Reason") {
                    Picker("Fare problem", selection: $reasonCode) {
                        ForEach(reasons, id: \.0) { reason in Text(reason.1).tag(reason.0) }
                    }
                }
                Section("What happened?") {
                    TextEditor(text: $details).frame(minHeight: 130)
                    Text("Do not include medical records or payment credentials.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle("Fare dispute")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSubmitting ? "Submitting…" : "Submit") { submit() }
                        .disabled(isSubmitting || details.trimmingCharacters(in: .whitespacesAndNewlines).count < 10)
                }
            }
        }
    }

    private func submit() {
        isSubmitting = true
        Task {
            do {
                let _ = try await BookingManager.shared.disputeFare(
                    bookingId: bookingId,
                    reasonCode: reasonCode,
                    details: details.trimmingCharacters(in: .whitespacesAndNewlines)
                )
                await MainActor.run { isSubmitting = false; dismiss() }
            } catch {
                await MainActor.run { isSubmitting = false; errorMessage = error.localizedDescription }
            }
        }
    }
}

private func formatInvoicePaise(_ paise: Int) -> String {
    (Double(paise) / 100).formatted(.currency(code: "INR").precision(.fractionLength(0)))
}
