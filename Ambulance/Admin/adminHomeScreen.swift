import SwiftUI

struct adminHomeScreen: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Home", systemImage: "square.grid.2x2.fill")
                }
            
            Text("Fleet View")
                .tabItem {
                    Label("Fleet", systemImage: "map")
                }
            
            Text("Alerts View")
                .tabItem {
                    Label("Alerts", systemImage: "exclamationmark.triangle")
                }
                .badge("!") // Simulates the red dot
            
            Text("Dispatch View")
                .tabItem {
                    Label("Dispatch", systemImage: "dot.radiowaves.left.and.right")
                }
        }
        .tint(.indigo)
        .preferredColorScheme(.dark)
    }
}

// MARK: - Main Dashboard View
struct DashboardView: View {
    var body: some View {
        ZStack {
            // Background Gradient
            LinearGradient(
                colors: [Color(red: 0.15, green: 0.15, blue: 0.25), .black, .black],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 24) {
                    HeaderView()
                    
                    // Top Stat Cards
                    HStack(spacing: 16) {
                        StatCardView(
                            icon: "waveform.path.ecg",
                            value: "12",
                            title: "Active\nEmergencies",
                            backgroundColor: Color.red.opacity(0.8),
                            showIndicator: true
                        )
                        
                        StatCardView(
                            icon: "box.truck",
                            value: "45",
                            title: "Fleet\nAvailable",
                            backgroundColor: Color.green.opacity(0.8),
                            showIndicator: false
                        )
                    }
                    
                    LiveMetricsView()
                    
                    // NEW: Equipment & Specification Configuration
                    AmbulanceConfigView()
                    
                    CriticalIncidentsView()
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
            }
        }
    }
}

// MARK: - Header
struct HeaderView: View {
    var body: some View {
        HStack {
            Button(action: {}) {
                Image(systemName: "bell")
                    .font(.system(size: 20))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.15))
                    .clipShape(Circle())
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text("Command Center")
                    .font(.subheadline)
                    .foregroundColor(.gray)
                Text("System Overview")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
            }
            .padding(.leading, 8)
            
            Spacer()
            
            Button(action: {}) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 20))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.15))
                    .clipShape(Circle())
            }
        }
    }
}

// MARK: - Stat Card
struct StatCardView: View {
    var icon: String
    var value: String
    var title: String
    var backgroundColor: Color
    var showIndicator: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(.white)
                Spacer()
                if showIndicator {
                    Circle()
                        .fill(Color.white.opacity(0.6))
                        .frame(width: 8, height: 8)
                }
            }
            
            Spacer(minLength: 10)
            
            Text(value)
                .font(.system(size: 40, weight: .bold))
                .foregroundColor(.white)
            
            Text(title)
                .font(.footnote)
                .fontWeight(.semibold)
                .foregroundColor(.white.opacity(0.9))
                .lineLimit(2)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 160)
        .background(backgroundColor)
        .cornerRadius(20)
    }
}

// MARK: - Live Metrics
struct LiveMetricsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Live Metrics")
                .font(.title3)
                .fontWeight(.bold)
                .foregroundColor(.white)
            
            VStack(spacing: 0) {
                // Metric Row 1
                HStack {
                    Image(systemName: "clock.fill")
                        .foregroundColor(.indigo)
                        .frame(width: 40, height: 40)
                        .background(Color.indigo.opacity(0.2))
                        .cornerRadius(10)
                    
                    Text("Avg Response\nTime")
                        .font(.callout)
                        .foregroundColor(.white)
                        .padding(.leading, 8)
                    
                    Spacer()
                    
                    Text("8.2\nmin")
                        .font(.title3)
                        .fontWeight(.bold)
                        .multilineTextAlignment(.trailing)
                        .foregroundColor(.white)
                }
                .padding()
                
                Divider()
                    .background(Color.gray.opacity(0.3))
                    .padding(.horizontal)
                
                // Metric Row 2
                HStack {
                    Image(systemName: "person.2.fill")
                        .foregroundColor(.blue)
                        .frame(width: 40, height: 40)
                        .background(Color.blue.opacity(0.2))
                        .cornerRadius(10)
                    
                    Text("Drivers Online")
                        .font(.callout)
                        .foregroundColor(.white)
                        .padding(.leading, 8)
                    
                    Spacer()
                    
                    Text("86 / 120")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                .padding()
            }
            .background(Color(red: 0.1, green: 0.1, blue: 0.12))
            .cornerRadius(20)
        }
    }
}

// MARK: - Ambulance Configuration (NEW)
struct AmbulanceConfigView: View {
    // State variables to hold the toggle and text field values
    @State private var hasOxygen = true
    @State private var hasDefibrillator = false
    @State private var hasVentilator = false
    @State private var additionalSpecs = ""
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Vehicle Configuration")
                .font(.title3)
                .fontWeight(.bold)
                .foregroundColor(.white)
            
            VStack(spacing: 16) {
                Toggle(isOn: $hasOxygen) {
                    HStack {
                        Image(systemName: "wind")
                            .foregroundColor(.cyan)
                            .frame(width: 30)
                        Text("Oxygen Cylinder")
                            .foregroundColor(.white)
                    }
                }
                .tint(.green)
                
                Divider().background(Color.gray.opacity(0.3))
                
                Toggle(isOn: $hasDefibrillator) {
                    HStack {
                        Image(systemName: "bolt.heart.fill")
                            .foregroundColor(.red)
                            .frame(width: 30)
                        Text("Defibrillator (AED)")
                            .foregroundColor(.white)
                    }
                }
                .tint(.green)
                
                Divider().background(Color.gray.opacity(0.3))
                
                Toggle(isOn: $hasVentilator) {
                    HStack {
                        Image(systemName: "lungs.fill")
                            .foregroundColor(.blue)
                            .frame(width: 30)
                        Text("Ventilator")
                            .foregroundColor(.white)
                    }
                }
                .tint(.green)
                
                Divider().background(Color.gray.opacity(0.3))
                
                // Manual entry for other specs
                HStack {
                    Image(systemName: "list.clipboard")
                        .foregroundColor(.gray)
                        .frame(width: 30)
                    TextField("Other specs (e.g., ALS, BLS)", text: $additionalSpecs)
                        .foregroundColor(.white)
                        .accentColor(.indigo)
                }
                .padding(.vertical, 4)
                
            }
            .padding()
            .background(Color(red: 0.1, green: 0.1, blue: 0.12))
            .cornerRadius(20)
        }
    }
}

// MARK: - Critical Incidents
struct CriticalIncidentsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Critical Incidents")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                Spacer()
                Button(action: {}) {
                    Text("View All >")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.indigo)
                }
            }
            
            HStack(spacing: 16) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.title2)
                    .foregroundColor(.red)
                    .frame(width: 50, height: 50)
                    .background(Color.red.opacity(0.2))
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("ETA severely delayed")
                        .font(.headline)
                        .foregroundColor(.white)
                    
                    Text("Amb-402 stuck in traffic\n(MG Road)")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                        .lineLimit(2)
                }
                Spacer()
            }
            .padding()
            .background(Color(red: 0.1, green: 0.1, blue: 0.12))
            .cornerRadius(20)
        }
        .padding(.bottom, 30) // Extra padding for tab bar
    }
}
//
//#Preview {
//    ContentView()
//}
