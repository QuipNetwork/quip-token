# Aeon audit, October 2026: Remediation in `quip-token`

This file records how `quip-token` answers each finding in `quip-token-applicable.md`.
All 3 applicable findings are fixed. No applicable finding is open.

## Basis

| Item | Value |
|---|---|
| Report | *Quip Chain security audit*, Aeon, v1.1 final, 2026-11-17 |
| Audited pin | `9bf35f0` on `audit-october-2026` |
| Remediation base | `9bf35f0` on `audit-october-2026` |
| Remediation branch | `aeon-audit-October2026-remediation` |
| Remediation merge | `6fe74cf` merges !2 at head `e99fd47` |
| Aeon fix-review head | `e99fd47`, the same commit as the head of !2 |

Appendix E of the report lists `e99fd47` as the reviewed head and marks
QUIP-23, QUIP-24 and QUIP-25 as fixed.

## Findings

Each commit identifier is a commit on the remediation branch.

| Finding | Commit | Remediation |
|---|---|---|
| QUIP-23 | `e895a59` | Fixed by a different method. The report recommends that the planner always write the explicit ULN and executor pins. Instead, the planner in `script/WireQuipTokenBase.sol` now reads the app-specific overrides through `getAppUlnConfig` and `executorConfigs`. It skips a write only when those overrides already hold the target values. Defaults that match no longer count as a pin. The optional DVN count stays at the NIL marker, so a later default cannot add optional DVNs. The fork test `WireQuipToken_ExplicitPinFork` covers the reported case. |
| QUIP-24 | `e895a59` | Fixed as recommended. The planner now emits the send and receive security configuration first, then selects the libraries, then calls `setPeer`. `_planPeerAndLibraries` is renamed to `_planLibrariesAndPeer`. The fork test `WireQuipToken_PeerFirstFork` covers the reported case. A multisig plan must keep this call order. |
| QUIP-25 | `e895a59` | Fixed as recommended. `QuipToken.renounceOwnership` in `src/QuipToken.sol` calls `endpoint.setDelegate(address(0))` before it renounces ownership. If the revocation fails, the call reverts and the owner keeps ownership. The tests in `test/QuipToken/behaviors/renounceOwnership.t.sol` cover a separate delegate, unauthorized callers and a failed revocation. |

## Related changes

`e99fd47` adds `scripts/reproduce-audit-j.py`. The script downloads pinned
Foundry 1.9.0 and Bun 1.4.4 releases, verifies their checksums, and runs the
full test suite against an export of `e895a59`. It does not change the
contract or the deploy scripts.

## Open work before a deployment

The report leaves the wiring procedure to Quip. It notes that one
atomic Safe batch removes the QUIP-24 window, whatever the call order. Use one
batch for each chain when the token is wired.

The squashed copy of these commits on `main` is `dd3966b` (merge request !3).
It has a different hash, so `main` and this branch hold the same fix under
different commit identifiers.
