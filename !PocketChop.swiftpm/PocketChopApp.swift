// ============================================================
// PocketChopApp.swift
// Shows OnboardingView on the very first launch.
// @AppStorage("hasSeenOnboarding") persists the flag across
// sessions so the onboarding never appears again after the
// user taps GET STARTED or SKIP.
// ============================================================

import SwiftUI

@main
struct PocketChopApp: App {
    /// Renamed key so onboarding appears once for this version.
    @AppStorage("hasSeenOnboarding_v1") private var hasSeenOnboarding = false
    
    var body: some Scene {
        WindowGroup {
            if hasSeenOnboarding {
                ContentView()
                    .preferredColorScheme(.dark)
            } else {
                OnboardingView()
                    .preferredColorScheme(.dark)
            }
        }
    }
}
