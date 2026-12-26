//
//  SceneDelegate.swift
//  Neuroline
//
//  Created by Vinit Srivastva on 28/04/26.
//

import UIKit
import SwiftUI

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?


    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UIHostingController(rootView: AppLaunchRootView())
        self.window = window
        window.makeKeyAndVisible()

        Task { @MainActor in
            if let url = connectionOptions.urlContexts.first?.url {
                if CaptureNavigationStore.shared.handleDeepLink(url) {
                    // Capture tab + voice orb.
                } else if let payloadId = ShareImportDeepLink.payloadId(from: url) {
                    ShareImportCoordinator.shared.presentPayload(id: payloadId)
                } else if let thoughtId = ThoughtDeepLink.thoughtId(from: url) {
                    NotificationRoutingStore.shared.handleThoughtOpen(
                        id: thoughtId,
                        action: ThoughtDeepLink.action(from: url)
                    )
                }
            }
            if let response = connectionOptions.notificationResponse {
                let userInfo = response.notification.request.content.userInfo
                if let thoughtId = AppServices.shared.reminderNotificationService.thoughtId(from: userInfo) {
                    NotificationRoutingStore.shared.handleThoughtOpen(id: thoughtId)
                } else if let payload = NotificationRoutePayload(userInfo: userInfo) {
                    let isPro = UserDefaults.standard.bool(forKey: "neuroline.isPro")
                    NotificationRoutingStore.shared.handleNotificationPayload(payload, isPro: isPro)
                }
            }
            ShareImportCoordinator.shared.consumeQueuedPayloadIfNeeded()
            CaptureNavigationStore.shared.consumePendingKeyboardCapture()
        }
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url else { return }
        if CaptureNavigationStore.shared.handleDeepLink(url) {
            return
        }
        if let thoughtId = ThoughtDeepLink.thoughtId(from: url) {
            Task { @MainActor in
                NotificationRoutingStore.shared.handleThoughtOpen(
                    id: thoughtId,
                    action: ThoughtDeepLink.action(from: url)
                )
            }
            return
        }
        guard let payloadId = ShareImportDeepLink.payloadId(from: url) else { return }
        Task { @MainActor in
            ShareImportCoordinator.shared.presentPayload(id: payloadId)
        }
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        // Called as the scene is being released by the system.
        // This occurs shortly after the scene enters the background, or when its session is discarded.
        // Release any resources associated with this scene that can be re-created the next time the scene connects.
        // The scene may re-connect later, as its session was not necessarily discarded (see `application:didDiscardSceneSessions` instead).
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // Called when the scene has moved from an inactive state to an active state.
        // Use this method to restart any tasks that were paused (or not yet started) when the scene was inactive.
        Task { @MainActor in
            ShareImportCoordinator.shared.consumeQueuedPayloadIfNeeded()
            CaptureNavigationStore.shared.consumePendingKeyboardCapture()
            if let thoughtId = await AppServices.shared.thoughtRemindMeService.consumePendingRemindLater() {
                NotificationRoutingStore.shared.handleThoughtOpen(id: thoughtId, action: "remind")
            }
            await AppServices.shared.thoughtRemindMeService.consumePendingCompletedLiveActivity()
            await AppServices.shared.thoughtRemindMeService.reconcileLiveActivities()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                ShareImportCoordinator.shared.consumeQueuedPayloadIfNeeded()
                CaptureNavigationStore.shared.consumePendingKeyboardCapture()
            }
        }
    }

    func sceneWillResignActive(_ scene: UIScene) {
        // Called when the scene will move from an active state to an inactive state.
        // This may occur due to temporary interruptions (ex. an incoming phone call).
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        // Called as the scene transitions from the background to the foreground.
        // Use this method to undo the changes made on entering the background.
        Task { @MainActor in
            await RemoteConfigService.shared.refreshIfStaleForForeground()
        }
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        // Called as the scene transitions from the foreground to the background.
        // Use this method to save data, release shared resources, and store enough scene-specific state information
        // to restore the scene back to its current state.

        // Save changes in the application's managed object context when the application transitions to the background.
        (UIApplication.shared.delegate as? AppDelegate)?.saveContext()
    }


}

