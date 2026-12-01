import Foundation
import IO
import Readers
import Writers

public extension Sensitivity {
    /// Keeps a vault in one JSON file, for hosts without a login Keychain (servers).
    /// The file holds the raw values, so it is written 0600 inside a 0700 directory:
    /// atomic replaces never leave a readable copy. Entries carry their own expiry;
    /// the vault drops expired ones when it loads.
    struct FileVaultStore: VaultStore {
        public let url: URL

        public init(
            url: URL
        ) {
            self.url = url
        }

        public func load() throws -> [Vault.Entry] {
            let text = try TextFileReader(url)
                .read(options: .init(missingFilePolicy: .returnEmpty))
                .text

            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return []
            }

            return try JSONDecoder().decode(
                [Vault.Entry].self,
                from: Data(text.utf8)
            )
        }

        public func save(
            _ entries: [Vault.Entry]
        ) throws {
            let directory = url.deletingLastPathComponent()

            try FileSystem.default.directory.create(
                directory
            )
            try FileSystem.default.setPermissions(
                directory,
                0o700
            )

            try FileWriter(
                url
            )
            .write(
                String(
                    decoding: try JSONEncoder().encode(entries),
                    as: UTF8.self
                ),
                options: .overwriteWithoutBackup
            )

            try FileSystem.default.setPermissions(
                url,
                0o600
            )
        }

        public func clear() throws {
            guard FileSystem.default.exists(url) else {
                return
            }

            try FileSystem.default.remove(
                url
            )
        }
    }
}
