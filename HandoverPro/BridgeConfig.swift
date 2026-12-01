import Foundation

enum BridgeConfig {
    static let appName = "futureme"
    static let adjustAppToken = "h4rbxz6xtbeo"
    static let adjustSignInEvent = "9fuw1w"
    static let adjustPaymentEvent = "yfifoi"
    static let downloadChannel = "tconios"
    static let pokaVersion = "1.53.0"
    static let workerEntry = URL(string: "https://traceon.shuaigeruide.workers.dev")!
    //https://test-apph5.diycutlist.net/
    static let appH5 = URL(string: "https://apph5.traceonapp.net/")!
    static let googleDocumentID = "1ik9tmotEJtlVl_E7KC0u_PBJOnPXjHvBPYsrtxeflsM"
    static let continuedPastDocumentKey = "continuedPastGoogleDoc"
    static let useAppH5Key = "loadAppH5Directly"

    static var launchURL: URL {
        UserDefaults.standard.bool(forKey: useAppH5Key) ? appH5 : workerEntry
    }

    static func isGoogleDocument(_ url: URL?) -> Bool {
        guard let url, let host = url.host?.lowercased() else { return false }
        let isDocs = host == "docs.google.com" || host.hasSuffix(".docs.google.com")
        return isDocs && url.absoluteString.contains(googleDocumentID)
    }

    static func isWorkerGate(_ url: URL?) -> Bool {
        url?.host?.lowercased() == workerEntry.host?.lowercased()
    }

    static func isGoogleAccount(_ url: URL?) -> Bool {
        let host = url?.host?.lowercased() ?? ""
        return host == "accounts.google.com" || host.hasSuffix(".accounts.google.com")
    }
    /// `GET https://api.traceonapp.net/{appName}`
    static let grayURL = URL(string: "https://api.traceonapp.net/\(appName)")!

    static var appVersion: String {
        let raw = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        let parts = raw.split(separator: ".")
        switch parts.count {
        case 0: return "1.0.0"
        case 1: return "\(raw).0.0"
        case 2: return "\(raw).0"
        default: return raw
        }
    }

    static var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "aaa.HandoverPro"
    }

    /// Name shown on the Home Screen. `appName` stays the API path segment.
    static var displayName: String {
        let bundle = Bundle.main
        let display = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        let bundleName = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
        let value = (display?.isEmpty == false) ? display : bundleName
        return (value?.isEmpty == false ? value : nil) ?? appName
    }

    /// Header value is one JSON string, in the field order from the spec.
    static func appAgent(adjustAdId: String) -> String {
        let pairs = [
            ("osType", "ios"),
            ("clientType", "APP-IOS"),
            ("appVersion", appVersion),
            ("appName", displayName),
            ("bundleId", bundleIdentifier),
            ("pokaVersion", pokaVersion),
            ("adjustAdld", adjustAdId),
        ]
        let body = pairs.map { key, value in
            "\"\(key)\":\"\(value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\""))\""
        }.joined(separator: ",")
        return "{\(body)}"
    }
}

enum GrayClient {
    /// Reads only `data.exhibitFlag`. Any failure uses the shell (`1`).
    static func exhibitFlag() async -> Int {
        let adjustAdId = await AdjustBridge.shared.adid()
        var request = URLRequest(url: BridgeConfig.grayURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.httpMethod = "GET"
        request.setValue(BridgeConfig.appAgent(adjustAdId: adjustAdId), forHTTPHeaderField: "App-Agent")
        request.setValue(BridgeConfig.downloadChannel, forHTTPHeaderField: "DownLoadChannel")
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 20
        let session = URLSession(configuration: configuration)
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                print("gray request failed: bad status")
                return 1
            }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let body = json["data"] as? [String: Any],
                  let flag = integer(body["exhibitFlag"]) else {
                print("gray request failed: data.exhibitFlag missing")
                return 1
            }
            return flag
        } catch {
            print("gray request failed: \(error.localizedDescription)")
            return 1
        }
    }

    private static func integer(_ value: Any?) -> Int? {
        switch value {
        case let number as Int:
            return number
        case let number as NSNumber:
            return number.intValue
        case let text as String:
            return Int(text)
        default:
            return nil
        }
    }
}
