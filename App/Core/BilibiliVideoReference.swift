import Foundation

/// Only Bilibili's published UGC embed interface is used; no media URL extraction.
struct BilibiliVideoReference: Equatable {
    let bvid: String
    let page: Int
    static let webpageHosts: Set<String> = ["bilibili.com", "www.bilibili.com", "m.bilibili.com"]
    static let playerHost = "player.bilibili.com"

    init?(_ input: String) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 2048 else { return nil }
        if let bv = Self.validBVID(text) {
            bvid = bv; page = 1; return
        }
        // User shares often include a title before the URL. Extract only a standard HTTPS link.
        let candidate: String
        if text.hasPrefix("https://") { candidate = String(text.split(whereSeparator: \.isWhitespace).first ?? "") }
        else if let range = text.range(of: #"https://[^\s<>]+"#, options: .regularExpression) {
            candidate = String(text[range])
        } else { return nil }
        guard let parts = URLComponents(string: candidate), parts.scheme == "https",
              parts.user == nil, parts.password == nil, parts.port == nil,
              let host = parts.host?.lowercased() else { return nil }
        let items = parts.queryItems ?? []
        let raw: String
        if Self.webpageHosts.contains(host) {
            let path = parts.path.split(separator: "/")
            guard path.count == 2, path[0] == "video" else { return nil }
            raw = String(path[1])
        } else if host == Self.playerHost, parts.path == "/player.html" {
            guard let value = items.first(where: { $0.name == "bvid" })?.value else { return nil }
            raw = value
        } else { return nil }
        guard let bv = Self.validBVID(raw) else { return nil }
        let suppliedPage = items.first(where: { $0.name == "p" })?.value
        if let suppliedPage {
            guard let number = Int(suppliedPage), (1...1000).contains(number) else { return nil }
            page = number
        } else { page = 1 }
        bvid = bv
    }

    private static func validBVID(_ text: String) -> String? {
        guard text.utf8.count == 12, text.range(of: #"^[Bb][Vv][A-Za-z0-9]{10}$"#, options: .regularExpression) != nil else { return nil }
        return "BV" + String(text.dropFirst(2))
    }

    var webURL: URL {
        var parts = URLComponents()
        parts.scheme = "https"; parts.host = "www.bilibili.com"; parts.path = "/video/" + bvid
        parts.queryItems = [URLQueryItem(name: "p", value: String(page))]
        return parts.url!
    }
    var embedURL: URL { playerURL(autoplay:true) }
    func playerURL(autoplay: Bool) -> URL {
        var parts = URLComponents()
        parts.scheme = "https"; parts.host = Self.playerHost; parts.path = "/player.html"
        parts.queryItems = [
            .init(name: "bvid", value: bvid), .init(name: "p", value: String(page)),
            .init(name: "autoplay", value: autoplay ? "1" : "0"), .init(name: "muted", value: "1"),
            .init(name: "danmaku", value: "0")
        ]
        return parts.url!
    }
}
