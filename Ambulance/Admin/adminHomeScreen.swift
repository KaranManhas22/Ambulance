import SwiftUI

struct AdminHomeScreen: View {
    var body: some View {
        TabView {
            AdminDashboardView()
                .tabItem {
                    Label("Overview", systemImage: "rectangle.grid.2x2.fill")
                }

            AdminPlaceholderView(
                title: "Fleet",
                subtitle: "Track ambulance availability and live vehicle status.",
                icon: "map.fill"
            )
            .tabItem {
                Label("Fleet", systemImage: "map.fill")
            }

            AdminPlaceholderView(
                title: "Alerts",
                subtitle: "Critical delays, cancellations, and dispatch exceptions.",
                icon: "exclamationmark.triangle.fill"
            )
            .tabItem {
                Label("Alerts", systemImage: "exclamationmark.triangle.fill")
            }
            .badge(3)

            AdminPlaceholderView(
                title: "Dispatch",
                subtitle: "Assign drivers and monitor active emergency requests.",
                icon: "dot.radiowaves.left.and.right"
            )
            .tabItem {
                Label("Dispatch", systemImage: "dot.radiowaves.left.and.right")
            }
        }
        .tint(.red)
    }
}

private struct AdminDashboardView: View {
    private let stats = [
        AdminStat(title: "Active", value: "12", caption: "Emergencies", icon: "cross.case.fill", color: .red),
        AdminStat(title: "Available", value: "45", caption: "Ambulances", icon: "box.truck.fill", color: .green),
        AdminStat(title: "Response", value: "8.2", caption: "Avg min", icon: "clock.fill", color: .blue),
        AdminStat(title: "Online", value: "86", caption: "Drivers", icon: "person.2.fill", color: .orange)
    ]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    AdminHeaderView()

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                        ForEach(stats) { stat in
                            AdminStatCard(stat: stat)
                        }
                    }

                    DispatchPulseCard()

                    AdminSection(title: "Fleet Readiness", actionTitle: "Manage") {
                        VStack(spacing: 14) {
                            AdminProgressRow(title: "BLS Units", value: "26 / 34", progress: 0.76, color: .green)
                            AdminProgressRow(title: "ALS Units", value: "12 / 18", progress: 0.67, color: .blue)
                            AdminProgressRow(title: "ICU Units", value: "7 / 11", progress: 0.64, color: .red)
                        }
                    }

                    AdminSection(title: "Priority Incidents", actionTitle: "View All") {
                        VStack(spacing: 12) {
                            AdminIncidentRow(
                                severity: "High",
                                title: "ETA delayed",
                                detail: "Amb-402 blocked near MG Road",
                                icon: "exclamationmark.triangle.fill",
                                color: .red
                            )
                            AdminIncidentRow(
                                severity: "Medium",
                                title: "Equipment check due",
                                detail: "ALS-118 defibrillator inspection",
                                icon: "stethoscope",
                                color: .orange
                            )
                        }
                    }

                    AdminSection(title: "Configuration", actionTitle: nil) {
                        AdminConfigurationCard()
                    }

                    Spacer(minLength: 22)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
            }
            .background(Color.appSystemGroupedBackground.ignoresSafeArea())
            .navigationBarHidden(true)
        }
    }
}

private struct AdminHeaderView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Command Center")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.primary)
                    Text("Live emergency operations")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button(action: {}) {
                    Image(systemName: "bell.badge.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.red)
                        .frame(width: 48, height: 48)
                        .background(Color.appSecondarySystemGroupedBackground)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                AdminStatusPill(icon: "circle.fill", title: "System online", color: .green)
                AdminStatusPill(icon: "bolt.fill", title: "3 urgent", color: .red)
            }
        }
    }
}

private struct AdminStat: Identifiable {
    let id = UUID()
    let title: String
    let value: String
    let caption: String
    let icon: String
    let color: Color
}

private struct AdminStatCard: View {
    let stat: AdminStat

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: stat.icon)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(stat.color)
                    .frame(width: 34, height: 34)
                    .background(stat.color.opacity(0.12))
                    .clipShape(Circle())
                Spacer()
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(stat.value)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(.primary)
                Text(stat.caption)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.secondary)
            }

            Text(stat.title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(stat.color)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 164)
        .background(Color.appSecondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12, y: 6)
    }
}

private struct DispatchPulseCard: View {
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.red, Color.black.opacity(0.92)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(height: 190)
                .shadow(color: .red.opacity(0.18), radius: 20, y: 10)

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label("Live Dispatch", systemImage: "waveform.path.ecg")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Text("NOW")
                        .font(.system(size: 12, weight: .black))
                        .foregroundColor(.red)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white)
                        .clipShape(Capsule())
                }

                Spacer()

                Text("12 emergency calls active")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)

                Text("4 units en route, 2 awaiting hospital confirmation")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white.opacity(0.74))
            }
            .padding(22)
        }
    }
}

private struct AdminSection<Content: View>: View {
    let title: String
    let actionTitle: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .font(.system(size: 21, weight: .bold))
                    .foregroundColor(.primary)
                Spacer()
                if let actionTitle {
                    Button(actionTitle) { }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.red)
                }
            }

            content
                .padding(16)
                .background(Color.appSecondarySystemGroupedBackground)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .shadow(color: .black.opacity(0.04), radius: 12, y: 6)
        }
    }
}

private struct AdminProgressRow: View {
    let title: String
    let value: String
    let progress: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Text(value)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.secondary)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.appSystemGray5)
                    Capsule()
                        .fill(color)
                        .frame(width: proxy.size.width * progress)
                }
            }
            .frame(height: 8)
        }
    }
}

private struct AdminIncidentRow: View {
    let severity: String
    let title: String
    let detail: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(color)
                .frame(width: 42, height: 42)
                .background(color.opacity(0.12))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(severity)
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(color)
                    Text(title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.primary)
                }
                Text(detail)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer()
        }
        .padding(.vertical, 4)
    }
}

private struct AdminConfigurationCard: View {
    @State private var oxygen = true
    @State private var defibrillator = true
    @State private var ventilator = false

    var body: some View {
        VStack(spacing: 14) {
            AdminToggleRow(icon: "wind", title: "Oxygen Cylinder", isOn: $oxygen, color: .cyan)
            AdminToggleRow(icon: "bolt.heart.fill", title: "Defibrillator", isOn: $defibrillator, color: .red)
            AdminToggleRow(icon: "lungs.fill", title: "Ventilator", isOn: $ventilator, color: .blue)
        }
    }
}

private struct AdminToggleRow: View {
    let icon: String
    let title: String
    @Binding var isOn: Bool
    let color: Color

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .frame(width: 30, height: 30)
                    .background(color.opacity(0.12))
                    .clipShape(Circle())
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
            }
        }
        .tint(.red)
    }
}

private struct AdminStatusPill: View {
    let icon: String
    let title: String
    let color: Color

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(color)
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color.appSecondarySystemGroupedBackground)
        .clipShape(Capsule())
    }
}

private struct AdminPlaceholderView: View {
    let title: String
    let subtitle: String
    let icon: String

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: icon)
                .font(.system(size: 42, weight: .bold))
                .foregroundColor(.red)
                .frame(width: 86, height: 86)
                .background(Color.red.opacity(0.1))
                .clipShape(Circle())

            VStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 30, weight: .bold))
                Text(subtitle)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 34)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appSystemGroupedBackground.ignoresSafeArea())
    }
}

#Preview {
    AdminHomeScreen()
}

