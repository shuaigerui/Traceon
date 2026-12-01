import AuthenticationServices
import CryptoKit
import FirebaseAuth
import FirebaseMessaging
import StoreKit
import UIKit
import UserNotifications
import WebKit

final class BridgeEmitter {
    weak var webView: WKWebView?
    var onReady: (() -> Void)?

    func markReady() {
        DispatchQueue.main.async { [weak self] in
            self?.onReady?()
        }
    }

    func emit(type: String, data: Any) {
        let payload: [String: Any] = ["type": type, "data": data]
        guard JSONSerialization.isValidJSONObject(payload),
              let raw = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: raw, encoding: .utf8) else {
            print("bridge callback is not valid JSON")
            return
        }
        let script = "window.onFlutterMessage&&window.onFlutterMessage(\(json));"
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript(script, completionHandler: nil)
        }
    }
}

enum ExternalBrowser {
    private static let payTypes: Set<String> = ["CASH_APP", "APPLE_PAY", "GOOGLE_PAY"]

    static func openPayment(_ data: Any?) {
        guard let fields = data as? [String: Any],
              let link = fields["link"] as? String,
              let payType = fields["payType"] as? String else {
            print("rechargePaySpeedworld invalid data")
            return
        }
        guard payTypes.contains(payType) else {
            print("rechargePaySpeedworld unsupported payType")
            return
        }
        open(link, label: "rechargePaySpeedworld", logInvalid: true)
    }

    static func openPage(_ data: Any?) {
        guard let fields = data as? [String: Any], let link = fields["link"] as? String else { return }
        open(link, label: "openSystemBrowser", logInvalid: false)
    }

    private static func open(_ link: String, label: String, logInvalid: Bool) {
        let trimmed = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host, !host.isEmpty,
              let url = components.url else {
            if logInvalid { print("\(label) rejected link") }
            return
        }
        DispatchQueue.main.async {
            UIApplication.shared.open(url, options: [:]) { opened in
                if !opened { print("\(label) failed to open") }
            }
        }
    }
}

final class PushTokenCenter {
    static let shared = PushTokenCenter()
    private var apnsToken: Data?
    private var fcmToken: String?
    private var apnsWaiter: CheckedContinuation<Data?, Never>?

    func deliver(_ token: Data?) {
        DispatchQueue.main.async {
            if let token { self.apnsToken = token }
            self.apnsWaiter?.resume(returning: self.apnsToken)
            self.apnsWaiter = nil
        }
    }

    func deliverFCM(_ token: String?) {
        DispatchQueue.main.async {
            guard let token, !token.isEmpty else { return }
            self.fcmToken = token
            print("push token ready")
        }
    }

    func waitForAPNs(seconds: Double) async -> Data? {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                if let token = self.apnsToken {
                    continuation.resume(returning: token)
                    return
                }
                self.apnsWaiter?.resume(returning: nil)
                self.apnsWaiter = continuation
                DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
                    guard self.apnsWaiter != nil else { return }
                    self.apnsWaiter?.resume(returning: self.apnsToken)
                    self.apnsWaiter = nil
                }
            }
        }
    }

    func currentFCM() async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                continuation.resume(returning: self.fcmToken)
            }
        }
    }
}

enum PushBridge {
    static func tokenPayload() async -> [String: Any] {
        do {
            _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
        } catch {
            print("push authorization failed: \(error.localizedDescription)")
            return failure()
        }
        await MainActor.run {
            UIApplication.shared.registerForRemoteNotifications()
        }
        _ = await PushTokenCenter.shared.waitForAPNs(seconds: 10)
        if let existing = await PushTokenCenter.shared.currentFCM() {
            return success(existing)
        }
        let token = await registrationToken()
        if let token { PushTokenCenter.shared.deliverFCM(token) }
        if token == nil { print("push token not ready") }
        return success(token)
    }

    private static func registrationToken() async -> String? {
        await withCheckedContinuation { continuation in
            let once = PushOnce()
            Messaging.messaging().token { token, error in
                if let error { print("push token failed: \(error.localizedDescription)") }
                let value = token?.isEmpty == false ? token : nil
                once.finish { continuation.resume(returning: value) }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 10) {
                once.finish { continuation.resume(returning: nil) }
            }
        }
    }

    private static func success(_ token: String?) -> [String: Any] {
        [
            "code": 0,
            "deviceToken": token ?? NSNull(),
            "thirdPushType": "1",
            "error": NSNull(),
        ]
    }

    private static func failure() -> [String: Any] {
        [
            "code": -1,
            "deviceToken": NSNull(),
            "thirdPushType": "1",
            "error": "Unable to get push token",
        ]
    }
}

private final class PushOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var fired = false

    func finish(_ body: () -> Void) {
        lock.lock()
        let shouldRun = !fired
        fired = true
        lock.unlock()
        if shouldRun { body() }
    }
}

final class AppleLoginBridge: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private var controller: ASAuthorizationController?
    private var rawNonce = ""
    private var emitter: BridgeEmitter?

    func start(emitter: BridgeEmitter) {
        self.emitter = emitter
        let nonce = Self.randomNonce()
        rawNonce = nonce
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(nonce)
        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        self.controller = controller
        print("apple login requested")
        controller.performRequests()
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let tokenData = credential.identityToken,
              let codeData = credential.authorizationCode else {
            finish(idToken: nil, name: nil, email: nil, error: "Apple login did not return a credential")
            return
        }
        guard let idToken = String(data: tokenData, encoding: .utf8) else {
            finish(idToken: nil, name: nil, email: nil, error: "Apple login did not return an identity token")
            return
        }
        guard String(data: codeData, encoding: .utf8) != nil else {
            finish(idToken: nil, name: nil, email: nil, error: "Apple login did not return an authorization code")
            return
        }
        let appleName = Self.personName(credential.fullName)
        let appleEmail = credential.email
        let firebaseCredential = OAuthProvider.appleCredential(withIDToken: idToken, rawNonce: rawNonce, fullName: credential.fullName)
        Auth.auth().signIn(with: firebaseCredential) { [weak self] result, error in
            guard let self else { return }
            if let error {
                self.finish(idToken: nil, name: nil, email: nil, error: error.localizedDescription)
                return
            }
            guard let user = result?.user else {
                self.finish(idToken: nil, name: nil, email: nil, error: "Firebase did not return a user")
                return
            }
            let name = user.displayName ?? appleName
            let email = user.email ?? appleEmail
            self.storeName(appleName, on: user) {
                user.getIDToken { token, tokenError in
                    if let tokenError {
                        self.finish(idToken: nil, name: nil, email: nil, error: tokenError.localizedDescription)
                        return
                    }
                    guard let token, !token.isEmpty else {
                        self.finish(idToken: nil, name: nil, email: nil, error: "Firebase did not return an ID token")
                        return
                    }
                    AdjustBridge.shared.trackSignIn()
                    self.finish(idToken: token, name: user.displayName ?? name, email: user.email ?? email, error: "")
                }
            }
        }
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        print("Apple login failed: \(error.localizedDescription)")
        finish(idToken: nil, name: nil, email: nil, error: error.localizedDescription)
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        if let window = scene?.windows.first(where: \.isKeyWindow) ?? scene?.windows.first {
            return window
        }
        if let scene {
            return UIWindow(windowScene: scene)
        }
        return UIWindow()
    }

    private func storeName(_ name: String?, on user: User, done: @escaping () -> Void) {
        guard let name, !name.isEmpty, user.displayName != name else {
            done()
            return
        }
        let change = user.createProfileChangeRequest()
        change.displayName = name
        change.commitChanges { error in
            if let error {
                print("apple login name was not saved: \(error.localizedDescription)")
            }
            done()
        }
    }

    private func finish(idToken: String?, name: String?, email: String?, error: String) {
        let body: [String: Any]
        if let idToken {
            let profile: [String: Any] = [
                "idToken": idToken,
                "name": name ?? NSNull(),
                "email": email ?? NSNull(),
            ]
            body = ["code": 0, "data": profile]
            print("apple login succeeded")
        } else {
            body = ["code": -1, "error": error]
            print("apple login failed: \(error)")
        }
        emitter?.emit(type: "flutter:loginByAppleRes", data: ["data": body])
        controller = nil
    }

    private static func personName(_ name: PersonNameComponents?) -> String? {
        let text = [name?.givenName, name?.familyName]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return text.isEmpty ? nil : text
    }

    private static func randomNonce(length: Int = 32) -> String {
        let characters = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var bytes = [UInt8](repeating: 0, count: length)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return String(bytes.map { characters[Int($0) % characters.count] })
    }

    private static func sha256(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

final class PurchaseBridge: NSObject, SKPaymentTransactionObserver, SKProductsRequestDelegate {
    static let shared = PurchaseBridge()
    static let products: Set<String> = [
        "a100001", "a100002", "a100004", "a100005",
        "a100006", "a100007", "a100008", "b310009",
    ]

    private var emitter: BridgeEmitter?
    private var request: SKProductsRequest?
    private var pendingNo: String?
    private var pendingOrder: String?
    private var busy = false
    private var observing = false

    func start(emitter: BridgeEmitter) {
        self.emitter = emitter
        guard !observing else { return }
        observing = true
        SKPaymentQueue.default().add(self)
    }

    func buy(no: String, payOrderId: String) {
        guard !no.isEmpty, !payOrderId.isEmpty else {
            send(status: 4, desc: "Invalid recharge request", order: payOrderId, product: nil, transaction: nil)
            return
        }
        guard Self.products.contains(no) else {
            send(status: 4, desc: "Unknown product", order: payOrderId, product: nil, transaction: nil)
            return
        }
        guard SKPaymentQueue.canMakePayments() else {
            send(status: 4, desc: "Payments are disabled on this device", order: payOrderId, product: nil, transaction: nil)
            return
        }
        guard !busy else {
            send(status: 4, desc: "A purchase is already in progress", order: payOrderId, product: nil, transaction: nil)
            return
        }
        busy = true
        pendingNo = no
        pendingOrder = payOrderId
        let request = SKProductsRequest(productIdentifiers: [no])
        request.delegate = self
        self.request = request
        request.start()
    }

    func productsRequest(_ request: SKProductsRequest, didReceive response: SKProductsResponse) {
        guard let no = pendingNo, let product = response.products.first(where: { $0.productIdentifier == no }) else {
            let order = pendingOrder ?? ""
            clearPending()
            send(status: 4, desc: "Product not found", order: order, product: nil, transaction: nil)
            return
        }
        let payment = SKMutablePayment(product: product)
        payment.applicationUsername = pendingOrder
        payment.quantity = 1
        SKPaymentQueue.default().add(payment)
    }

    func request(_ request: SKRequest, didFailWithError error: Error) {
        let order = pendingOrder ?? ""
        clearPending()
        send(status: 4, desc: error.localizedDescription, order: order, product: nil, transaction: nil)
    }

    func paymentQueue(_ queue: SKPaymentQueue, updatedTransactions transactions: [SKPaymentTransaction]) {
        for transaction in transactions {
            let productId = transaction.payment.productIdentifier
            guard Self.products.contains(productId) else { continue }
            switch transaction.transactionState {
            case .purchased:
                let order = transaction.payment.applicationUsername ?? pendingOrder ?? ""
                let identifier = transaction.transactionIdentifier
                queue.finishTransaction(transaction)
                clearPending()
                AdjustBridge.shared.trackPaymentSuccessful()
                send(status: 1, desc: "success", order: order, product: productId, transaction: identifier)
            case .failed:
                let order = transaction.payment.applicationUsername ?? pendingOrder ?? ""
                let cancelled = (transaction.error as? SKError)?.code == .paymentCancelled
                let message = cancelled ? "User cancels payment" : (transaction.error?.localizedDescription ?? "StoreKit error")
                queue.finishTransaction(transaction)
                clearPending()
                send(status: cancelled ? 3 : 4, desc: message, order: order, product: nil, transaction: nil)
            case .restored:
                queue.finishTransaction(transaction)
            case .purchasing, .deferred:
                break
            @unknown default:
                break
            }
        }
    }

    private func clearPending() {
        busy = false
        pendingNo = nil
        pendingOrder = nil
        request = nil
    }

    private func send(status: Int, desc: String, order: String, product: String?, transaction: String?) {
        let inner: [String: Any] = [
            "status": status,
            "desc": desc,
            "transactionId": NSNull(),
            "transactionsId": transaction ?? NSNull(),
            "payOrderId": order,
            "token": NSNull(),
            "productId": product ?? NSNull(),
            "sign": status == 1 ? (receipt() ?? NSNull()) : NSNull(),
        ]
        guard let raw = try? JSONSerialization.data(withJSONObject: inner),
              let text = String(data: raw, encoding: .utf8) else { return }
        emitter?.emit(type: "flutter:rechargeRes", data: ["data": text])
    }

    private func receipt() -> String? {
        guard let url = Bundle.main.appStoreReceiptURL,
              let data = try? Data(contentsOf: url),
              !data.isEmpty else { return nil }
        return data.base64EncodedString()
    }
}
