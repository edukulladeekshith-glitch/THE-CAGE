# THE CAGE — PHASE 1: STATE, SCENE & PROGRESSION REPAIR REPORT

**Status:** **PASS** (`task-6928`)  
**Backup Location:** `scratch/backup_master_stab_20261225/`

---

## 1. Repairs Implemented

1. **Double Dashboard Initialization (`Scripts/Core/GameState.gd` → `_ready()`, `open_dashboard()`):**
   - Removed `call_deferred("open_dashboard")` from `GameState._ready()` so `project.godot` (`run/main_scene="res://UI/MainDashboard.tscn"`) loads `MainDashboard` exactly once and `--scene` direct launches are no longer hijacked.
   - Added `is_transitioning` guard + deferred `_deferred_change_scene(DASHBOARD_SCENE)` inside `open_dashboard()`.
2. **Completion Overlay Cancellation (`UI/CompletionRewardOverlay.gd` → `_on_cancel_pressed()`):**
   - Removed the conflicting `GameState.open_dashboard()` call after `_restore_scene_after_cancel()` so `CANCEL` cleanly closes the overlay, restores HUD/exit/player input, and remains in the episode without triggering duplicate navigation or rewards.
3. **Cage 06 Retry Without Checkpoint (`Game/Cage06/LockdownEpisodeController.gd` → `_on_retry_pressed()`):**
   - Added full temporary-state reset when `not SaveService.has_checkpoint()`: `inventory.deserialize({})`, `fuse_box_opened = false`, `fuse_inserted = false`, `breakers_routed = false`, `generator_started = false`, `exit_unlocked = false`, `reveal_shown = false`, prop/door transforms, red emergency LEDs, and `player.global_position = _fac["spawn"]`.

## 2. Phase 1 Regression Gate (`task-6928`, `--user-data-dir scratch/ud_phase1_gate`)
- `FRESH_SAVE={ "credits": 100, "unlocked": { 1: true, 2..7: false } }` — **PASS**
- `REWARD_PROGRESSION={ "balances": [100, 150, 250, 400, 600, 850, 1150, 1550], "duplicate_claims": [0, 0, 0, 0, 0, 0, 0] }` — **PASS**
- `SAVE_PERSISTENCE={ "saved": 1550, "load_ok": true, "loaded": 1550, "corrupt_load_ok": false }` — **PASS**
- `TRANSITION_5X_REP_1..5`: `dash_to_c1: true, c4_to_c5: true, c5_to_c6: true, c6_to_c7: true, paused: false, pause_open: false, orphan_nodes: 0.0` (5/5) — **PASS**
- `EDGE_COMPLETION_CANCEL_SCENE=res://Game/Cage01/Main.tscn` — **PASS**
- `EDGE_C06_RETRY_NO_CHK_FUSE_STILL_TRUE=false` — **PASS**
