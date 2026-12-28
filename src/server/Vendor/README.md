# Vendored modules

Third-party code, pinned and unmodified. The files stay identical to upstream; to update one, replace
it from a new pinned commit and update this record. Linters skip this folder by
configuration (`selene.toml` `exclude`, `.styluaignore`), not by changes to the files.

## ProfileStore

| | |
| --- | --- |
| File | `ProfileStore.luau` (single ModuleScript) |
| Source | <https://github.com/MadStudioRoblox/ProfileStore> |
| Commit | `45c9847cbcf1fc260369c50eb335aba7c35aecdd` (2025-07-31) |
| Fetched from | `https://raw.githubusercontent.com/MadStudioRoblox/ProfileStore/45c9847cbcf1fc260369c50eb335aba7c35aecdd/ProfileStore.luau` |
| SHA-256 | `ad43737203688b8e88cab34ebe8c483000c157e53bfb41e35f1b49ee89d0c95f` |
| License | Apache License 2.0; full text in `ProfileStore.LICENSE` (the repository's `LICENSE` at the same commit) |
| Vendored | 2026-11-13 |
| Modifications | None. The file is byte-identical to the upstream commit. |

Used only by `src/server/PlayerData.luau`. Behaviour relied on, confirmed from the source
at this commit:

- `ProfileStore.New(name, template)`; `store:StartSessionAsync(key, { Cancel = fn })` returns a
  profile or nil, and retries DataStore errors itself with backoff for as long as `Cancel`
  returns false. A missing key starts from a deep copy of the template; a failed read is retried.
- `profile.Data`, `profile:AddUserId`, `profile:EndSession`, `profile.OnSessionEnd`,
  `ProfileStore.OnError`, `ProfileStore.IsClosing`. The module registers its own `BindToClose`
  that saves and releases every active profile.
- In Studio the module probes DataStore access. Without API access it keeps everything in
  memory. With API access it writes to live keys, so `PlayerData` uses `store.Mock`
  (in-memory, isolated from the real store) in Studio unless live data is explicitly requested,
  and then under a separate Studio-only store name.
- `store.Mock:StartSessionAsync` does not forward the params table, so `Cancel` is ignored there.
