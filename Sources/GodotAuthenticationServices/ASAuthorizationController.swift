//
//  ASAuthorizationController.swift
//  GodotApplePlugins
//
//  Created by Miguel de Icaza on 12/07/25.
//

import Foundation
import AuthenticationServices
import SwiftGodotRuntime
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

@Godot
class ASAuthorizationController: RefCounted, @unchecked Sendable {
    /// Can be either ASAuthorizationAppleIDCredential, ASPasswordCredential or nil for others
    @Signal("credential")
    var authorization_completed: SignalWithArguments<RefCounted?>
    
    @Signal("message")
    var authorization_failed: SignalWithArguments<String>

    var controller: AuthenticationServices.ASAuthorizationController?
    var proxy: Proxy?

    /// Optional nonce attached to `ASAuthorizationAppleIDRequest.nonce` on the next sign-in.
    /// Apple accepts any string; Firebase Auth and other OIDC backends expect the SHA-256 hash of a raw nonce.
    /// The value is cleared after each sign-in request, so a nonce is never sent twice.
    @Export
    var nonce: String = ""

    // maybe need to make this conform to ASAuthorizationControllerPresentationContextProviding
    // but I should add support for the DisplayServer's UIViewController extraction
    class Proxy: NSObject, ASAuthorizationControllerDelegate {
        weak var base: ASAuthorizationController?
        
        init(_ base: ASAuthorizationController) {
            self.base = base
        }

        @MainActor
        func authorizationController(controller: AuthenticationServices.ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
            guard let base else { return }
            
            if let appleIDCredential = authorization.credential as? AuthenticationServices.ASAuthorizationAppleIDCredential {
                let wrapped = ASAuthorizationAppleIDCredential(credential: appleIDCredential)
                base.authorization_completed.emit(wrapped)
            } else if let passwordCredential = authorization.credential as? AuthenticationServices.ASPasswordCredential {
                let wrapped = ASPasswordCredential(credential: passwordCredential)
                base.authorization_completed.emit(wrapped)
            } else {
                // Unknown credential type, might be the enterprise credential, but I dont think any games need that.
                base.authorization_completed.emit(nil)
            }
        }

        @MainActor
        func authorizationController(controller: AuthenticationServices.ASAuthorizationController, didCompleteWithError error: Error) {
            base?.authorization_failed.emit(error.localizedDescription)
        }
    }

    // The more specific version of it
    @Callable
    func signin_with_scopes(scopeStrings: VariantArray, requestNonce: String = "") {
        _perform_signin(requestedScopes: _parse_scopes(scopeStrings), requestNonce: _take_nonce(requestNonce))
    }

    // Just a general purpose easy-to-use version
    @Callable
    func signin(requestNonce: String = "") {
        _perform_signin(requestedScopes: [.fullName, .email], requestNonce: _take_nonce(requestNonce))
    }

    /// Returns the nonce for this request (the argument wins over the `nonce` property)
    /// and clears the property, so that a later sign-in does not reuse it.
    private func _take_nonce(_ requestNonce: String) -> String {
        let result = requestNonce.isEmpty ? nonce : requestNonce
        nonce = ""
        return result
    }

    private func _parse_scopes(_ scopeStrings: VariantArray) -> [ASAuthorization.Scope] {
        var requestedScopes: [ASAuthorization.Scope] = []
        for vscope in scopeStrings {
            guard let scope = String(vscope) else { continue }
            if scope == "email" {
                requestedScopes.append(.email)
            } else if scope == "full_name" {
                requestedScopes.append(.fullName)
            }
        }
        return requestedScopes
    }

    private func _perform_signin(requestedScopes: [ASAuthorization.Scope], requestNonce: String) {
        MainActor.assumeIsolated {
            let provider = ASAuthorizationAppleIDProvider()
            let request = provider.createRequest()
            request.requestedScopes = requestedScopes
            if !requestNonce.isEmpty {
                request.nonce = requestNonce
            }

            let controller = AuthenticationServices.ASAuthorizationController(authorizationRequests: [request])
            self.controller = controller

            let proxy = Proxy(self)
            self.proxy = proxy

            controller.delegate = proxy

            // Since most folks would use Godot, we might not need this
            // controller.presentationContextProvider = proxy

            controller.performRequests()
        }
    }
}
