import Foundation
import Sensitivity
import Testing

/// Keyed handle ids and the file store. All values are invented.
extension SensitivityTests {
    private static func handle(
        _ vault: Sensitivity.Vault,
        _ value: String
    ) async -> Sensitivity.Handle {
        await vault.handle(
            for: value,
            kind: .network,
            tier: .soft,
            detector: "client-address",
            reason: "client IP",
            score: 100,
            source: "test"
        )
    }

    static func keyedIDsMatchAcrossVaults() async throws {
        let key = Data("test-key-0123456789".utf8)

        let first = await handle(Sensitivity.Vault(lifetime: nil, ids: .keyed(key)), "203.0.113.7")
        let second = await handle(Sensitivity.Vault(lifetime: nil, ids: .keyed(key)), "203.0.113.7")
        let otherKey = await handle(Sensitivity.Vault(lifetime: nil, ids: .keyed(Data("other".utf8))), "203.0.113.7")
        let otherValue = await handle(Sensitivity.Vault(lifetime: nil, ids: .keyed(key)), "203.0.113.8")

        try Expect.equal(first, second, "same key, same value: same handle in two vaults")
        try Expect.true(first != otherKey, "another key gives another handle")
        try Expect.true(first != otherValue, "another value gives another handle")
        try Expect.equal(first.id.count, 8, "ids keep the 8-hex form")
        try Expect.equal(Sensitivity.Handle.occurrences(in: first.token).count, 1, "the token parses")
    }

    static func fileStoreKeepsEntriesPrivately() async throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("vault-tests-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("clients", isDirectory: true)
        let url = directory.appendingPathComponent("svc.vault.json")
        let key = Data("test-key".utf8)

        let vault = Sensitivity.Vault(lifetime: nil, store: Sensitivity.FileVaultStore(url: url), ids: .keyed(key))
        let written = await handle(vault, "198.51.100.4")

        let reloaded = Sensitivity.Vault(lifetime: nil, store: Sensitivity.FileVaultStore(url: url), ids: .keyed(key))
        let value = await reloaded.value(of: written)
        try Expect.equal(value, "198.51.100.4", "a new process reads the value back")

        var file = stat()
        var folder = stat()
        try Expect.true(stat(url.path, &file) == 0 && stat(directory.path, &folder) == 0, "both exist")
        try Expect.equal(file.st_mode & 0o777, 0o600, "the file is 0600")
        try Expect.equal(folder.st_mode & 0o777, 0o700, "its directory is 0700")

        try Sensitivity.FileVaultStore(url: url).clear()
        let cleared = try Sensitivity.FileVaultStore(url: url).load()
        try Expect.true(cleared.isEmpty, "clear removes the file")
    }
}
