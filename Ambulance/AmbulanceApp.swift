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
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ui-preview") { return }
        #endif
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        _ = ActivityNotificationService.shared
    }

    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--ui-preview") {
                    DebugDesignPreview()
                        .allowsHitTesting(false)
                } else {
                    RootView()
                }
                #else
                RootView()
                #endif
            }
            .tint(AppTheme.accent)
        }
    }
}
