# Atlas Clean (`Realwaan/atlasbss-clean`)

A hardened, 100% open-source, auditable fork of [Chris12089/atlasbss](https://github.com/Chris12089/atlasbss) (`src/` v1.3.0) for Bee Swarm Simulator.

- **Zero obfuscated blobs:** removes the closed-source 2.24 MB `script.lua` / 1.84 MB `rewrite.lua` Luraph binaries and the 23.1 MB proprietary `bss/` dump.
- **Direct auditable `loadstring`:** executes [dist/script.luau](dist/script.luau), reproducibly bundled straight from `src/` and verified in CI.

## Quick Start (`loadstring`)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Realwaan/atlasbss-clean/main/dist/script.luau"), "=AtlasClean")()
```

Or use the safe local-first bootstrapper ([dist/loader.luau](dist/loader.luau)), which loads `workspace/atlasbss/script.luau` if present and falls back to HTTPS:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Realwaan/atlasbss-clean/main/dist/loader.luau"), "=AtlasCleanLoader")()
```

## Improvements Over Upstream `Chris12089/atlasbss`

| Area | Upstream `Chris12089/atlasbss` | `Realwaan/atlasbss-clean` |
|---|---|---|
| **Loader & Transparency** | README `HttpGet` loads opaque 2.24 MB Luraph blob (`script.lua`) | Loads readable, reproducible `dist/script.luau` bundled from `src/` + SHA-256 `dist/checksums.txt` |
| **Secret Isolation** | `Config.Export()` leaks `webhook_url`, `webhook_graph_url`, `dashboard_key` in plaintext JSON & clipboard | Excluded from `Export(false)` & pasted `ImportJSON()`; isolated in local `atlas/_secrets.json` |
| **Config Path Safety** | `isfile` probed before `validate_name`; `..` / control chars unchecked | Strict `validate_name` runs before any filesystem call (blocks `..`, `/`, `\`, `_`, control chars, >64 chars) |
| **WebSocket & Webhook Hardening** | Enabled by default over plaintext `ws://`; static `--boundary` multipart injection risk; recursive reconnect | Opt-in (`false` default), plaintext warning, iterative exponential backoff (`5s..60s`), strict Discord HTTPS webhook check, PNG magic + 8 MB cap + randomized GUID boundary |
| **Webhook Tab & Disconnects** | 12-byte `return true` stub; `auto_rejoin` & `webhook_disconnect` unwired | Full Discord embed sender (`SendEmbed`/`SendStatus`/`SendTest`), periodic status loop, `dashboard_copy`, disconnect alert + Auto Rejoin |
| **Settings & UI QoL** | `hide_3d_rendering`, `hide_bssui`, `hide_other_players`, `window_scale`, `mobile_toggle`, `start_minimized` unwired; no boot sync | All wired, synced on startup, and cleanly restored when UI closes |
| **Reliability Bug Fixes** | Dead Discord button (`copy_discord` vs `discord_copy`); duplicate `duped_tokens_open`; sticky `_G.loading`; raw crash on missing executor APIs; death-wait hang | All fixed + verified by automated Luau runtime unit tests |

## Build & Verify Locally

No Lune or Darklua installation required — pure Python 3 + Luau CLI:

```bash
# Rebuild dist/script.luau, dist/dev.luau, and dist/checksums.txt
python scripts/bundle.py

# Run full AST, bytecode, security unit tests, and bundle-sync checks
python tests/run_tests.py
```

## License & Attribution

Licensed strictly under **GNU AGPL-3.0-only** ([LICENSE](LICENSE)), preserving upstream copyright (`Copyright (C) 2026 Chris12089`) with modifications documented in `src/ui_modals/schema/changelogs.luau` and Git history.
