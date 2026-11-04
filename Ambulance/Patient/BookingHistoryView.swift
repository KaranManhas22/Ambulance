import SwiftUI

struct BookingHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var bookings: [BookingRequest] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                AppPageBackground()
                Group {
                    if isLoading {
                        AppLoadingView(title: "Loading your rides")
                    } else if let errorMessage {
                        AppRetryView(title: "Couldn't load rides", message: errorMessage) {
                            Task { await loadBookings() }
                        }
                    } else if bookings.isEmpty {
                        AppEmptyStateView(icon: "clock.arrow.circlepath", title: "No rides yet", message: "Your ambulance requests will appear here.")
                    } else {
                        bookingList
                    }
                }
            }
            .navigationTitle("Your Rides")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
            .task { await loadBookings() }
            .refreshable { await loadBookings() }
        }
    }

    private var bookingList: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 14) {
                ForEach(bookings) { booking in
                    NavigationLink {
                        BookingDetailView(booking: booking) { await loadBookings() }
                    } label: {
                        BookingHistoryCard(booking: booking)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .refreshable { await loadBookings() }
    }

    @MainActor
    private func loadBookings() async {
        if bookings.isEmpty { isLoading = true }
        errorMessage = nil
        do {
            bookings = try await BookingManager.shared.fetchMyBookings()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

private struct BookingHistoryCard: View {
    let booking: BookingRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label(booking.ambulanceTier, systemImage: "cross.case.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(AppTheme.accent)
                Spacer()
                BookingStatusBadge(status: booking.status)
            }
            routeRow(color: .blue, title: "Pickup", value: booking.pickupTitle)
            routeRow(color: AppTheme.accent, title: "Drop-off", value: booking.dropOffTitle)
            Divider()
            HStack {
                Label(booking.formattedCreatedAt, systemImage: "calendar")
                Spacer()
                Text(Double(booking.displayFarePaise) / 100, format: .currency(code: "INR").precision(.fractionLength(0))).fontWeight(.bold)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.secondary)
        }
        .padding(18)
        .appCard()
    }

    private func routeRow(color: Color, title: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Circle().fill(color).frame(width: 9, height: 9).padding(.top, 5)
            VStack(alignment: .leading, spacing: 2) {
                Text(title.uppercased()).font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary)
                Text(value).font(.system(size: 15, weight: .semibold)).foregroundStyle(.primary).lineLimit(2)
            }
        }
    }
}

struct BookingDetailView: View {
    @State private var booking: BookingRequest
    @State private var isCancelling = false
    @State private var errorMessage: String?
    let onChanged: () async -> Void

    init(booking: BookingRequest, onChanged: @escaping () async -> Void = {}) {
        _booking = State(initialValue: booking)
        self.onChanged = onChanged
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                statusHeader
                routeCard
                detailsCard
                if booking.canPatientCancel {
                    Button(role: .destructive) { cancelBooking() } label: {
                        HStack {
                            if isCancelling { ProgressView().tint(.white) }
                            Text(isCancelling ? "Cancelling…" : "Cancel Request")
                        }
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 54)
                        .background(AppTheme.accent).clipShape(Capsule())
                    }
                    .disabled(isCancelling)
                }
                if let errorMessage {
                    Text(errorMessage).font(.footnote.weight(.semibold)).foregroundStyle(AppTheme.accent)
                }
            }
            .padding(20)
        }
        .background(AppPageBackground())
        .navigationTitle("Ride Details")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var statusHeader: some View {
        VStack(spacing: 14) {
            Image(systemName: booking.statusIcon)
                .font(.system(size: 28, weight: .bold)).foregroundStyle(booking.statusColor)
                .frame(width: 68, height: 68).background(booking.statusColor.opacity(0.12)).clipShape(Circle())
            BookingStatusBadge(status: booking.status)
            Text(booking.statusMessage).font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(24).appCard()
    }

    private var routeCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label("Route", systemImage: "map.fill").font(.headline)
            detailRow("Pickup", booking.pickupTitle, "location.fill", .blue)
            detailRow("Drop-off", booking.dropOffTitle, "mappin.circle.fill", AppTheme.accent)
        }
        .padding(18).appCard()
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label("Booking Summary", systemImage: "doc.text.fill").font(.headline)
            detailRow("Ambulance", booking.ambulanceTier, "cross.case.fill", AppTheme.accent)
            detailRow("Requested", booking.formattedCreatedAt, "calendar", .orange)
            detailRow(booking.invoice == nil ? "Maximum payable" : "Final fare", (Double(booking.invoice?.patientPayablePaise ?? booking.displayFarePaise) / 100).formatted(.currency(code: "INR").precision(.fractionLength(0))), "indianrupeesign", .green)
            if let facilities = booking.requestedFacilities, !facilities.isEmpty {
                detailRow("Requested facilities", facilities.map(\.displayName).joined(separator: ", "), "plus.circle.fill", .purple)
            }
            if booking.invoice != nil {
                NavigationLink {
                    FinalInvoiceView(bookingId: booking.id)
                } label: {
                    Label("View final invoice", systemImage: "doc.text.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.navy)
            }
        }
        .padding(18).appCard()
    }

    private func detailRow(_ title: String, _ value: String, _ icon: String, _ color: Color) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).foregroundStyle(color).frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.caption.weight(.bold)).foregroundStyle(.secondary)
                Text(value).font(.system(size: 15, weight: .semibold))
            }
            Spacer(minLength: 0)
        }
    }

    private func cancelBooking() {
        guard let bookingId = booking._id else { return }
        isCancelling = true
        errorMessage = nil
        Task {
            do {
                booking = try await BookingManager.shared.cancelBooking(bookingId: bookingId)
                if SocketService.shared.activeBooking?.id == bookingId {
                    SocketService.shared.setActiveBooking(nil)
                }
                await onChanged()
            } catch {
                errorMessage = error.localizedDescription
            }
            isCancelling = false
        }
    }
}

struct BookingStatusBadge: View {
    let status: String
    var body: some View {
        Text(status.replacingOccurrences(of: "_", with: " ").capitalized)
            .font(.system(size: 12, weight: .bold)).foregroundStyle(statusColor)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(statusColor.opacity(0.11)).clipShape(Capsule())
    }
    private var statusColor: Color {
        switch status {
        case "completed": return .green
        case "cancelled_by_patient", "cancelled_by_driver": return .secondary
        case "searching": return .orange
        default: return AppTheme.accent
        }
    }
}

private extension BookingRequest {
    var formattedCreatedAt: String {
        guard let createdAt else { return "Recently" }
        let precise = ISO8601DateFormatter()
        precise.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = precise.date(from: createdAt) ?? ISO8601DateFormatter().date(from: createdAt)
        return date?.formatted(date: .abbreviated, time: .shortened) ?? "Recently"
    }
    var canPatientCancel: Bool { ["searching", "accepted", "en_route"].contains(status) }
    var statusIcon: String {
        switch status {
        case "completed": return "checkmark.circle.fill"
        case "cancelled_by_patient", "cancelled_by_driver": return "xmark.circle.fill"
        case "searching": return "clock.fill"
        default: return "cross.case.fill"
        }
    }
    var statusColor: Color {
        switch status {
        case "completed": return .green
        case "cancelled_by_patient", "cancelled_by_driver": return .secondary
        case "searching": return .orange
        default: return AppTheme.accent
        }
    }
    var statusMessage: String {
        switch status {
        case "searching": return "We're finding a nearby driver for you."
        case "accepted", "en_route": return "Your driver has accepted and is heading to you."
        case "arrived": return "Your ambulance has arrived at the pickup point."
        case "picked_up", "heading_to_hospital": return "You are currently on the way to your destination."
        case "reached_hospital": return "You have reached the hospital."
        case "completed": return "This ambulance ride has been completed."
        case "cancelled_by_patient", "cancelled_by_driver": return "This ambulance request was cancelled."
        default: return "Your booking status is being updated."
        }
    }
}
