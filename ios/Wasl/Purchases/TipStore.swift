import Foundation
import StoreKit

enum TipProductID: String, CaseIterable {
    case small = "wasl.tip.small"
    case medium = "wasl.tip.medium"
    case large = "wasl.tip.large"
}

@MainActor
final class TipStore: ObservableObject {
    @Published var products: [Product] = []
    @Published var statusMessage: String?
    @Published var pending = false
    @Published var thankYou = false
    @Published var purchaseInFlight = false

    private var updates: Task<Void, Never>?
    private let persist: (String, String) throws -> Void
    private let alreadyProcessed: () -> Set<String>

    init(
        persist: @escaping (String, String) throws -> Void,
        alreadyProcessed: @escaping () -> Set<String>
    ) {
        self.persist = persist
        self.alreadyProcessed = alreadyProcessed
    }

    func start() {
        updates = Task { await listenForUpdates() }
        Task { await finishUnfinished() }
    }

    func loadProducts() async {
        do {
            products = try await Product.products(for: TipProductID.allCases.map(\.rawValue))
                .sorted { $0.price < $1.price }
            if products.isEmpty {
                statusMessage = String(localized: "Support is unavailable in this storefront. Every practice feature remains free.")
            }
        } catch {
            statusMessage = String(localized: "Support is unavailable right now. Every practice feature remains free.")
        }
    }

    func purchase(_ product: Product) async {
        guard !purchaseInFlight else { return }
        purchaseInFlight = true
        defer { purchaseInFlight = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                await handle(verification)
            case .userCancelled:
                break
            case .pending:
                pending = true
                statusMessage = String(localized: "The contribution is pending approval.")
            @unknown default:
                break
            }
        } catch {
            statusMessage = String(localized: "The contribution could not be completed.")
        }
    }

    private func listenForUpdates() async {
        for await update in Transaction.updates {
            await handle(update)
        }
    }

    private func finishUnfinished() async {
        for await unfinished in Transaction.unfinished {
            await handle(unfinished)
        }
    }

    private func handle(_ verification: VerificationResult<Transaction>) async {
        switch verification {
        case .unverified:
            statusMessage = String(localized: "The App Store could not verify this contribution.")
        case .verified(let transaction):
            guard TipProductID(rawValue: transaction.productID) != nil else { return }
            let id = String(transaction.id)
            do {
                if !alreadyProcessed().contains(id) {
                    try persist(id, transaction.productID)
                    thankYou = true
                }
                await transaction.finish()
            } catch {
                statusMessage = String(localized: "The contribution was received and will be recorded again shortly.")
            }
        }
    }
}
