//
//  AmbulanceApp.swift
//  Ambulance
//
//  Created by Karan Singh Manhas on 29/05/26.
//

import SwiftUI
import FirebaseCore

@main
struct AmbulanceApp: App {
    init() {
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
