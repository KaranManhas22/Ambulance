import SwiftUI

struct BookingHistoryView: View {
    @State private var bookings: [Booking] = []
    
    var body: some View {
        NavigationStack {
            ScrollView {
                bookingList
            }
            .task {
                await loadBookings()
            }
            .refreshable {
                await loadBookings()
            }
            .navigationTitle("Booking History")
        }
    }
    
    var bookingList: some View {
        VStack(spacing: 16) {
            ForEach(bookings) { booking in
                NavigationLink(destination: BookingDetailsView(booking: booking)) {
                    BookingHistoryCard(booking: booking)
                        .appCard()
                        .contentShape(Rectangle())
                }
            }
        }
        .padding()
    }
    
    func loadBookings() async {
        // Loading logic here
    }
}

struct BookingHistoryCard: View {
    let booking: Booking
    
    var body: some View {
        VStack(alignment: .leading) {
            Text(booking.title)
                .font(.headline)
            Text(booking.date.formatted())
                .font(.subheadline)
        }
        .appCard()
        .contentShape(Rectangle())
    }
}

// Assume these types and extensions exist
struct Booking: Identifiable {
    let id: UUID
    let title: String
    let date: Date
}

struct BookingDetailsView: View {
    let booking: Booking
    var body: some View {
        Text("Details for \(booking.title)")
    }
}

extension View {
    func appCard() -> some View {
        self.padding()
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white).shadow(radius: 5))
    }
}
