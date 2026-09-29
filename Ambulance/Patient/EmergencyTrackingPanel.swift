import SwiftUI

struct SearchingMapPin: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.red.opacity(isExpanded ? 0.08 : 0.7), lineWidth: 3)
                .frame(width: 42, height: 42)
                .scaleEffect(isExpanded ? 2.4 : 0.8)
            Circle()
                .fill(.red)
                .frame(width: 23, height: 23)
                .overlay(Circle().stroke(.white, lineWidth: 4))
                .shadow(color: .red.opacity(0.5), radius: 9)
        }
        .frame(width: 88, height: 88)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1.9).repeatForever(autoreverses: false)) {
                isExpanded = true
            }
        }
        .accessibilityLabel("Your pickup location")
    }
}

private enum TrackingPalette {
    static let background = Color(red: 0.105, green: 0.115, blue: 0.14)
    static let inset = Color(red: 0.065, green: 0.073, blue: 0.09)
    static let line = Color.white.opacity(0.11)
    static let muted = Color(red: 0.64, green: 0.67, blue: 0.73)
    static let red = Color(red: 1.0, green: 0.16, blue: 0.31)
    static let green = Color(red: 0.0, green: 0.75, blue: 0.55)
}

struct EmergencyTrackingPanel: View {
    let booking: BookingRequest
    let isConnected: Bool
    let liveETA: TimeInterval?
    let liveDistance: Double?
    let isCancelling: Bool
    let onCancel: () -> Void
    let onRecenter: () -> Void
    let onDone: () -> Void

    @Environment(\.openURL) private var openURL

    private var isSearching: Bool { ["pending", "searching"].contains(booking.status) }
    private var isFinished: Bool { booking.status == "completed" }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(isFinished ? Color.gray.opacity(0.3) : Color.white.opacity(0.16))
                .frame(width: 46, height: 5)
                .padding(.top, 12)
                .padding(.bottom, 19)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 17) {
                    if !isConnected && !isFinished {
                        Label("Reconnecting for live updates…", systemImage: "wifi.exclamationmark")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                    }
                    if isSearching {
                        searchingContent
                    } else if isFinished {
                        completedContent
                    } else {
                        trackingContent
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity)
        .background(isFinished ? Color.appSystemBackground : TrackingPalette.background)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34))
        .overlay(alignment: .top) {
            UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34)
                .stroke(isFinished ? Color.black.opacity(0.05) : TrackingPalette.line, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .foregroundStyle(isFinished ? Color.primary : .white)
    }

    private var searchingContent: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Contacting drivers")
                        .font(.system(size: 26, weight: .heavy, design: .rounded))
                        .minimumScaleFactor(0.8)
                        .lineLimit(1)
                    Text("Your \(booking.ambulanceTier) request is open. We’ll update this screen as soon as a driver accepts.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(TrackingPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                ProgressView()
                    .tint(TrackingPalette.red)
                    .padding(10)
                    .background(TrackingPalette.red.opacity(0.13), in: Circle())
                    .accessibilityLabel("Searching for a driver")
            }

            progressSegments(activeCount: 1)

            HStack(spacing: 13) {
                Image(systemName: "cross.case.fill")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(TrackingPalette.red)
                    .frame(width: 52, height: 52)
                    .background(TrackingPalette.red.opacity(0.13), in: RoundedRectangle(cornerRadius: 17))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Ambulance requested")
                        .font(.system(size: 16, weight: .bold))
                    Text("Waiting for the first acceptance")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TrackingPalette.muted)
                }
                Spacer(minLength: 0)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(elapsedText(at: context.date))
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.orange.opacity(0.11), in: Capsule())
                        .accessibilityLabel("Time since request \(elapsedText(at: context.date))")
                }
            }
            .padding(.vertical, 15)
            .overlay(alignment: .top) { TrackingPalette.line.frame(height: 1) }

            routeSummary

            Button(action: onCancel) {
                Text(isCancelling ? "Cancelling request…" : "Cancel request")
                    .font(.system(size: 17, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .background(TrackingPalette.inset, in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(TrackingPalette.line, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(isCancelling)
            .accessibilityHint("Choose a reason before cancelling")
        }
    }

    private var trackingContent: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(statusHeading)
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.72)
                    .lineLimit(2)
                Spacer(minLength: 4)
                Text(booking.status == "accepted" ? "Assigned" : statusLabel)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(TrackingPalette.green)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(TrackingPalette.green.opacity(0.12), in: Capsule())
            }

            Text(trackingSubtitle)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(TrackingPalette.muted)
                .fixedSize(horizontal: false, vertical: true)

            progressSegments(activeCount: progressCount)

            HStack(spacing: 12) {
                Image(systemName: "person.crop.square.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(TrackingPalette.red)
                    .frame(width: 54, height: 54)
                    .background(TrackingPalette.red.opacity(0.13), in: RoundedRectangle(cornerRadius: 17))

                VStack(alignment: .leading, spacing: 3) {
                    Text(booking.driverName ?? "Your ambulance driver")
                        .font(.system(size: 16, weight: .bold))
                    Text([booking.driverVehicle, booking.ambulanceTier].compactMap { $0 }.joined(separator: " · "))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TrackingPalette.muted)
                }
                Spacer(minLength: 0)
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(TrackingPalette.green)
                    .accessibilityLabel("Driver assigned")
            }
            .padding(.top, 13)
            .overlay(alignment: .top) { TrackingPalette.line.frame(height: 1) }

            HStack(spacing: 10) {
                if let phone = callablePhone {
                    actionButton("Call", icon: "phone.fill", tint: .white) {
                        if let url = URL(string: "tel:\(phone)") { openURL(url) }
                    }
                    actionButton("Message", icon: "message.fill", tint: .white) {
                        if let url = URL(string: "sms:\(phone)") { openURL(url) }
                    }
                } else {
                    actionButton("Locate", icon: "location.fill", tint: .white, action: onRecenter)
                }

                ShareLink(item: shareText) {
                    actionLabel("Share", icon: "square.and.arrow.up.fill", tint: .white)
                }
                .buttonStyle(.plain)
            }

            routeSummary

            if ["accepted", "en_route"].contains(booking.status) {
                Button(action: onCancel) {
                    Text(isCancelling ? "Cancelling ambulance…" : "Cancel ambulance")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(TrackingPalette.red)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .disabled(isCancelling)
            }
        }
    }

    private var completedContent: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(TrackingPalette.green)
                .padding(.top, 6)
                .accessibilityHidden(true)
            Text("Patient safely delivered")
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .multilineTextAlignment(.center)
            Text("Your ambulance reached \(booking.dropOffTitle).")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack {
                Text("Estimated fare")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(booking.estimatedFare, format: .currency(code: "INR").precision(.fractionLength(0)))
                    .fontWeight(.bold)
            }
            .font(.system(size: 15))
            .padding(16)
            .background(Color.appSecondarySystemBackground, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.primary.opacity(0.08)))
            Button(action: onDone) {
                Text("Back to emergency home")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color(red: 0.07, green: 0.11, blue: 0.20), in: RoundedRectangle(cornerRadius: 18))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
    }

    private var routeSummary: some View {
        VStack(spacing: 11) {
            routeRow("Pickup", value: booking.pickupTitle, icon: "location.fill", color: .blue)
            routeRow("Destination", value: booking.dropOffTitle, icon: "cross.case.fill", color: TrackingPalette.red)
        }
        .padding(14)
        .background(TrackingPalette.inset, in: RoundedRectangle(cornerRadius: 18))
    }

    private func routeRow(_ label: String, value: String, icon: String, color: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 26)
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(TrackingPalette.muted)
                .frame(width: 76, alignment: .leading)
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(2)
            Spacer(minLength: 0)
        }
    }

    private func progressSegments(activeCount: Int) -> some View {
        HStack(spacing: 5) {
            ForEach(0..<5, id: \.self) { index in
                Capsule()
                    .fill(index < activeCount ? (index < 2 ? TrackingPalette.green : Color.orange) : Color.white.opacity(0.10))
                    .frame(height: 7)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Trip progress, step \(activeCount) of 5")
    }

    private func actionButton(_ title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) { actionLabel(title, icon: icon, tint: tint) }
            .buttonStyle(.plain)
    }

    private func actionLabel(_ title: String, icon: String, tint: Color) -> some View {
        VStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .semibold))
            Text(title)
                .font(.system(size: 13, weight: .bold))
        }
        .foregroundStyle(tint)
        .frame(maxWidth: .infinity)
        .frame(height: 67)
        .background(TrackingPalette.inset, in: RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(TrackingPalette.line, lineWidth: 1))
    }

    private var callablePhone: String? {
        guard let raw = booking.driverPhoneNumber else { return nil }
        let cleaned = raw.filter { $0.isNumber || $0 == "+" }
        return cleaned.count >= 7 ? cleaned : nil
    }

    private var shareText: String {
        "My ambulance booking is \(statusLabel.lowercased()). Pickup: \(booking.pickupTitle). Destination: \(booking.dropOffTitle). Booking ID: \(booking.id)."
    }

    private func elapsedText(at date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let created = booking.createdAt.flatMap { formatter.date(from: $0) ?? ISO8601DateFormatter().date(from: $0) }
        let seconds = max(0, Int(date.timeIntervalSince(created ?? date)))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    private var progressCount: Int {
        switch booking.status {
        case "accepted": return 2
        case "en_route": return 2
        case "arrived": return 3
        case "picked_up", "heading_to_hospital": return 4
        default: return 5
        }
    }

    private var statusLabel: String {
        switch booking.status {
        case "accepted": return "Assigned"
        case "en_route": return "En route"
        case "arrived": return "At pickup"
        case "picked_up", "heading_to_hospital": return "On board"
        case "reached_hospital", "completed": return "Arrived"
        default: return "In progress"
        }
    }

    private var statusHeading: String {
        switch booking.status {
        case "accepted": return "Driver assigned"
        case "en_route":
            if isConnected, let liveETA { return "Arriving in \(max(1, Int(ceil(liveETA / 60)))) min" }
            return "On the way to you"
        case "arrived": return "Ambulance is here"
        case "picked_up": return "Patient on board"
        case "heading_to_hospital":
            if isConnected, let liveETA { return "Hospital in \(max(1, Int(ceil(liveETA / 60)))) min" }
            return "Heading to hospital"
        case "reached_hospital": return "At the hospital"
        default: return "Trip in progress"
        }
    }

    private var trackingSubtitle: String {
        if booking.status == "reached_hospital" { return "Your ambulance has arrived. The driver will complete the trip shortly." }
        if !isConnected { return "Reconnecting for live updates. Your trip remains active." }
        if booking.driverLatitude == nil || booking.driverLongitude == nil { return "Waiting for the driver’s live location." }
        if let liveDistance { return String(format: "Live route · %.1f km remaining", liveDistance / 1000) }
        return "Driver location is live. Updating the route…"
    }
}
