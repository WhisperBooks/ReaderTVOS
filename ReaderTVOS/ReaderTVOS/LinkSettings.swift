// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation

/// What the link keeps between runs, in UserDefaults (the part of tvOS's
/// storage that persists): the reader's id on the link and the tokens of
/// the BookManagers it paired with - as EpubReader.json's "linkId" and
/// "linkTokens" on the other readers.
enum LinkSettings {
    /// UserDefaults' key of the id.
    private static let idKey = "linkId"
    /// UserDefaults' key of the tokens.
    private static let tokensKey = "linkTokens"

    /// This reader's id on the link: made once, kept (BookManager knows the
    /// reader by it).
    static var linkId: String {
        if let id = UserDefaults.standard.string(forKey: idKey), !id.isEmpty {
            return id
        }
        let id = UUID().uuidString.lowercased()
        UserDefaults.standard.set(id, forKey: idKey)
        debugLog("link: this reader's id made - " + id)
        return id
    }

    /// The tokens: "token=BookManager's name" a line, the newest last.
    static var tokensText: String {
        get { UserDefaults.standard.string(forKey: tokensKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: tokensKey) }
    }

    /// The token to call the BookManager named `name` with: the last line
    /// with that name ('' = not paired). A BookManager is known by its NAME
    /// here, as on the other readers (notes/Link-protocol.md, section 6).
    /// - Parameter name: "BookManager on MONSTER".
    /// - Returns: the token, or "".
    static func token(for name: String) -> String {
        guard !name.isEmpty else { return "" }
        for line in tokensText.split(separator: "\n").reversed() {
            guard let equals = line.firstIndex(of: "=") else { continue }
            if line[line.index(after: equals)...] == name {
                return String(line[..<equals])
            }
        }
        return ""
    }

    /// Keeps a new pairing's token: any older line of the same name goes.
    /// - Parameters:
    ///   - token: the token.
    ///   - name: the BookManager's name.
    static func keep(token: String, for name: String) {
        var lines = tokensText.split(separator: "\n").map(String.init).filter { line in
            guard let equals = line.firstIndex(of: "=") else { return false }
            return line[line.index(after: equals)...] != name
        }
        lines.append(token + "=" + name)
        tokensText = lines.joined(separator: "\n")
    }
}
