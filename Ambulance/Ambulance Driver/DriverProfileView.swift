import SwiftUI

struct DriverProfileView: View {
    @State private var profile: DriverProfile?
    @State private var isLoading = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                // Premium Background
                LinearGradient(
                    colors: [
                        Color.appSystemGroupedBackground,
                        Color.red.opacity(0.05),
                        Color.appSecondarySystemBackground
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                if isLoading {
                    ProgressView("Loading Profile...")
                } else if let profile = profile {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 24) {
                            profileHeader(for: profile)
                            
                            HStack(spacing: 16) {
                                quickStat(title: "Experience", value: "\(profile.experienceYears) yrs", icon: "star.fill", color: .yellow)
                                quickStat(title: "Category", value: profile.category.components(separatedBy: " ").first ?? profile.category, icon: "cross.case.fill", color: .red)
                            }
                            
                            VStack(spacing: 16) {
                                sectionHeader(title: "Driver Details", icon: "person.text.rectangle")
                                detailRow(title: "Full Name", value: profile.fullName, icon: "person.fill", color: .blue)
                                detailRow(title: "Email", value: profile.email, icon: "envelope.fill", color: .orange)
                                detailRow(title: "Phone", value: profile.phoneNumber, icon: "phone.fill", color: .green)
                                detailRow(title: "License No.", value: profile.licenseNumber, icon: "lanyardcard.fill", color: .purple)
                            }
                            .padding(16)
                            .background(.regularMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            
                            VStack(spacing: 16) {
                                sectionHeader(title: "Ambulance Details", icon: "car.fill")
                                detailRow(title: "Vehicle Registration", value: profile.vehicleRegistration, icon: "number.square.fill", color: .red)
                                detailRow(title: "Category", value: profile.category, icon: "cross.case.fill", color: .red)
                                
                                if !profile.equipment.isEmpty {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text("Available Equipment")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(.secondary)
                                        
                                        let equipmentList = profile.equipment.joined(separator: " • ")
                                        Text(equipmentList)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.primary)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .padding(12)
                                            .background(Color.appSystemGray6)
                                            .cornerRadius(12)
                                    }
                                }
                            }
                            .padding(16)
                            .background(.regularMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            
                            Spacer(minLength: 40)
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                    }
                } else {
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 40))
                            .foregroundColor(.orange)
                        Text("Profile not found")
                            .font(.headline)
                        Text("We couldn't load your driver profile.")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Driver Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
            .task {
                await fetchProfile()
            }
        }
    }
    
    private func profileHeader(for profile: DriverProfile) -> some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.blue, Color.blue.opacity(0.8)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 86, height: 86)
                    .shadow(color: Color.blue.opacity(0.3), radius: 12, y: 6)
                
                Text(String(profile.fullName.prefix(1)).uppercased())
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
            
            VStack(spacing: 4) {
                Text(profile.fullName)
                    .font(.system(size: 24, weight: .bold))
                Text("Ambulance Driver")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 10)
    }
    
    private func quickStat(title: String, value: String, icon: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(color)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.system(size: 16, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    
    private func sectionHeader(title: String, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
            Text(title)
                .font(.system(size: 18, weight: .bold))
            Spacer()
        }
        .foregroundColor(.primary)
    }
    
    private func detailRow(title: String, value: String, icon: String, color: Color) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(color)
                .frame(width: 38, height: 38)
                .background(color.opacity(0.12))
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
            }
            Spacer()
        }
    }
    
    private func fetchProfile() async {
        do {
            self.profile = try await NetworkManager.shared.request(path: "/user/profile", method: "GET")
        } catch {
            print("Failed to fetch profile: \(error)")
        }
        isLoading = false
    }
}

#Preview {
    DriverProfileView()
}
