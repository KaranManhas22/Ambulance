import Foundation

@main
struct APIJSONChecks {
    static func main() throws {
        let patient = Data(#"{"_id":"patient-1","fullName":"Sample Patient","email":"patient@example.com","phoneNumber":"1234567890","emergencyContact":"","bloodGroup":"O+","medicalNotes":"","createdAt":"2026-09-29T12:34:56.123Z"}"#.utf8)
        let profile = try APIJSON.decoder().decode(UserProfile.self, from: patient)
        precondition(profile.id == "patient-1", "MongoDB identity must decode")
        precondition(profile.fullName == "Sample Patient")

        let driver = Data(#"{"_id":"driver-1","email":"driver@example.com","fullName":"Sample Driver","phoneNumber":"1234567890","licenseNumber":"demo","experienceYears":2,"vehicleRegistration":"demo","category":"BLS","equipment":[],"createdAt":"2026-09-29T12:34:56Z"}"#.utf8)
        let driverProfile = try APIJSON.decoder().decode(DriverProfile.self, from: driver)
        precondition(driverProfile.id == "driver-1")
        precondition(abs(profile.createdAt.timeIntervalSince(driverProfile.createdAt) - 0.123) < 0.001,
                     "Both ISO formats must decode without losing fractional seconds")

        let invalid = Data(String(decoding: patient, as: UTF8.self).replacingOccurrences(of: "2026-09-29T12:34:56.123Z", with: "not-a-date").utf8)
        do {
            _ = try APIJSON.decoder().decode(UserProfile.self, from: invalid)
            fatalError("Invalid dates must not silently become current dates")
        } catch is DecodingError {
            print("PASS: MongoDB profile IDs, fractional/whole ISO dates, invalid date rejection")
        }
    }
}
