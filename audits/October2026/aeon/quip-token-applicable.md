# Aeon audit, October 2026: Findings that apply to `quip-token`

Source: *Quip Chain security audit*, Aeon, version v1.1 final, dated 2026-11-17
(`quip-chain-audit-v1.1-final.pdf` in this folder).

This file reproduces section 6 of the report for the 3 of 31 findings
that apply to `quip-token`. The text is converted from the PDF and keeps the wording of the
report. The PDF is the authoritative copy. Severities describe the audited pins. Statuses
are the results of the fix review of 2026-11-17.

## Applicable findings

| ID | Title | Severity | Status | Why it applies to this repository |
|---|---|---|---|---|
| [QUIP-23](#quip-23) | Token wiring skips explicit security pins when defaults match | Low | FIXED (fix review, Appendix E) | Target is `WireQuipTokenBase._planSendConfig`, `_planReceiveConfig` and `_ulnMatches` in `script/WireQuipTokenBase.sol` in this repository. |
| [QUIP-24](#quip-24) | Peer is set before the receive security config | Informational | FIXED (fix review, Appendix E) | Target is `WireQuipTokenBase._plan` and `_planPeerAndLibraries` in `script/WireQuipTokenBase.sol` in this repository. |
| [QUIP-25](#quip-25) | renounceOwnership leaves an irrevocable endpoint delegate | Informational | FIXED (fix review, Appendix E) | Target is `renounceOwnership` in `src/QuipToken.sol` in this repository. |

## Findings that do not apply

- QUIP-01: Low-slot genesis timestamp makes emission and staking mint decades of rewards.
- QUIP-02: Register-type verifier never finishes on a reachable all-Any join.
- QUIP-03: Status change between the target and voter snapshots breaks the desired count.
- QUIP-04: Keyless election winner poisons the historical validator count.
- QUIP-05: Copied historical root rejects a saved proof after the session ends.
- QUIP-06: Nominator exit consumes its unpaid reward page.
- QUIP-07: Validator exit blocks its nominators' era payout.
- QUIP-08: Self-vesting freeze blocks the solver's payout.
- QUIP-09: Stake unbonded after the election snapshot escapes its deferred slash.
- QUIP-10: Fully slashed approved validator stalls the election.
- QUIP-11: Released BABE key binds an equivocation to the wrong owner.
- QUIP-12: Commission raised after the voter snapshot takes the nominator share.
- QUIP-13: Miner-registry v1 to v2 migration strands deposits.
- QUIP-14: Mempool v1 migration strands job reward reserves.
- QUIP-15: open_order_ids decodes every order before applying its limit.
- QUIP-16: Dead-code DROP makes the verifier reject a valid program.
- QUIP-17: Negative depth cycle makes verification cost far more than its weight.
- QUIP-18: quantum-pow v0/v1 storage wipe strands miner deposits.
- QUIP-19: SCLR erases a recorded stack underflow.
- QUIP-20: Active key unprovable after one set_keys.
- QUIP-21: Epoch-boundary equivocation proof is built for the wrong session.
- QUIP-22: Reported equivocator keeps BABE authorship.
- QUIP-26: Reaped winner with a share below the existential deposit reverts settlement.
- QUIP-27: Over-cap expiry bucket stalls settlement for every user.
- QUIP-28: Open order has no per-solver cap and never prunes its solutions.
- QUIP-29: Solver registration takes no deposit.
- QUIP-30: Closed orders and their submissions are never pruned.
- QUIP-31: Omitted BABE VRF segment lets an incumbent grind its future key.

## Detailed findings

<a id="quip-23"></a>

### QUIP-23: Token wiring skips explicit security pins when defaults match

| Field | Value |
|---|---|
| Severity | Low |
| Status | FIXED (fix review, Appendix E) |
| Work package | WP5 |
| Scope questions | WP5-Q8 |
| Target | quip-token at 9bf35f0, script/WireQuipTokenBase.sol, WireQuipTokenBase._planSendConfig /_planReceiveConfig / _ulnMatches |

**Description.** The LayerZero wiring script script/WireQuipTokenBase.sol plans endpoint security through WireQuipTokenBase._planSendConfig / _planReceiveConfig / _ulnMatches. Those helpers compare the effective endpoint configuration against the Quip target settings and skip emitting the app-specific raw ULN and executor overrides whenever the genuine LayerZero defaults already match. The companion script/LzConfig.sol states that explicit pinning is meant to prevent a later change of defaults from affecting the token. Because the planner omits the explicit pins on a match, a token wired while defaults happen to match inherits whatever the library defaults later become. On an isolated Base Sepolia fork the proof-of-concept test wires a fresh token under matching two-DVN defaults, and after the library owner changes the defaults the token silently inherits the weaker 1 DVN receive setting. Saving the explicit raw overrides instead keeps the stronger configuration pinned.

**Severity rationale.** Low, as hardening with a concrete weaker config: a token wired while defaults match ends up with the 1 DVN receive setting once the defaults change. The trigger needs LayerZero's ULN302 library owners to first set defaults that exactly equal Quip's two DVNs, confirmations and executor, and later weaken them; a non-atomic deployment plays no part. The test impersonates those owners (vm.prank) for both steps. At the sampled fork block the real defaults were 4 DVN and 1 DVN across the scoped chains rather than the Quip target of 2 DVN, so the match condition is not met on any scoped chain today. No outsider control, forged delivery, mint, or live loss was shown.

**Exploit scenario.** On a Base Sepolia fork at block 48000000, the proof-of-concept test impersonates the real send and receive ULN302 library owners to set the endpoint defaults to the Quip two-DVN target, then wires a new token through the production planner. Because the effective defaults match, the planner emits no explicit app override, so no raw security pin is stored for the token. The library owners then change the defaults to 1 DVN and a different executor, and the token inherits the weaker settings. The untouched run exits non-zero with the VV-BUG-REPRODUCED marker, while the patched planner passes all 9 tests by storing the explicit pins. This is a controlled pre-deployment condition, not observed live administrator action.

**Reproduction.** Run inside quip-token/ (forks Base Sepolia at block 48000000; needs an RPC URL):

```sh
forge test --match-contract WireQuipToken_ExplicitPinFork -vv
```

**Expected:** fails on the untouched code at the pin, exiting non-zero and printing VV-BUG-REPRODUCED. Passes once fix.patch is applied. Files: handover/QUIP-23/.

**Recommendation.**

- Short term: Always emit the explicit app-specific ULN and executor pins through setConfig, even when the current effective defaults already match the Quip target, so a later default change cannot weaken the token. The proposed patch removes the match-and-skip shortcut in the planner and writes the raw security overrides unconditionally. Pairing this with an atomic wiring route keeps the receive quorum fixed at the intended 2 DVN.

<a id="quip-24"></a>

### QUIP-24: Peer is set before the receive security config

| Field | Value |
|---|---|
| Severity | Informational |
| Status | FIXED (fix review, Appendix E) |
| Work package | WP5 |
| Scope questions | WP5-Q8 |
| Target | quip-token at 9bf35f0, script/WireQuipTokenBase.sol, WireQuipTokenBase._plan /_planPeerAndLibraries |

**Description.** The LayerZero wiring planner WireQuipTokenBase._plan / _planPeerAndLibraries in script/WireQuipTokenBase.sol emits the setPeer call before it emits the receive-library and two-DVN receive-security calls. When the broadcast executes these calls in sequence, the remote peer is accepted while the effective receive quorum is still only 1 DVN. On a Base Sepolia fork at block 48000000 the proof-of-concept test shows the peer active before the Quip two-DVN receive security is in place, opening a short wiring window under the default receive quorum. An inbound message in that window still needs a packet verified by the default DVN, which LayerZero operates and which is also one of Quip's two required DVNs, so exploiting it needs control of that DVN. Only the DELEGATE_PK broadcast mode sends the calls as separate transactions; the documented Safe batch route is atomic. A proposed ordering patch moves the peer step after the receive-security configuration and closes that window. No forged packet, delivery, mint, or token balance change was demonstrated.

**Severity rationale.** Informational. The planner sets the peer before pinning the two-DVN receive configuration, so during a non-atomic broadcast the peer is briefly live under the default receive quorum. Exploiting this needs control of the LayerZero default DVN within a window of a few blocks, and the documented Safe batch route removes the window entirely. The test executes each planned call one at a time with vm.prank(OWNER); with the Safe batch no such intermediate state exists. This is hardening advice: set the peer last.

**Exploit scenario.** On a Base Sepolia fork at block 48000000, the proof-of-concept test runs the planner, executes each planned call one at a time with vm.prank(OWNER), and checks the state after setPeer but before the receive-security calls. At that point the remote peer is accepted while the receive library still requires only 1 DVN, which the test flags with VV-BUG-REPRODUCED and a failing assertion that the peer must not open before the two-DVN receive config. The proposed reordering patch passes the 9 tests by emitting the peer only after the two-DVN receive security. An actual malicious delivery in the window, and realistic attacker control of the default DVN, were not shown.

**Reproduction.** Run inside quip-token/ (forks Base Sepolia at block 48000000; needs an RPC URL):

```sh
forge test --match-contract WireQuipToken_PeerFirstFork -vv
```

**Expected:** fails on the untouched code at the pin, printing VV-BUG-REPRODUCED. Passes once the calls are reordered as described below. There is no patch file because the fix is a reorder. Files: handover/QUIP-24/.

**Recommendation.**

- Short term: Order the receive-library and two-DVN receive-security calls before setPeer, so the peer is never accepted while the effective quorum is only 1 DVN. The proposed patch reorders the planned calls to put the security configuration first, and wiring the whole batch atomically through a Safe transaction removes the window regardless of ordering.

<a id="quip-25"></a>

### QUIP-25: renounceOwnership leaves an irrevocable endpoint delegate

| Field | Value |
|---|---|
| Severity | Informational |
| Status | FIXED (fix review, Appendix E) |
| Work package | WP5 |
| Scope questions | WP5-Q7 |
| Target | quip-token at 9bf35f0, src/QuipToken.sol, renounceOwnership |

**Description.** The QuipToken constructor in src/QuipToken.sol sets the same address as both the Ownable owner and the LayerZero endpoint delegate. The contract inherits renounceOwnership from Ownable, which clears only the owner and leaves the stored endpoint delegate untouched. The LayerZero EndpointV2.setConfig path authorizes that stored delegate, so after ownership is renounced the former owner still holds the privilege to change the token's receive security on the endpoint. Renouncing ownership therefore does not relinquish control as expected; it strands an endpoint delegate that can no longer be revoked through the token. The retained power stays with the former owner, the same Quip multisig that is the endpoint delegate by design (README: "Owner = LayerZero delegate"), and the behavior is inherited unchanged from LayerZero OApp, as in the ZRO token the contract copies. No deploy script, Makefile target or document calls renounceOwnership.

**Severity rationale.** Informational. Renouncing ownership clears the owner but leaves the LayerZero endpoint delegate in place, so the former owner keeps endpoint configuration power. No deploy script or document plans a renounce, and the retained power stays with the same Quip multisig that holds it by design, as in the upstream ZRO token. This is hardening advice: clear the delegate in renounceOwnership if a renounce is ever planned.

**Exploit scenario.** The proof-of-concept is a Foundry test that deploys QuipToken with one address as both owner and delegate, then has that owner set a strong receive configuration of 2 DVN and 100 confirmations through the endpoint. The test has the owner call renounceOwnership through vm.prank (nothing in the repo does this), and the token owner becomes the zero address. An unrelated account still cannot change the endpoint config, but the former owner can, weakening the receive setting to 1 DVN and 1 confirmation, which the test reports with VV-BUG-REPRODUCED. This needs the owner to renounce, which no script or document plans.

**Reproduction.** Run inside quip-token/ (forks Base Sepolia at block 48000000; needs an RPC URL):

```sh
forge test --match-test test_vvPoc_renounceDelegateCannotChangeReceiveSecurity -vv
```

**Expected:** fails on the untouched code at the pin, exiting non-zero and printing VV-BUG-REPRODUCED. Passes once fix.patch is applied. Files: handover/QUIP-25/.

**Recommendation.**

- Short term: Revoke the endpoint delegate as part of renouncing ownership, so no stale privilege survives. The patch overrides renounceOwnership to call endpoint.setDelegate(address(0)) before super.renounceOwnership(), which clears the delegate so the former owner loses endpoint configuration power once the token is ownerless.
