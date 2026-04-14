//
//  WalletPassManager.swift
//  NusukModules-iOS
//
//  Created by Mohammed Mir on 11/12/2025.
//

import Foundation
import UIKit
import PassKit

public enum WalletPassError: Error {
    case invalidBase64
    case invalidPass
    case cannotPresent
}

public enum WalletPassAddResult {
    case added
    case cancelled
}

public final class WalletPassManager: NSObject {
    public static let shared = WalletPassManager()

    private let passLibrary = PKPassLibrary()

    // Configuration (override)
    private var overriddenBundleIdentifier: String?

    private var currentPass: PKPass?
    private var addPassCompletion: ((WalletPassAddResult) -> Void)?

    // MARK: - Configuration

    public func configure(bundleIdentifier: String) {
        overriddenBundleIdentifier = bundleIdentifier
    }


    private var bundlePassType: String {
        if let override = overriddenBundleIdentifier, !override.isEmpty {
            return "pass." + override
        }

        let identifier = Bundle.main.bundleIdentifier ?? "com.website_name.app_name.app_env"
        let base = identifier.hasSuffix(".app_name") ? identifier : "com.website_name.app_name.app_env"
        return "pass." + base
    }

    // MARK: - Check

    public func containsPass(serialNumber: String) -> Bool {
        passLibrary.pass(
            withPassTypeIdentifier: bundlePassType,
            serialNumber: serialNumber
        ) != nil
    }

    public func isPassAdded(_ pass: PKPass) -> Bool {
        passLibrary.containsPass(pass)
    }

    // MARK: - Remove

    public func removePass(serialNumber: String) {
        if let pass = passLibrary.pass(
            withPassTypeIdentifier: bundlePassType,
            serialNumber: serialNumber
        ) {
            passLibrary.removePass(pass)
        }
    }

    public func removePasses(serialNumbers: [String]) {
        serialNumbers.forEach { removePass(serialNumber: $0) }
    }

    // MARK: - Present AddPass

    public func presentAddPass(
        base64Pass: String,
        from presenter: UIViewController,
        completion: @escaping (WalletPassAddResult) -> Void
    ) throws {
        guard let data = Data(base64Encoded: base64Pass) else {
            throw WalletPassError.invalidBase64
        }

        let pass = try PKPass(data: data)

        guard let vc = PKAddPassesViewController(pass: pass) else {
            throw WalletPassError.cannotPresent
        }

        currentPass = pass
        addPassCompletion = completion

        vc.delegate = self
        presenter.present(vc, animated: true)
    }

    public func presentAddPassFromTopController(
        base64Pass: String,
        completion: @escaping (WalletPassAddResult) -> Void
    ) throws {
        guard let presenter = Self.topMostViewController() else {
            throw WalletPassError.cannotPresent
        }
        try presentAddPass(base64Pass: base64Pass, from: presenter, completion: completion)
    }

    private static func topMostViewController(
        from root: UIViewController? = UIApplication.shared
            .connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first?
            .rootViewController
    ) -> UIViewController? {
        if let nav = root as? UINavigationController {
            return topMostViewController(from: nav.visibleViewController)
        } else if let tab = root as? UITabBarController {
            return topMostViewController(from: tab.selectedViewController)
        } else if let presented = root?.presentedViewController {
            return topMostViewController(from: presented)
        }
        return root
    }
}

// MARK: - PKAddPassesViewControllerDelegate

extension WalletPassManager: PKAddPassesViewControllerDelegate {

    public func addPassesViewControllerDidFinish(_ controller: PKAddPassesViewController) {
        let pass = currentPass
        let completion = addPassCompletion

        currentPass = nil
        addPassCompletion = nil

        controller.dismiss(animated: true) { [weak self] in
            guard let self = self,
                  let pass = pass,
                  let completion = completion else { return }

            if self.passLibrary.containsPass(pass) {
                completion(.added)
            } else {
                completion(.cancelled)
            }
        }
    }
}
