//
//  Cosmic_AlarmApp.swift
//  Cosmic Alarm
//

import SwiftUI
import FirebaseCore
import GoogleSignIn
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        FirebaseApp.configure()

        // Set up notification delegate
        UNUserNotificationCenter.current().delegate = self

        // Register notification categories for alarm actions
        let snoozeAction = UNNotificationAction(
            identifier: "SNOOZE_ACTION",
            title: "Snooze",
            options: []
        )
        let dismissAction = UNNotificationAction(
            identifier: "DISMISS_ACTION",
            title: "Dismiss",
            options: [.destructive]
        )
        let alarmCategory = UNNotificationCategory(
            identifier: "ALARM_CATEGORY",
            actions: [snoozeAction, dismissAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        UNUserNotificationCenter.current().setNotificationCategories([alarmCategory])

        return true
    }

    func application(
        _ app: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        return GIDSignIn.sharedInstance.handle(url)
    }

    // MARK: - UNUserNotificationCenterDelegate

    // Handle notification when app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let identifier = notification.request.identifier
        let userInfo = notification.request.content.userInfo

        if identifier == "cosmic_alarm" || identifier == "snooze_alarm" {
            // Trigger the alarm with soundId from notification
            NotificationCenter.default.post(
                name: .alarmTriggered,
                object: nil,
                userInfo: userInfo
            )
            // Don't show the banner since we're handling it in-app
            completionHandler([])
        } else {
            completionHandler([.banner, .sound])
        }
    }

    // Handle notification when user taps on it (app was in background or terminated)
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let identifier = response.notification.request.identifier
        let actionIdentifier = response.actionIdentifier
        let userInfo = response.notification.request.content.userInfo

        if identifier == "cosmic_alarm" || identifier == "snooze_alarm" {
            switch actionIdentifier {
            case "SNOOZE_ACTION":
                NotificationCenter.default.post(name: .alarmSnoozed, object: nil, userInfo: userInfo)
            case "DISMISS_ACTION", UNNotificationDismissActionIdentifier:
                NotificationCenter.default.post(name: .alarmDismissed, object: nil, userInfo: userInfo)
            default:
                // User tapped the notification - trigger alarm
                NotificationCenter.default.post(name: .alarmTriggered, object: nil, userInfo: userInfo)
            }
        }

        completionHandler()
    }
}

// MARK: - Notification Names
extension Notification.Name {
    static let alarmTriggered = Notification.Name("alarmTriggered")
    static let alarmSnoozed = Notification.Name("alarmSnoozed")
    static let alarmDismissed = Notification.Name("alarmDismissed")
}

@main
struct Cosmic_AlarmApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(appState)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    GIDSignIn.sharedInstance.handle(url)
                }
        }
    }
}
