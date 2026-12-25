# CAGE 05 — GAMEPLAY FEATURE INVESTIGATION

**Project:** `C:/Users/EDUKULLA DEEKSHITH/AntigravityProjects/hi`  
**Engine:** Godot `4.7.2.stable.official.ed1daf0bf` (Forward+)  
**Mode:** Strictly Read-Only Investigation (zero project files or production saves modified)

---

## Executive Summary

All four Cage 05 features (**Spear Pickup**, **Spear Throwing**, **Designated Teleport Target**, and **Bow-and-Arrow Purchase Dashboard**) **exist and function when `GameState` has fresh Cage 05 flags** (`cage05_spear_obtained = false`, `cage05_bow_purchased = false`, `cage05_dragon_defeated = false`, verified in `task-7189`).

However, **in normal gameplay / replay against an existing save** (`task-7178`, where `user://the_cage_save.json` has `cage05_bow_purchased = true` and `cage05_dragon_defeated = true`), **all four features disappear / are bypassed** on scene load.

---

## Findings

### Finding C05-01 — Saved-Stage Auto-Skip Hides Spear, Target & Bow Shop Dashboard
- **Severity:** **Critical**
- **Exact Scene & Script Paths:**
  - `Game/Cage05/Cage05.gd:194-205` (`_restore_saved_stage_if_any()`)
  - `Game/Cage05/Cage05.gd:616-668` (`_teleport_into_forest_immediate()`)
  - `Scripts/Core/GameState.gd:13` (`TEMPORARY_SESSION_ONLY_RESET_ON_LAUNCH = false`)
  - `Scripts/Core/GameState.gd:126-131` (`cage05_completed`, `cage05_spear_obtained`, `cage05_dragon_defeated`, `cage05_bow_purchased`)
- **Reproducible Evidence:**
  - **`task-7178` (Normal launch against persisted save: `bow: true, dragon: true, credits: 1350`):**
    `C05_START_NODES={ "state": 4, "player_pos": (0.0, 0.003832, -225.5), "sp_vis": false, "sp_avail": true, "tt_pos": (0.0, 2.5, -9.88), "tt_vis": true, "shop_vis": false }`
    `C05_PICKUP={ "picked": false, "state": 4, "has_spear": false }`
    `C05_AFTER_THROW={ "state": 4, "tt_triggered": false, "shop_vis": false, "shop_pkgs": 3 }`
  - **`task-7189` (Isolated fresh state: `spear: false, bow: false, dragon: false, credits: 600`):**
    `C05_START_NODES={ "state": 0, "player_pos": (0.0, 0.0, 5.0), "sp_pos": (-4.5, 0.0, -2.5), "sp_vis": true, "sp_avail": true, "tt_pos": (0.0, 2.5, -9.88), "tt_vis": true, "shop_vis": false }`
    `C05_PICKUP={ "picked": true, "state": 1, "has_spear": true }`
    `C05_AFTER_THROW={ "state": 3, "tt_triggered": true, "shop_vis": true, "shop_pkgs": 3 }`
    Verified visually in `c05_01_chamber_spear.png`, `c05_02_target.png`, `c05_03_bow_shop.png`.
- **Actual vs Expected Behaviour:**
  - *Expected:* Entering Cage 05 for a new run or replay starts in `CHAMBER_EXPLORE` (`state = 0`) with the Spear visible, Teleport Target active, and Bow Shop Dashboard opening upon forest entry.
  - *Actual:* If `cage05_bow_purchased` is `true` (and `cage05_completed` is `true`, so `_restore_saved_stage_if_any()` falls through line 195 to line 198), `Cage05.gd:198-199` immediately calls `_teleport_into_forest_immediate(true)`, hiding `Spear_Pickup` (`sp_vis = false`), bypassing `TeleportTarget`, skipping `BowShopDashboard` (`FOREST_SHOP`), and spawning the player directly in `FOREST_COMBAT` (`state = 4`) at `(0, 0, -225.5)` even though `cage05_dragon_defeated` is already `true`.
- **Root Cause:** `_restore_saved_stage_if_any()` in `Cage05.gd:194-200` unconditionally fast-forwards to `FOREST_COMBAT` whenever `cage05_bow_purchased` is `true`, and `Cage05.gd` does not reset Cage 05 stage flags on a direct scene launch or completed-cage replay.
- **Recommended Minimal Fix:** In `Cage05.gd:_restore_saved_stage_if_any()`, if `GameState.cage05_completed` is `true` (or if `dragon_defeated` is `true` on a fresh replay), call `GameState.reset_cage5_for_replay(false)` instead of fast-forwarding to `FOREST_COMBAT`.
- **Files Needing Modification:** `Game/Cage05/Cage05.gd` (and verify `GameState.prepare_cage_entry(5)`).
- **Dependencies & Regression Risks:** Preserve mid-run checkpoint resume when `cage05_completed == false` and `cage05_bow_purchased == true` (player actually died or paused mid-forest before defeating Dragon).

---

### Finding C05-02 — Bow Shop Dashboard Cancellation Leaves Player in `FOREST_SHOP` Without Re-Entry Guidance if Booth Missed
- **Severity:** **Low**
- **Exact Scene & Script Paths:**
  - `Game/Cage05/BowShopDashboard.gd:46-50` (`close_dashboard()`)
  - `Game/Cage05/Cage05.gd:690-696` (`_on_shop_dashboard_closed()`)
  - `Game/Cage05/Cage05.gd:655` (`_spawn_dragon_in_forest()` runs *before* `BowShopDashboard` opens)
- **Actual vs Expected Behaviour:**
  - `_teleport_into_forest_immediate()` spawns and activates the Dragon at line 655 (`_spawn_dragon_in_forest()`) *before* opening `BowShopDashboard` at line 664. While `BowShopDashboard` is open (or if the player presses Cancel), the Dragon is already flying in the arena.
- **Root Cause:** `_spawn_dragon_in_forest()` is called before package selection (`_on_bow_package_purchased`) rather than pausing Dragon attacks until `FOREST_COMBAT` begins.
- **Recommended Minimal Fix:** Keep Dragon idle/non-hostile during `SequenceState.FOREST_SHOP` until `_on_bow_package_purchased` transitions to `FOREST_COMBAT`.
- **Files Needing Modification:** `Game/Cage05/Cage05.gd`, `Game/Cage05/Dragon.gd`.
- **Dependencies & Regression Risks:** Low; ensure Dragon 4–5 arrow combat balance and animations remain untouched.

---

### Finding C05-03 — `SpearPickup` Initial Availability Bound to `GameState.cage05_spear_obtained`
- **Severity:** **Medium**
- **Exact Scene & Script Paths:**
  - `Game/Cage05/SpearPickup.gd:63-64` (`if GameState.cage05_spear_obtained: _set_available(false)`)
  - `Scripts/Core/PlayerController.gd:318` (`GameState.cage05_spear_obtained = false` on throw)
- **Actual vs Expected Behaviour:**
  - If a previous run saved `cage05_spear_obtained = true` before throwing, `SpearPickup` hides itself on `_ready()` even if `player` doesn't visually hold the spear or if the player re-enters without calling `prepare_cage_entry(5)`.
- **Root Cause:** `SpearPickup._ready()` checks `GameState.cage05_spear_obtained` independently of `Cage05.gd`.
- **Recommended Minimal Fix:** Covered by C05-01 (`reset_cage5_for_replay(false)` when starting a replay of completed Cage 05).
- **Files Needing Modification:** `Game/Cage05/Cage05.gd`.
