import AdjustSdk
import Foundation

final class AdjustBridge: NSObject, AdjustDelegate {
    static let shared = AdjustBridge()

    weak var emitter: BridgeEmitter?
    private var started = false
    private var askedTracking = false

    func start() {
        guard !started else { return }
        guard let config = ADJConfig(appToken: BridgeConfig.adjustAppToken, environment: ADJEnvironmentProduction) else {
            print("adjust config rejected")
            return
        }
        started = true
        #if DEBUG
        config.logLevel = .verbose
        #endif
        config.enableCostDataInAttribution()
        config.attConsentWaitingInterval = 30
        config.delegate = self
        Adjust.initSdk(config)
        print("adjust start production \(BridgeConfig.adjustAppToken)")
    }

    func trackSignIn() {
        track(BridgeConfig.adjustSignInEvent, name: "sign_in")
    }

    func trackPaymentSuccessful() {
        track(BridgeConfig.adjustPaymentEvent, name: "payment_successful")
    }

    private func track(_ token: String, name: String) {
        guard started, let event = ADJEvent(eventToken: token) else { return }
        Adjust.trackEvent(event)
        print("adjust event \(name)")
    }

    func requestTrackingAuthorization() {
        guard !askedTracking else { return }
        askedTracking = true
        Adjust.requestAppTrackingAuthorization { status in
            print("adjust att status \(status)")
        }
    }

    func respond() {
        Task { await publish(type: "flutter:getAdjustInfoRes") }
    }

    func adid(wait: TimeInterval = 45) async -> String {
        guard started else { return "" }
        let milliseconds = Int(wait * 1000)
        let value = await Self.value(timeout: wait + 2) { resume in
            Adjust.adid(withTimeout: milliseconds) { resume($0 ?? "") }
        }
        if value.isEmpty {
            print("adjust adid not ready")
        } else {
            print("adjust adid \(value)")
        }
        return value
    }

    func whenAdid(_ update: @escaping (String) -> Void) {
        Task {
            let value = await adid(wait: 45)
            guard !value.isEmpty else { return }
            await MainActor.run { update(value) }
        }
    }

    func adjustAttributionChanged(_ attribution: ADJAttribution?) {
        Task { await publish(type: "flutter:adjustUpdate") }
    }

    private func publish(type: String) async {
        let payload = started ? await Self.payload() : Self.empty
        emitter?.emit(type: type, data: ["data": payload])
    }

    private static let empty: [String: String] = [
        "adid": "",
        "idfa": "",
        "googleAdId": "",
        "inventUserId": "",
        "attribution": "",
    ]

    private static func payload() async -> [String: String] {
        async let adid = value(timeout: 12) { resume in
            Adjust.adid(withTimeout: 10_000) { resume($0 ?? "") }
        }
        async let idfa = value(timeout: 10) { resume in
            Adjust.idfa { resume($0 ?? "") }
        }
        async let attribution = attributionValue()
        let (adidValue, idfaValue, attributionResult) = await (adid, idfa, attribution)
        return [
            "adid": adidValue,
            "idfa": idfaValue,
            "googleAdId": "",
            "inventUserId": attributionResult.clickLabel,
            "attribution": attributionResult.json,
        ]
    }

    private static func attributionValue() async -> (clickLabel: String, json: String) {
        let attribution: ADJAttribution? = await withCheckedContinuation { continuation in
            let once = Once()
            Adjust.attribution(withTimeout: 8_000) { attribution in
                once.finish { continuation.resume(returning: attribution) }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 10) {
                once.finish { continuation.resume(returning: nil) }
            }
        }
        guard let attribution else { return ("", "") }
        let referrer = installReferrer(attribution.jsonResponse)
        let fields: [String: String] = [
            "trackerToken": attribution.trackerToken ?? "",
            "trackerName": attribution.trackerName ?? "",
            "network": attribution.network ?? "",
            "campaign": attribution.campaign ?? "",
            "adgroup": attribution.adgroup ?? "",
            "creative": attribution.creative ?? "",
            "clickLabel": attribution.clickLabel ?? "",
            "costType": attribution.costType ?? "",
            "costCurrency": attribution.costCurrency ?? "",
            "fbInstallReferrer": referrer,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: fields),
              let json = String(data: data, encoding: .utf8) else {
            return (attribution.clickLabel ?? "", "")
        }
        return (attribution.clickLabel ?? "", json)
    }

    private static func installReferrer(_ response: [AnyHashable: Any]?) -> String {
        guard let response else { return "" }
        let value = response["fbInstallReferrer"] ?? response["fb_install_referrer"]
        if let text = value as? String { return text }
        guard let value, JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    private static func value(timeout: TimeInterval, _ fetch: (@escaping (String) -> Void) -> Void) async -> String {
        await withCheckedContinuation { continuation in
            let once = Once()
            fetch { value in
                once.finish { continuation.resume(returning: value) }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                once.finish { continuation.resume(returning: "") }
            }
        }
    }
}

private final class Once: @unchecked Sendable {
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
