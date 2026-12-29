//
//  StoreKitManager.swift
//  GodotApplePlugins
//
//  Created by Miguel de Icaza on 11/21/25.
//

@preconcurrency import SwiftGodotRuntime
import StoreKit

@Godot
public class StoreKitManager: RefCounted, @unchecked Sendable {
    // [StoreProduct], StoreKitStatus
    @Signal("products", "status") var products_request_completed: SignalWithArguments<TypedArray<StoreProduct?>, Int>
    // StoreTransaction, StoreKitStatus, error message
    @Signal("transaction", "status", "message") var purchase_completed: SignalWithArguments<StoreTransaction?, Int, String>
    // StoreTransaction
    @Signal("transaction") var transaction_updated: SignalWithArguments<StoreTransaction?>
    @Signal("transaction", "verification_error") var unverified_transaction_updated: SignalWithArguments<StoreTransaction?, Int>
    @Signal("entitlements") var current_entitlements_fetch_completed: SignalWithArguments<TypedArray<StoreTransaction?>>

    // StoreProduct
    @Signal("product") var purchase_intent: SignalWithArguments<StoreProduct?>

    // StoreKitStatus, error_message (empty on success)
    @Signal("status", "message") var restore_completed: SignalWithArguments<Int, String>

    // This is only raised for verified results
    @Signal("status") var supscription_update: SignalWithArguments<StoreSubscriptionInfoStatus?>

    public enum StoreKitStatus: Int, CaseIterable {
        case OK
        /// Invalid product, the StoreProduct does not contains a valid product
        case INVALID_PRODUCT
        /// The oepration was canceled
        case CANCELLED

        case UNVERIFIED_TRANSACTION

        case USER_CANCELLED

        case PURCHASE_PENDING

        case UNKNOWN_STATUS
    }
    private var updatesTask: Task<Void, Never>?
    private var unfinishedTask: Task<Void, Never>?
    private var subscriptionTask: Task<Void, Never>?
    private var intentsTask: Task<Void, Never>?

    required init(_ context: InitContext) {
        super.init(context)
    }
    
    deinit {
        updatesTask?.cancel()
        unfinishedTask?.cancel()
        intentsTask?.cancel()
        subscriptionTask?.cancel()
    }

    var started = false

    @Callable
    func start() {
        if started { return }
        started = true
        startTransactionListener()
        startPurchaseIntentListener()
        fetch_unfinished_transactions()
    }

    func stop() {
        guard started else { return }
        updatesTask?.cancel()
        unfinishedTask?.cancel()
        intentsTask?.cancel()
        subscriptionTask?.cancel()
        subscriptionTask = nil
        updatesTask = nil
        unfinishedTask = nil
        intentsTask = nil
        started = false
    }

    private func startTransactionListener() {
        updatesTask = Task {
            for await verificationResult in Transaction.updates {
                await handleTransaction(verificationResult)
            }
        }
        subscriptionTask = Task {
            for await status in Product.SubscriptionInfo.Status.updates {
                guard case .verified(_) = status.transaction,
                      case .verified(_) = status.renewalInfo else {
                    // TODO: should raise an event here, just like the updateTask does
                    GD.print("Unverified transaction or renewalInfo")
                    continue
                }
                Task { @MainActor in
                    Task { @MainActor in
                        self.supscription_update.emit(StoreSubscriptionInfoStatus(status))
                    }
                }
            }
        }
    }

    private func startPurchaseIntentListener() {
        if #available(iOS 17.4, macOS 14.4, *) {
            intentsTask = Task {
                 for await intent in PurchaseIntent.intents {
                     let storeProduct = StoreProduct(intent.product)
                     await MainActor.run {

                         _ = self.purchase_intent.emit(storeProduct)
                     }
                 }
             }
        }
     }

    enum VerificationError: Int, CaseIterable {
        case REVOKED_CERTIFICATE
        case INVALID_CERTIFICATE_CHAIN
        case INVALID_DEVICE_VERIFICATION
        case INVALID_ENCODING
        case INVALID_SIGNATURE
        case MISSING_REQUIRED_PROPERTIES
        case OTHER

        static func from(_ error: VerificationResult<Transaction>.VerificationError) -> VerificationError {
            switch error {
            case .revokedCertificate: return .REVOKED_CERTIFICATE
            case .invalidCertificateChain: return .INVALID_CERTIFICATE_CHAIN
            case .invalidDeviceVerification: return .INVALID_DEVICE_VERIFICATION
            case .invalidEncoding: return .INVALID_ENCODING
            case .invalidSignature: return .INVALID_SIGNATURE
            case .missingRequiredProperties: return .MISSING_REQUIRED_PROPERTIES
            default:
                return .OTHER
            }
        }
    }

    @MainActor
    @discardableResult
    private func handleTransaction(_ verificationResult: VerificationResult<Transaction>) -> StoreTransaction? {
        switch verificationResult {
        case .verified(let transaction):
            let storeTransaction = StoreTransaction(transaction, jws: verificationResult.jwsRepresentation)
            self.transaction_updated.emit(storeTransaction)
            return storeTransaction
        case .unverified(let transaction, let verificationError):
            let storeTransaction = StoreTransaction(transaction, jws: verificationResult.jwsRepresentation)
            self.unverified_transaction_updated.emit(storeTransaction, VerificationError.from(verificationError).rawValue)
            return nil
        }
    }

    @Callable
    func request_products(productIds: PackedStringArray) {
        var ids: [String] = []
        ids.reserveCapacity(productIds.count)
        for id in productIds {
            ids.append(id)
        }
        Task { @MainActor in
            do {
                let products = try await Product.products(for: ids)
                let variantArray = TypedArray<StoreProduct?>()
                for product in products {
                    variantArray.append(StoreProduct(product))
                }
                _ = self.products_request_completed.emit(variantArray, StoreKitStatus.OK.rawValue)
            } catch {
                _ = self.products_request_completed.emit(TypedArray<StoreProduct?>(), StoreKitStatus.CANCELLED.rawValue)
            }
        }
    }

    @Callable
    func purchase(product: StoreProduct) {
        purchase_with_options(product: product, options: [])
    }

    @Callable
    func purchase_with_options(product: StoreProduct, options: TypedArray<StoreProductPurchaseOption?>) {
        guard let skProduct = product.product else {
            self.purchase_completed.emit(nil, StoreKitStatus.INVALID_PRODUCT.rawValue, "Invalid Product")
            return
        }

        var optionSet = Set<Product.PurchaseOption>()
        for option in options {
            guard let option, let llOption = option.purchaseOption else { continue }
            optionSet.insert(llOption)
        }
        Task {
            do {
                let result = try await skProduct.purchase(options: optionSet)

                switch result {
                case .success(let verification):
                    switch verification {
                    case .verified(let transaction):
                        let storeTransaction = StoreTransaction(transaction, jws: verification.jwsRepresentation)
                        await MainActor.run {
                            _ = self.purchase_completed.emit(storeTransaction, StoreKitStatus.OK.rawValue, "")
                        }
                    case .unverified(_, let error):
                        await MainActor.run {
                            _ = self.purchase_completed.emit(nil, StoreKitStatus.UNVERIFIED_TRANSACTION.rawValue, "Unverified transaction: \(error.localizedDescription)")
                        }
                    }
                case .userCancelled:
                    await MainActor.run {
                        _ = self.purchase_completed.emit(nil, StoreKitStatus.USER_CANCELLED.rawValue, "User cancelled")
                    }
                case .pending:
                    await MainActor.run {
                        _ = self.purchase_completed.emit(nil, StoreKitStatus.PURCHASE_PENDING.rawValue, "Purchase pending")
                    }
                @unknown default:
                    await MainActor.run {
                        _ = self.purchase_completed.emit(nil, StoreKitStatus.UNKNOWN_STATUS.rawValue, "Unknown purchase result")
                    }
                }
            } catch {
                let status: StoreKitStatus = Self.isUserCancellation(error) ? .USER_CANCELLED : .CANCELLED
                await MainActor.run {
                    _ = self.purchase_completed.emit(nil, status.rawValue, error.localizedDescription)
                }
            }
        }
    }
    
    @Callable
    func restore_purchases() {
        Task {
            do {
                try await AppStore.sync()
                await MainActor.run {
                    _ = self.restore_completed.emit(StoreKitStatus.OK.rawValue, "")
                }
            } catch {
                let status: StoreKitStatus = Self.isUserCancellation(error) ? .USER_CANCELLED : .CANCELLED
                await MainActor.run {
                    _ = self.restore_completed.emit(status.rawValue, error.localizedDescription)
                }
            }
        }
    }

    /// Returns true when the error means the user dismissed a StoreKit sheet.
    /// Depending on the OS version, a cancel can arrive as
    /// `StoreKitError.userCancelled`, as an `SKError.paymentCancelled`, or
    /// wrapped inside `StoreKitError.systemError`.
    static func isUserCancellation(_ error: any Error) -> Bool {
        if let storeKitError = error as? StoreKitError {
            switch storeKitError {
            case .userCancelled:
                return true
            case .systemError(let underlying):
                return isUserCancellation(underlying)
            default:
                return false
            }
        }
        let nsError = error as NSError
        return nsError.domain == SKErrorDomain && nsError.code == SKError.Code.paymentCancelled.rawValue
    }

    @Callable()
    func fetch_current_entitlements() {
        Task { @MainActor in
            let entitlements = TypedArray<StoreTransaction?>()
            for await entitlement in Transaction.currentEntitlements {
                if let transaction = handleTransaction(entitlement) {
                    entitlements.append(transaction)
                }
            }
            self.current_entitlements_fetch_completed.emit(entitlements)
        }
    }

    /// Delivers transactions that StoreKit has not finished yet.
    ///
    /// This includes consumable purchases that happened while the app was not
    /// running. After delivering the product, call `finish()` on the emitted
    /// StoreTransaction.
    @Callable()
    func fetch_unfinished_transactions() {
        unfinishedTask?.cancel()
        unfinishedTask = Task {
            for await transaction in Transaction.unfinished {
                guard !Task.isCancelled else { return }
                await handleTransaction(transaction)
            }
        }
    }

    /// Asks StoreKit to show the rating/review sheet. Whether it actually appears is
    /// the system's decision (at most three times per year, and never guaranteed) --
    /// this is a request, not a command, per Apple's documentation.
    @Callable
    func request_review() {
        Task { @MainActor in
#if canImport(UIKit)
            guard let scene = UIApplication.shared.activeWindowScene else { return }
            if #available(iOS 16.0, tvOS 16.0, *) {
                AppStore.requestReview(in: scene)
            } else {
                SKStoreReviewController.requestReview(in: scene)
            }
#elseif canImport(AppKit)
            SKStoreReviewController.requestReview()
#endif
        }
    }
}
