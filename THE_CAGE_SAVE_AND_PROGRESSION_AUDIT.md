# THE CAGE — SAVE, REWARD & PROGRESSION AUDIT

**Engine:** Godot `4.7.2.stable` | **Evidence:** `task-6875`, `Scripts/Core/GameState.gd`

---

## 1. Coin Economy & Reward Progression (`task-6875`)

| Check | Expected | Observed (`task-6875`) | Classification |
|---|---|---|---|
| **Fresh Save Balance & Unlocks** | `100` coins, only Cage 01 unlocked | `FRESH_SAVE={ "credits": 100, "unlocked": { 1: true, 2..7: false } }` | **PASS** |
| **Reward Progression (Cages 01–07)** | `100 -> 150 -> 250 -> 400 -> 600 -> 850 -> 1150 -> 1550` | `balances: [100, 150, 250, 400, 600, 850, 1150, 1550]` | **PASS** |
| **Duplicate Reward Prevention** | `0` coins on 2nd `claim_cage_reward()` | `duplicate_claims: [0, 0, 0, 0, 0, 0, 0]` | **PASS** |
| **Save & Load Persistence** | `1550` saved & reloaded cleanly | `SAVE_PERSISTENCE={ "saved": 1550, "load_ok": true, "loaded": 1550 }` | **PASS** |
| **Corrupted JSON Handling** | Returns `false` cleanly without crashing | `corrupt_load_ok: false` (logs JSON parse error, preserves in-memory reset) | **PASS** |
| **Temporary Session Reset Flag** | `TEMPORARY_SESSION_ONLY_RESET_ON_LAUNCH = false` | Confirmed `false` in `GameState.gd:13` | **PASS** |

---

## 2. Clue, Weapon Purchase & Checkpoint Findings

| System | Behavior & Reference | Classification |
|---|---|---|
| **Clue Cost & Purchase** | Cages 02–03 charge `50%` of current credits (`purchase_clue`); Cages 06–07 halve completion reward (`get_cage_reward` L199–202). | **PASS** |
| **Cage 05 Bow Purchase** | `purchase_cage05_bow()` deducts coins once via `spend_coins()` and persists `cage05_bow_purchased`, `cage05_bow_package`, `cage05_arrows_remaining`. | **PASS** |
| **Cage 04 & 05 Replay / Re-entry** | `GameState.prepare_cage_entry(4/5)` calls `reset_cage4_for_replay(false)` / `reset_cage5_for_replay(false)` unconditionally, wiping mid-cage progress if the player returns to Dashboard and re-enters. | **RISK** |
| **Cage 06 & 07 Checkpoints** | Isolated `EpisodeSaveService.gd` / `CopySaveService.gd`. In Cage 06, dying **before** the first checkpoint keeps mid-run flags dirty (`EDGE_C06_RETRY_NO_CHK_FUSE_STILL_TRUE=true`). | **FAIL** |
| **Restart / Return to Dashboard** | Neither `MobileControls._on_restart_cage_pressed()` nor `_on_return_dashboard_confirmed()` resets permanent coins, unlocks, or claimed rewards. | **PASS** |
