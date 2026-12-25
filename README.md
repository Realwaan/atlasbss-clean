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

See the [production feature audit](FEATURE_AUDIT.md), [control matrix](FEATURE_MATRIX.md), [defect report](BUG_REPORT.md) and [live audit status](LIVE_AUDIT.md) for current coverage and remaining gaps.

| Area | Upstream `Chris12089/atlasbss` | `Realwaan/atlasbss-clean` |
|---|---|---|
| **Loader & Transparency** | README `HttpGet` loads opaque 2.24 MB Luraph blob (`script.lua`) | Loads readable, reproducible `dist/script.luau` bundled from `src/` + SHA-256 `dist/checksums.txt` |
| **Secret Isolation** | `Config.Export()` leaks `webhook_url`, `webhook_graph_url`, `dashboard_key` in plaintext JSON & clipboard | Excluded from `Export(false)` & pasted `ImportJSON()`; isolated in local `atlas/_secrets.json` |
| **Config Path Safety** | `isfile` probed before `validate_name`; `..` / control chars unchecked | Strict `validate_name` runs before any filesystem call (blocks `..`, `/`, `\`, `_`, control chars, >64 chars) |
| **WebSocket & Webhook Hardening** | Enabled by default over plaintext `ws://`; static `--boundary` multipart injection risk; recursive reconnect | Opt-in (`false` default), plaintext warning, iterative exponential backoff (`5s..60s`), strict Discord HTTPS webhook check, PNG magic + 8 MB cap + randomized GUID boundary |
| **Webhook Tab & Disconnects** | 12-byte `return true` stub (1/22 wired); `auto_rejoin` & `webhook_disconnect` unwired | Discord status embeds, destination tests, graph upload toggle, dashboard link, disconnect alert and Auto Rejoin. Dashboard sync is unavailable. |
| **Toys, Dispensers & Memory Match** | 12-byte stub (6/96 wired); Memory Match infinite-loop & face-down pair bugs | Auto Toys runner, dispensers, boosters, seasonal toys and Memory Match. See the audit for missing controls. |
| **Combat & Boss Timers** | Empty `--todo` `8.mobs.luau` stub; static `0?` boss labels | Working `avoidmobs` task, live 1s Boss Timers (Commando, Crab, Tunnel Bear, King Beetle, Stump Snail), instant combat task toggles |
| **Settings & Navigation** | 17/29 wired; `jumplinks.luau` unused; no boot sync | Jump shortcuts, window scale, custom background, mobile toggle, start minimized and reversible visibility settings. |
| **Reliability Bug Fixes** | Dead Discord button (`copy_discord` vs `discord_copy`); duplicate `duped_tokens_open`; sticky `_G.loading`; raw crash on missing executor APIs; death-wait hang; zero-capacity `NaN` | All fixed + verified by automated Luau AST, bytecode, and runtime unit tests |

## Build & Verify Locally

No Lune or Darklua installation required — pure Python 3 + Luau CLI:

```bash
# Rebuild dist/script.luau, dist/dev.luau, and dist/checksums.txt
python scripts/bundle.py

# Run full AST, bytecode, security unit tests, and bundle-sync checks
python tests/run_tests.py --controls

# Re-run the full checks and refresh FEATURE_MATRIX.md
python tests/run_tests.py --matrix

# Run only the mocked tests during development
python tests/run_tests.py --units-only
```

## License & Attribution

Licensed strictly under **GNU AGPL-3.0-only** ([LICENSE](LICENSE)), preserving upstream copyright (`Copyright (C) 2026 Chris12089`) with modifications documented in `src/ui_modals/schema/changelogs.luau` and Git history.
