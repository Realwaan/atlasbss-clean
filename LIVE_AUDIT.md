# Atlas Clean v1.4.1 live audit

**Partial live check.** The supplied invitation opened Bee Swarm Simulator by Onett in the installed Roblox Player. Atlas Clean v1.4.1 appeared automatically. I did not start an executor, load the workspace bundle or deploy changes. The version label alone cannot identify the running source revision.

## Live observations

| Check | Result | Evidence |
| --- | --- | --- |
| Startup | Appeared | Five seconds after Player window detection, the game HUD was visible. At 16 seconds the Atlas Home tab showed nine seconds of uptime. This is consistent with the reported startup delay. The exact first frame was not captured. |
| Home timers | Updated | Between two observations, `uptime` advanced from 00:00:09 to 00:00:22 and `server_uptime` from 00:00:19 to 00:00:32. |
| Home totals | Updated | `session_honey` changed from 96.06k to 543.29k and `honey_per_hour` from 38.13M to 87.95M. The calculation and reset action were not tested. |
| Settings tab | Inconclusive | The Home panel stayed visible after two click attempts. Other controls also needed a second click to focus. Input delivery and a tab defect remain possible explanations. |
| Search | Opened | The title bar button opened Search Results. The field accepted text. Its default prompt read “Placeholder...”. |
| Search by section | Failed | The visible query “User Interface” returned “No matching pages or settings” on repeated observations. The local schema contains that section. The [local regression](tests/ui_audit.luau) now checks that the same query finds Window Title under User Interface and that a result click opens Settings. |
| Search by ID | Inconclusive | I could not verify that the replacement query reached the field before manual input resumed. |
| Farming panel | Observed only | The panel showed Autofarm checked. The avatar had moved before my first UI input. I did not enable automation, change gameplay settings or test movement. |

Manual input resumed during the check. I left the session under the user's control. I did not press reset, copy private data, trigger external delivery or perform purchases. The live observations do not establish the percentage of working features.

## Local coverage and remaining checks

| Check | Evidence available | Still unverified |
| --- | --- | --- |
| Startup and navigation | Simulated clicks on all ten production tab buttons showed one selected page in both layouts. Home to Settings and the Search return path passed. | Input delivery, screen layout and the updated search in Player |
| Controls | 551 of 554 main controls passed simulated input, display or callback checks. Three selectors lacked another choice. | Actual game actions and available choices |
| Modal controls and shortcuts | 92 modal inputs and two gear callbacks exercised. Eight modal settings had state checks only. | Real catalogs, modal presentation and effects |
| Profiles and privacy | Mock storage and simulated UI events covered the cases in the [defect report](BUG_REPORT.md). | Persistence across real sessions and on-screen redaction |
| Routes and movement | Synthetic graph tests checked detours, blocked and unreachable paths, one-way links and nearest points. The tween fixture completes immediately. | Real travel, timing, smoothness, collisions, respawn and speed limits |
| External services | Tests use mock clients. | Dashboard availability and external delivery |

The [control matrix](FEATURE_MATRIX.md) lists the offline check for each ID. Code references are a separate static measure. A matching reference, a button callback, or a setting that changes in the fixture cannot establish a successful action in Player.
