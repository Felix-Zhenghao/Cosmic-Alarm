//
//  MainTabView.swift
//  Cosmic Alarm
//

import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack {
            switch appState.currentScreen {
            case .loading:
                // Loading screen while checking auth
                ZStack {
                    Color.black.ignoresSafeArea()
                    ProgressView()
                        .tint(.white)
                }

            case .login:
                LoginView()

            case .waiting:
                WaitingStateView()

            case .alarming:
                AlarmingStateView()

            case .rising:
                RisingStateView()

            case .settings:
                SettingsView()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: appState.currentScreen)
    }
}

#Preview {
    MainTabView()
        .environmentObject(AppState())
}
