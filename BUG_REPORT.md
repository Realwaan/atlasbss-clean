# Atlas Clean v1.4.1 defect report

Local tests used simulated UI events, fictional values and an in-memory filesystem. The [live audit](LIVE_AUDIT.md) also reproduced the two search issues in a running session. The updated workspace build has not been verified in Player.

| Impact | Reproduction | Local result |
| --- | --- | --- |
| Private values visible in search | Set fixture values for both webhook URLs, the disconnect ID and dashboard key. Search by ID. | All four results display “Private”. The values stay out of the results. |
| Confirmation could act on a different target | Press Delete for profile A, select B, then press Delete again within four seconds. | Changing the target requires a fresh confirmation. The test observes the confirmation callback without deleting files. |
| Invalid imports reset a profile | With a custom title set, paste an array, an unknown or private-only object, a null-only object, or a title of the wrong type. | Invalid imports leave settings intact. An explicit `{}` still resets defaults. Older empty profiles saved locally as `[]` remain readable. |
| Unreadable private file overwritten on save | Force a decoder error while loading the secrets file and then change a normal preference. | The profile can still save. Private edits are rejected until a successful reload, and the damaged file remains unchanged. |
| Stale private values survived removal | Remove a private field in the saved data, then reload the profile. | The missing field returns to its default. |
| UI bindings survived destruction or disappeared too early | Open a replacement widget under the same ID, destroy the old one, then update the setting. Destroy dropdowns, labels and the color picker. | The active binding survives. Destroyed controls release their update and close callbacks. |
| A listener could suppress its neighbor | Unsubscribe during a change notification. | Existing listeners receive the event once each. |
| Search ignored section names | Search for “User Interface” in the live panel. It returned no matches. | The same query now finds Window Title in the local test. Clicking the result and pressing Enter on a separate search both navigate to Settings. |
| Search displayed “Placeholder...” | Open Search with an empty query. | The real input widget now suggests searching by name, section or ID. The empty state gives two examples. |
| Missing membership data threw an error | Supply a cache without a group list and click a restricted switch. | The value stays off and the UI reports unavailable data. |
| Empty dropdown clicks had no response | Open a dropdown with no available values. | The control displays a warning. Missing option catalogs remain unresolved. |

## Open findings

- Two live Settings clicks left Home visible. Simulated clicks on the production tab buttons passed in both layouts, including a direct Home to Settings transition. Live input delivery remains inconclusive.

- The Robo Bear Challenge tab has no active runner. It accounts for 52 unmatched IDs. The full [control matrix](FEATURE_MATRIX.md) separates UI behavior from feature implementation.
- Follow Player has only the default choice. The two hive bee-type dropdowns have no supplied choices. A simulated click cannot establish a useful selection for any of these three controls.
- Dashboard sync is unavailable. No external delivery was attempted.
- The mock tween completes immediately. It can verify the requested duration, final position and cleanup in the fixture. It cannot establish animation smoothness or real collision behavior.

## Regression commands

Run `python tests/run_tests.py --units-only` for the isolated checks. Use `python tests/run_tests.py --matrix` for the full build comparison, compilation checks, offline suite and regenerated inventory.
