//
//  DriverHomeScreen.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 31/05/26.
//

import SwiftUI

struct DriverHomeScreen: View {
    // State to handle the online/offline toggle
    @State private var isOnline = false
    
    // State for the logout confirmation alert
    @State private var showingLogoutAlert = false
    
    var body: some View {
        ZStack {
            // Main Background Color
            Color(red: 0.95, green: 0.96, blue: 0.98)
                .ignoresSafeArea()
            
            VStack(spacing: 24) {
                // MARK: - Header
                headerView
                
                Divider()
                    .background(Color.gray.opacity(0.2))
                    .padding(.horizontal)
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 32) {
                        // MARK: - Go Online Action Card
                        goOnlineCard
                        
                        // MARK: - Today's Summary
                        summarySection
                        
                        // MARK: - Log Out Button
                        logoutButton
                    }
                    .padding(.top, 10)
                    .padding(.bottom, 30) // Extra padding at the bottom
                }
            }
        }
        // Logout Confirmation Alert
        .alert("Log Out", isPresented: $showingLogoutAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Log Out", role: .destructive) {
                // Triggers the AuthManager to sign out
                // RootView will instantly detect this and kick the user back to the Login screen!
                AuthManager.shared.signOut()
            }
        } message: {
            Text("Are you sure you want to log out?")
        }
    }
    
    // MARK: - Header View
    private var headerView: some View {
        HStack {
            // Profile Picture Placeholder
            ZStack {
                Circle()
                    .fill(Color(red: 0.88, green: 0.90, blue: 0.92))
                    .frame(width: 50, height: 50)
                
                Image(systemName: "person.fill")
                    .font(.title2)
                    .foregroundColor(.gray.opacity(0.8))
            }
            
            // Name & Rating
            VStack(alignment: .leading, spacing: 4) {
                Text("Rajesh K.")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
                
                Text("ALS Partner • 4.9★")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fontWeight(.medium)
            }
            
            Spacer()
            
            // Notification Bell
            ZStack(alignment: .topTrailing) {
                Circle()
                    .fill(Color.white)
                    .frame(width: 44, height: 44)
                    .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
                
                Image(systemName: "bell")
                    .font(.system(size: 20))
                    .foregroundColor(.primary)
                
                // Red Dot Indicator
                Circle()
                    .fill(Color.red)
                    .frame(width: 10, height: 10)
                    .overlay(Circle().stroke(Color.white, lineWidth: 2))
                    .offset(x: 2, y: -2)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }
    
    // MARK: - Go Online Card
    private var goOnlineCard: some View {
        VStack(spacing: 16) {
            Button(action: {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                    isOnline.toggle()
                }
            }) {
                ZStack {
                    Circle()
                        .fill(isOnline ? Color.green : Color.white)
                        .frame(width: 100, height: 100)
                        .shadow(color: .black.opacity(0.06), radius: 10, y: 5)
                    
                    Image(systemName: "power")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundColor(isOnline ? .white : .gray)
                }
            }
            
            VStack(spacing: 8) {
                Text(isOnline ? "You're Online" : "Go Online")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(Color(red: 0.1, green: 0.15, blue: 0.25))
                
                Text(isOnline ? "Finding nearby requests..." : "Swipe up or tap to start")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fontWeight(.medium)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .background(Color(red: 0.90, green: 0.91, blue: 0.94))
        .cornerRadius(30)
        .padding(.horizontal, 20)
    }
    
    // MARK: - Summary Section
    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Today's Summary")
                .font(.title3)
                .fontWeight(.bold)
                .foregroundColor(Color(red: 0.1, green: 0.15, blue: 0.25))
                .padding(.horizontal, 20)
            
            HStack(spacing: 16) {
                SummaryCardView(
                    icon: "dollarsign",
                    iconColor: .blue,
                    iconBg: Color.blue.opacity(0.15),
                    title: "Earnings",
                    value: "₹4,200"
                )
                
                SummaryCardView(
                    icon: "waveform.path.ecg",
                    iconColor: .orange,
                    iconBg: Color.orange.opacity(0.15),
                    title: "Rides",
                    value: "4"
                )
            }
            .padding(.horizontal, 20)
        }
    }
    
    // MARK: - Log Out Button
    private var logoutButton: some View {
        Button(action: {
            // Trigger the confirmation alert
            showingLogoutAlert = true
        }) {
            HStack {
                Image(systemName: "rectangle.portrait.and.arrow.right")
                Text("Log Out")
            }
            .font(.headline)
            .foregroundColor(.red)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.red.opacity(0.1))
            .cornerRadius(16)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }
}

// MARK: - Reusable Summary Card Component
struct SummaryCardView: View {
    let icon: String
    let iconColor: Color
    let iconBg: Color
    let title: String
    let value: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(iconColor)
                .frame(width: 44, height: 44)
                .background(iconBg)
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                
                Text(value)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.03), radius: 10, y: 5)
    }
}

#Preview {
    DriverHomeScreen()
}
