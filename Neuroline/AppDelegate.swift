//
//  AppDelegate.swift
//  Neuroline
//
//  Created by Vinit Srivastva on 28/04/26.
//

import UIKit
import CoreData
import UserNotifications
#if canImport(RevenueCat)
import RevenueCat
#endif

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    private let firebaseConfigured: Bool

    override init() {
        // Configure before any Firebase subsystem (Crashlytics, Remote Config) can initialize.
        firebaseConfigured = FirebaseBootstrap.configureIfPlistPresent()
        super.init()
    }

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        CrashReportingService.shared.configure(firebaseIsConfigured: firebaseConfigured)
        AnalyticsService.shared.configure(firebaseIsConfigured: firebaseConfigured)
        AnalyticsService.shared.logAppOpen()

        Task { @MainActor in
            RemoteConfigService.shared.configureLocalDefaultsOnly()
            if firebaseConfigured {
                RemoteConfigService.shared.configureFirebaseSubsystemIfAvailable()
            }
            await RemoteConfigService.shared.fetchAndActivate()
        }

        let isPro = UserDefaults.standard.bool(forKey: "neuroline.isPro")
        CrashReportingService.shared.setUserPlan(isPro ? "pro" : "free")
        CrashReportingService.shared.setOnboardingCompleted(UserDefaults.standard.bool(forKey: OnboardingStateStore.key))
        CrashReportingService.shared.setAppState(isPro ? "pro" : "free")
        CrashReportingService.shared.setLastScreen("splash")

        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { _ in
            CrashReportingService.shared.setMemoryWarningSeen(true)
            CrashReportingService.shared.log("memory_warning_received")
        }

        #if canImport(RevenueCat)
        Purchases.logLevel = .warn
        let revenueCatKey = (Bundle.main.object(forInfoDictionaryKey: "REVENUECAT_API_KEY") as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !revenueCatKey.isEmpty {
            Purchases.configure(withAPIKey: revenueCatKey)
            Task { @MainActor in
                await syncProStatusFromRevenueCat()
            }
        } else {
            #if DEBUG
            print("[RevenueCat] Missing REVENUECAT_API_KEY in Info.plist.")
            #endif
        }
        #endif

        UNUserNotificationCenter.current().delegate = self
        Task { @MainActor in
            AppServices.shared.reminderNotificationService.registerNotificationCategories()
            await NotificationManager.shared.rescheduleAllFromSettings()
        }
        return true
    }

    /// Share extensions open `neuroline://import?...` on the host process; some builds deliver it here instead of `SceneDelegate`.
    func application(_ application: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        if CaptureNavigationStore.shared.handleDeepLink(url) {
            return true
        }
        if let thoughtId = ThoughtDeepLink.thoughtId(from: url) {
            Task { @MainActor in
                NotificationRoutingStore.shared.handleThoughtOpen(
                    id: thoughtId,
                    action: ThoughtDeepLink.action(from: url)
                )
            }
            return true
        }
        guard let payloadId = ShareImportDeepLink.payloadId(from: url) else { return false }
        Task { @MainActor in
            ShareImportCoordinator.shared.presentPayload(id: payloadId)
        }
        return true
    }

    // MARK: UISceneSession Lifecycle

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Called when a new scene session is being created.
        // Use this method to select a configuration to create the new scene with.
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        // Called when the user discards a scene session.
        // If any sessions were discarded while the application was not running, this will be called shortly after application:didFinishLaunchingWithOptions.
        // Use this method to release any resources that were specific to the discarded scenes, as they will not return.
    }

    // MARK: - Core Data stack

    lazy var persistentContainer: NSPersistentContainer = {
        /*
         The persistent container for the application. This implementation
         creates and returns a container, having loaded the store for the
         application to it. This property is optional since there are legitimate
         error conditions that could cause the creation of the store to fail.
        */
        let container = NSPersistentContainer(name: "Neuroline")
        container.loadPersistentStores(completionHandler: { (storeDescription, error) in
            if let error = error as NSError? {
                // Replace this implementation with code to handle the error appropriately.
                // fatalError() causes the application to generate a crash log and terminate. You should not use this function in a shipping application, although it may be useful during development.
                 
                /*
                 Typical reasons for an error here include:
                 * The parent directory does not exist, cannot be created, or disallows writing.
                 * The persistent store is not accessible, due to permissions or data protection when the device is locked.
                 * The device is out of space.
                 * The store could not be migrated to the current model version.
                 Check the error message to determine what the actual problem was.
                 */
                fatalError("Unresolved error \(error), \(error.userInfo)")
            }
        })
        return container
    }()

    // MARK: - Core Data Saving support

    func saveContext () {
        let context = persistentContainer.viewContext
        if context.hasChanges {
            do {
                try context.save()
            } catch {
                // Replace this implementation with code to handle the error appropriately.
                // fatalError() causes the application to generate a crash log and terminate. You should not use this function in a shipping application, although it may be useful during development.
                let nserror = error as NSError
                fatalError("Unresolved error \(nserror), \(nserror.userInfo)")
            }
        }
    }

}

extension AppDelegate: UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        Task { @MainActor in
            let userInfo = response.notification.request.content.userInfo
            let action = response.actionIdentifier
            let thoughtId = AppServices.shared.reminderNotificationService.thoughtId(from: userInfo)

            if let thoughtId {
                switch action {
                case ReminderNotificationService.doneActionIdentifier:
                    await AppServices.shared.thoughtRemindMeService.handleDone(thoughtId: thoughtId)
                case ReminderNotificationService.snoozeActionIdentifier:
                    await AppServices.shared.thoughtRemindMeService.handleSnooze(thoughtId: thoughtId)
                default:
                    NotificationRoutingStore.shared.handleThoughtOpen(id: thoughtId)
                }
            } else if let payload = NotificationRoutePayload(userInfo: userInfo) {
                let isPro = UserDefaults.standard.bool(forKey: "neuroline.isPro")
                NotificationRoutingStore.shared.handleNotificationPayload(payload, isPro: isPro)
            }
            completionHandler()
        }
    }
}

#if canImport(RevenueCat)
private extension AppDelegate {
    func syncProStatusFromRevenueCat() async {
        do {
            let info = try await Purchases.shared.customerInfo()
            let entitlementIdentifiers = ["Neuroline Pro", "neuroline_pro"]
            let hasNamedEntitlement = entitlementIdentifiers.contains { key in
                info.entitlements[key]?.isActive == true
            }
            let hasAnyActiveEntitlement = !info.entitlements.active.isEmpty
            let isActive = hasNamedEntitlement || hasAnyActiveEntitlement
            UserDefaults.standard.set(isActive, forKey: "neuroline.isPro")
        } catch {
            #if DEBUG
            print("[RevenueCat] Failed to sync subscription at launch: \(error.localizedDescription)")
            #endif
            CrashReportingService.shared.recordNonFatal(
                error,
                context: ["feature": "subscription", "stage": "launch_sync"]
            )
        }
    }
}
#endif

