//
//  AlarmService.swift
//  Cosmic Alarm
//
//  Uses silent audio loop trick to keep app alive in background for reliable alarms.
//

import Foundation
import UserNotifications
import AVFoundation
import UIKit

class AlarmService: ObservableObject {
    static let shared = AlarmService()

    @Published var isAlarming = false
    @Published var isSnoozed = false
    @Published var snoozeEndTime: Date?

    // Alarm audio player
    private var audioPlayer: AVAudioPlayer?
    private var fadeTimer: Timer?
    private var autoSnoozeTimer: Timer?
    private var currentSoundId: String?

    // Background keep-alive components
    private var silentAudioEngine: AVAudioEngine?
    private var silentPlayerNode: AVAudioPlayerNode?
    private var alarmCheckTimer: Timer?
    private var scheduledAlarmTime: Date?
    private var scheduledSoundId: String?
    private var isBackgroundKeepAliveActive = false

    // Constants
    static let snoozeDuration: TimeInterval = 561 // 9 minutes 21 seconds
    static let autoSnoozeTimeout: TimeInterval = 300 // 5 minutes
    static let audioFadeInDuration: TimeInterval = 12 // seconds
    static let audioFadeOutDuration: TimeInterval = 2 // seconds
    static let alarmCheckInterval: TimeInterval = 1 // Check every second

    private init() {
        setupAudioSession()
        requestNotificationPermission()
        setupSilentAudioEngine()
        setupAudioInterruptionHandling()
        setupAppLifecycleObservers()
    }

    // MARK: - App Lifecycle & Audio Interruption Handling

    private func setupAppLifecycleObservers() {
        // Restart background keep-alive when app becomes active
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleAppBecameActive()
        }

        // Handle app entering background
        NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleAppEnteredBackground()
        }
    }

    private func setupAudioInterruptionHandling() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleAudioInterruption(notification)
        }
    }

    private func handleAppBecameActive() {
        // If we have a scheduled alarm and we're not currently alarming, ensure keep-alive is running
        if scheduledAlarmTime != nil && !isAlarming {
            if !isBackgroundKeepAliveActive {
                setupSilentAudioEngine() // Recreate engine if needed
                startBackgroundKeepAlive()
                startAlarmMonitor()
                print("App became active - restarted background keep-alive")
            }
        }
    }

    private func handleAppEnteredBackground() {
        // Ensure keep-alive is running when entering background
        if scheduledAlarmTime != nil && !isAlarming {
            if !isBackgroundKeepAliveActive {
                startBackgroundKeepAlive()
                print("App entered background - ensured background keep-alive is running")
            }
        }
    }

    private func handleAudioInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }

        switch type {
        case .began:
            // Audio was interrupted (e.g., phone call)
            print("Audio interrupted")

        case .ended:
            // Interruption ended, restart if needed
            if let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt {
                let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                if options.contains(.shouldResume) {
                    // Restart background keep-alive if we have a scheduled alarm
                    if scheduledAlarmTime != nil && !isAlarming && !isBackgroundKeepAliveActive {
                        setupSilentAudioEngine()
                        startBackgroundKeepAlive()
                        print("Audio interruption ended - restarted background keep-alive")
                    }
                }
            }

        @unknown default:
            break
        }
    }

    /// Call this when app launches to restore alarm state if needed
    func restoreAlarmStateIfNeeded(alarmTime: Date?, soundId: String?, alarmEnabled: Bool) {
        guard alarmEnabled, let time = alarmTime else {
            // No alarm to restore
            return
        }

        scheduledAlarmTime = time
        scheduledSoundId = soundId

        // Start background keep-alive
        startBackgroundKeepAlive()
        startAlarmMonitor()

        print("Restored alarm state for \(time)")
    }

    // MARK: - Audio Session Setup

    private func setupAudioSession() {
        do {
            // Use .playback category to allow background audio
            // .mixWithOthers allows silent audio to play alongside user's music
            try AVAudioSession.sharedInstance().setCategory(
                .playback,
                mode: .default,
                options: [.mixWithOthers]
            )
        } catch {
            print("Failed to setup audio session: \(error)")
        }
    }

    private func setupAudioSessionForAlarm() {
        do {
            // Switch to .duckOthers when actual alarm plays
            try AVAudioSession.sharedInstance().setCategory(
                .playback,
                mode: .default,
                options: [.duckOthers]
            )
        } catch {
            print("Failed to setup alarm audio session: \(error)")
        }
    }

    /// Activate audio session
    private func activateAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setActive(true, options: [])
        } catch {
            print("Failed to activate audio session: \(error)")
        }
    }

    /// Deactivate audio session when alarm stops
    private func deactivateAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        } catch {
            print("Failed to deactivate audio session: \(error)")
        }
    }

    // MARK: - Silent Audio Engine (Background Keep-Alive)

    private func setupSilentAudioEngine() {
        silentAudioEngine = AVAudioEngine()
        silentPlayerNode = AVAudioPlayerNode()

        guard let engine = silentAudioEngine, let playerNode = silentPlayerNode else { return }

        engine.attach(playerNode)

        // Connect player to main mixer at very low volume
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
        engine.connect(playerNode, to: engine.mainMixerNode, format: format)

        // Set mixer volume to nearly silent
        engine.mainMixerNode.outputVolume = 0.01
    }

    private func createSilentBuffer() -> AVAudioPCMBuffer? {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
        // Create 1 second of silence
        let frameCount = AVAudioFrameCount(44100)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            return nil
        }
        buffer.frameLength = frameCount
        // Buffer is already filled with zeros (silence)
        return buffer
    }

    /// Start silent audio loop to keep app alive in background
    func startBackgroundKeepAlive() {
        guard !isBackgroundKeepAliveActive else { return }

        activateAudioSession()

        // Always recreate engine to ensure clean state
        setupSilentAudioEngine()

        guard let engine = silentAudioEngine,
              let playerNode = silentPlayerNode,
              let buffer = createSilentBuffer() else {
            print("Failed to create silent audio components")
            return
        }

        do {
            try engine.start()

            // Schedule silent buffer to loop continuously
            playerNode.scheduleBuffer(buffer, at: nil, options: .loops)
            playerNode.play()

            isBackgroundKeepAliveActive = true
            print("Background keep-alive started")
        } catch {
            print("Failed to start silent audio engine: \(error)")
        }
    }

    /// Stop silent audio loop
    func stopBackgroundKeepAlive() {
        guard isBackgroundKeepAliveActive else { return }

        silentPlayerNode?.stop()
        silentAudioEngine?.stop()

        // Clear references so they get recreated fresh next time
        silentPlayerNode = nil
        silentAudioEngine = nil
        isBackgroundKeepAliveActive = false

        print("Background keep-alive stopped")
    }

    // MARK: - Alarm Time Monitor

    private func startAlarmMonitor() {
        stopAlarmMonitor()

        // Check alarm time every second
        alarmCheckTimer = Timer.scheduledTimer(withTimeInterval: Self.alarmCheckInterval, repeats: true) { [weak self] _ in
            self?.checkAlarmTime()
        }

        // Make sure timer runs in background
        RunLoop.current.add(alarmCheckTimer!, forMode: .common)
    }

    private func stopAlarmMonitor() {
        alarmCheckTimer?.invalidate()
        alarmCheckTimer = nil
    }

    private func checkAlarmTime() {
        guard let alarmTime = scheduledAlarmTime else { return }

        let now = Date()
        let calendar = Calendar.current

        let alarmComponents = calendar.dateComponents([.hour, .minute], from: alarmTime)
        let nowComponents = calendar.dateComponents([.hour, .minute, .second], from: now)

        // Check if current time matches alarm time (within the first second of the minute)
        if alarmComponents.hour == nowComponents.hour &&
           alarmComponents.minute == nowComponents.minute &&
           nowComponents.second == 0 {

            // Trigger the alarm!
            DispatchQueue.main.async { [weak self] in
                guard let self = self, !self.isAlarming else { return }
                self.triggerAlarmFromBackground()
            }
        }

        // Also check for snooze end time
        if let snoozeEnd = snoozeEndTime, isSnoozed {
            if now >= snoozeEnd {
                DispatchQueue.main.async { [weak self] in
                    guard let self = self, !self.isAlarming else { return }
                    self.isSnoozed = false
                    self.snoozeEndTime = nil
                    self.triggerAlarmFromBackground()
                }
            }
        }
    }

    private func triggerAlarmFromBackground() {
        // Switch audio session for alarm
        setupAudioSessionForAlarm()

        // Use currentSoundId if set (from previous alarm/snooze), otherwise use scheduledSoundId
        let soundId = currentSoundId ?? scheduledSoundId

        // Post notification to trigger alarm UI
        NotificationCenter.default.post(
            name: .alarmTriggered,
            object: nil,
            userInfo: soundId != nil ? ["soundId": soundId!] : nil
        )
    }

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                print("Notification permission error: \(error)")
            }
        }
    }

    // MARK: - Alarm Scheduling

    func scheduleAlarm(at time: Date, soundId: String) {
        cancelAllAlarms()

        // Store alarm info for background monitoring
        scheduledAlarmTime = time
        scheduledSoundId = soundId

        // Schedule notification as backup (in case background audio is interrupted)
        let content = UNMutableNotificationContent()
        content.title = "Cosmic Alarm"
        content.body = "A new cosmos awaits you"
        content.categoryIdentifier = "ALARM_CATEGORY"
        content.userInfo = ["soundId": soundId]
        content.sound = UNNotificationSound.default
        content.interruptionLevel = .timeSensitive

        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute], from: time)

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)

        let request = UNNotificationRequest(
            identifier: "cosmic_alarm",
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Failed to schedule alarm: \(error)")
            }
        }

        // Start background keep-alive and alarm monitor
        startBackgroundKeepAlive()
        startAlarmMonitor()

        print("Alarm scheduled for \(time), background keep-alive active")
    }

    func cancelAllAlarms() {
        // Stop background components
        stopAlarmMonitor()
        stopBackgroundKeepAlive()

        // Clear scheduled alarm info
        scheduledAlarmTime = nil
        scheduledSoundId = nil
        isSnoozed = false
        snoozeEndTime = nil

        // Cancel notifications
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["cosmic_alarm", "snooze_alarm"])
        stopAlarm()

        // Reset audio session
        setupAudioSession()

        print("All alarms cancelled, background keep-alive stopped")
    }

    // MARK: - Alarm Triggering

    func triggerAlarm(soundId: String) {
        // Stop silent audio before playing actual alarm
        stopBackgroundKeepAlive()

        // Switch to alarm audio session
        setupAudioSessionForAlarm()

        isAlarming = true
        isSnoozed = false
        currentSoundId = soundId

        playAlarmSound(soundId: soundId, fadeIn: true)
        startAutoSnoozeTimer()

        // Haptic feedback
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
    }

    func snoozeAlarm() {
        stopAlarm()
        isSnoozed = true
        isAlarming = false

        let snoozeEnd = Date().addingTimeInterval(Self.snoozeDuration)
        snoozeEndTime = snoozeEnd

        // Schedule snooze notification as backup
        let content = UNMutableNotificationContent()
        content.title = "Cosmic Alarm"
        content.body = "Time to rise and shine"
        content.categoryIdentifier = "ALARM_CATEGORY"

        if let soundId = currentSoundId {
            content.userInfo = ["soundId": soundId]
        }

        content.sound = UNNotificationSound.default
        content.interruptionLevel = .timeSensitive

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: Self.snoozeDuration, repeats: false)

        let request = UNNotificationRequest(
            identifier: "snooze_alarm",
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request)

        // Restart background keep-alive for snooze monitoring
        setupAudioSession() // Reset to mixWithOthers
        startBackgroundKeepAlive()
        startAlarmMonitor() // Ensure monitor is running for snooze check

        print("Alarm snoozed until \(snoozeEnd)")
    }

    func dismissAlarm() {
        stopAlarm()
        isAlarming = false
        isSnoozed = false
        snoozeEndTime = nil

        // Restart background keep-alive if there's still a scheduled alarm
        if scheduledAlarmTime != nil {
            setupAudioSession() // Reset to mixWithOthers
            startBackgroundKeepAlive()
            print("Alarm dismissed, background keep-alive restarted for next occurrence")
        }
    }

    func stopAlarm() {
        fadeOutAndStop()
        autoSnoozeTimer?.invalidate()
        autoSnoozeTimer = nil
    }

    // MARK: - Audio

    private func playAlarmSound(soundId: String, fadeIn: Bool) {
        var soundURL: URL?

        // Local audio file
        if soundId.starts(with: "local_") {
            let localId = soundId.replacingOccurrences(of: "local_", with: "")
            if let localAsset = LocalAudioManager.shared.getLocalAssets().first(where: { $0.id == localId }) {
                soundURL = LocalAudioManager.shared.getLocalFileURL(fileName: localAsset.fileName)
            }
        }

        // Fall back to first available local sound if no valid URL found
        if soundURL == nil {
            if let firstAsset = LocalAudioManager.shared.getLocalAssets().first {
                soundURL = LocalAudioManager.shared.getLocalFileURL(fileName: firstAsset.fileName)
            }
        }

        guard let url = soundURL else {
            print("No alarm sound available - please upload a sound")
            return
        }

        // Activate audio session for background playback
        activateAudioSession()

        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.numberOfLoops = -1 // Loop indefinitely

            if fadeIn {
                audioPlayer?.volume = 0
                audioPlayer?.play()
                fadeInAudio()
            } else {
                audioPlayer?.volume = 1.0
                audioPlayer?.play()
            }
        } catch {
            print("Failed to play alarm sound: \(error)")
        }
    }

    private func fadeInAudio() {
        let steps = 30
        let stepDuration = Self.audioFadeInDuration / Double(steps)
        let volumeStep: Float = 1.0 / Float(steps)

        var currentStep = 0

        fadeTimer?.invalidate()
        fadeTimer = Timer.scheduledTimer(withTimeInterval: stepDuration, repeats: true) { [weak self] timer in
            currentStep += 1
            self?.audioPlayer?.volume = volumeStep * Float(currentStep)

            if currentStep >= steps {
                timer.invalidate()
                self?.audioPlayer?.volume = 1.0
            }
        }
    }

    private func fadeOutAndStop() {
        guard let player = audioPlayer, player.isPlaying else {
            // Only deactivate if background keep-alive is not active
            if !isBackgroundKeepAliveActive {
                deactivateAudioSession()
            }
            return
        }

        let steps = 10
        let stepDuration = Self.audioFadeOutDuration / Double(steps)
        let volumeStep = player.volume / Float(steps)

        var currentStep = 0

        fadeTimer?.invalidate()
        fadeTimer = Timer.scheduledTimer(withTimeInterval: stepDuration, repeats: true) { [weak self] timer in
            currentStep += 1
            self?.audioPlayer?.volume = max(0, (self?.audioPlayer?.volume ?? 0) - volumeStep)

            if currentStep >= steps {
                timer.invalidate()
                self?.audioPlayer?.stop()
                self?.audioPlayer = nil
                // Only deactivate if background keep-alive is not active
                if self?.isBackgroundKeepAliveActive != true {
                    self?.deactivateAudioSession()
                }
            }
        }
    }

    // MARK: - Auto Snooze

    private func startAutoSnoozeTimer() {
        autoSnoozeTimer?.invalidate()
        autoSnoozeTimer = Timer.scheduledTimer(withTimeInterval: Self.autoSnoozeTimeout, repeats: false) { [weak self] _ in
            self?.snoozeAlarm()
        }
    }

    // MARK: - Utility

    func formattedSnoozeTimeRemaining() -> String? {
        guard let endTime = snoozeEndTime else { return nil }

        let remaining = endTime.timeIntervalSince(Date())
        guard remaining > 0 else { return nil }

        let minutes = Int(remaining) / 60
        let seconds = Int(remaining) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
