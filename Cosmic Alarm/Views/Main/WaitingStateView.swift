//
//  WaitingStateView.swift
//  Cosmic Alarm
//

import SwiftUI

struct WaitingStateView: View {
    @EnvironmentObject var appState: AppState
    @State private var showTimePicker = false
    @State private var showSettings = false
    @State private var showArchive = false
    @State private var selectedTime = Date()
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Full-screen background image
                backgroundImageView(size: geometry.size)

                // Dark gradient overlay for readability
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.3),
                        Color.black.opacity(0.1),
                        Color.black.opacity(0.4),
                        Color.black.opacity(0.7)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                // Top bar with profile button
                VStack {
                    HStack {
                        Spacer()
                        CosmicIconButton("person.fill", size: 40) {
                            showSettings = true
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                    Spacer()
                }

                // Bottom content
                VStack {
                    Spacer()

                    if let settings = appState.currentUser?.settings, settings.alarmEnabled {
                        // Alarm set view
                        alarmSetView(settings: settings)
                    } else {
                        // Add alarm button
                        addAlarmButton
                    }

                    Spacer()
                        .frame(height: 120)
                }
            }
            .gesture(
                DragGesture()
                    .onChanged { value in
                        if value.translation.width < 0 {
                            dragOffset = value.translation.width
                        }
                    }
                    .onEnded { value in
                        if value.translation.width < -100 {
                            showArchive = true
                        }
                        dragOffset = 0
                    }
            )
        }
        .sheet(isPresented: $showTimePicker) {
            TimePickerSheet(selectedTime: $selectedTime) {
                Task {
                    try? await appState.setAlarm(time: selectedTime)
                }
                showTimePicker = false
            }
            .presentationDetents([.medium])
        }
        .fullScreenCover(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showArchive) {
            ArchiveView()
        }
        .onAppear {
            // Auto-show time picker after alarm flow completes
            if appState.shouldShowSetAlarm {
                appState.shouldShowSetAlarm = false
                showTimePicker = true
            }
        }
        .onChange(of: appState.shouldShowSetAlarm) { _, shouldShow in
            if shouldShow {
                appState.shouldShowSetAlarm = false
                showTimePicker = true
            }
        }
    }

    private func backgroundImageView(size: CGSize) -> some View {
        // Get the full screen size including safe areas
        let screenBounds = UIScreen.main.bounds

        return Group {
            if let entry = appState.currentCosmosEntry {
                // Full-screen cosmos image
                AsyncImageView(url: entry.effectiveImageUrl)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: screenBounds.width, height: screenBounds.height)
                    .clipped()
            } else {
                // Placeholder cosmic background
                LinearGradient(
                    colors: [
                        Color(hex: "1a1a3e"),
                        Color(hex: "2d1b4e"),
                        Color(hex: "0d0d1a")
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .overlay(
                    Image(systemName: "sparkles")
                        .font(.system(size: 80))
                        .foregroundColor(CosmicTheme.Colors.purple.opacity(0.3))
                )
            }
        }
        .frame(width: screenBounds.width, height: screenBounds.height)
        .ignoresSafeArea()
    }

    private var addAlarmButton: some View {
        Button {
            showTimePicker = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "alarm")
                    .font(.system(size: 18, weight: .medium))
                Text("Add Alarm")
                    .font(CosmicTheme.Typography.bodyMedium())
            }
            .foregroundColor(CosmicTheme.Colors.textPrimary)
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background(CosmicTheme.Colors.cardBackground.opacity(0.9))
            .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
        }
    }

    private func alarmSetView(settings: UserSettings) -> some View {
        VStack(spacing: 8) {
            // Show different label when snoozed
            Text(appState.alarmService.isSnoozed ? "SNOOZED" : "INCOMING ALARM")
                .font(CosmicTheme.Typography.label())
                .foregroundColor(appState.alarmService.isSnoozed ? CosmicTheme.Colors.starYellow : CosmicTheme.Colors.textSecondary)
                .tracking(2)

            // Show snooze end time when snoozed, otherwise show alarm time
            if appState.alarmService.isSnoozed, let snoozeEndTime = appState.alarmService.snoozeEndTime {
                Text(formatTime(snoozeEndTime))
                    .font(CosmicTheme.Typography.time(56))
                    .foregroundColor(CosmicTheme.Colors.textPrimary)

                Text(formatAMPM(snoozeEndTime))
                    .font(CosmicTheme.Typography.body(18))
                    .foregroundColor(CosmicTheme.Colors.textSecondary)
            } else if let alarmTime = settings.alarmTime {
                Text(formatTime(alarmTime))
                    .font(CosmicTheme.Typography.time(56))
                    .foregroundColor(CosmicTheme.Colors.textPrimary)

                Text(formatAMPM(alarmTime))
                    .font(CosmicTheme.Typography.body(18))
                    .foregroundColor(CosmicTheme.Colors.textSecondary)
            }

            Spacer().frame(height: 24)

            // Swipe to cancel
            VStack(spacing: 4) {
                Text("SWIPE TO CANCEL")
                    .font(CosmicTheme.Typography.caption())
                    .foregroundColor(CosmicTheme.Colors.textMuted)
                    .tracking(1)

                Image(systemName: "chevron.up")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(CosmicTheme.Colors.textMuted)
            }
            .gesture(
                DragGesture(minimumDistance: 50)
                    .onEnded { value in
                        if value.translation.height < -50 {
                            Task {
                                try? await appState.cancelAlarm()
                            }
                        }
                    }
            )
        }
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "hh:mm"
        return formatter.string(from: date)
    }

    private func formatAMPM(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "a"
        return formatter.string(from: date)
    }
}

struct TimePickerSheet: View {
    @Binding var selectedTime: Date
    let onSet: () -> Void
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                DatePicker(
                    "Alarm Time",
                    selection: $selectedTime,
                    displayedComponents: .hourAndMinute
                )
                .datePickerStyle(.wheel)
                .labelsHidden()

                CosmicButton("Set Alarm", icon: "alarm") {
                    onSet()
                }
                .padding(.horizontal, 24)

                Spacer()
            }
            .padding(.top, 24)
            .background(CosmicTheme.Colors.background.ignoresSafeArea())
            .navigationTitle("Set Alarm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(CosmicTheme.Colors.textSecondary)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

#Preview {
    WaitingStateView()
        .environmentObject(AppState())
}
