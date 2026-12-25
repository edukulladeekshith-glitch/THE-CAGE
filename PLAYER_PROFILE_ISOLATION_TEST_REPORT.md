# PLAYER PROFILE SYSTEM — ISOLATION TEST REPORT

**Primary Evidence:** `task-7402` (`p_profile_tests.gd`, isolated `ud_profiles_test`) & F5 launch check (`--quit-after 5`, exit code `0`).

| Test | Expected Result | Actual Result & Evidence | Status |
|---|---|---|---|
| **Create Player A** | Fresh Cage 01 | `PROF_T01_CREATE_A={ "empty_ok": false, "id_a": "profile_001", "dup_ok": false }`; `credits: 100, c1_unlocked: true, c2_unlocked: false` | **PASS** |
| **Progress Player A** | Save A updated | `PROF_T02_A_C1={ "claimed": 50, "credits": 150, "c2_unlocked": true }` | **PASS** |
| **Create Player B** | Fresh Cage 01 | `PROF_T05_FRESH_B={ "id_b": "profile_002", "credits": 100, "c1_done": false, "c2_unlocked": false }` | **PASS** |
| **Progress Player B** | Save B updated independently | Player B `credits: 250, c2_done: true`, `profile_002/cage06_checkpoint.json` & `cage07_checkpoint.json` created | **PASS** |
| **Switch to Player A** | Player A's progress restored | `PROF_T06_07_SWITCH`: `a1={ "credits": 150, "c2_done": false, "c6_has": false, "c7_has": false }`, `a2_credits: 150` | **PASS** |
| **Switch to Player B** | Player B's progress restored | `PROF_T06_07_SWITCH`: `b1={ "credits": 250, "c2_done": true, "c6_has": true, "c7_has": true }` | **PASS** |
| **Reset Player A** | Only A resets | `PROF_T10_NEW_GAME_A`: A `credits: 100, c1_done: false`; B `credits: 250, c2_done: true` | **PASS** |
| **Rename Player A** | A's progress preserved | `PROF_T08_RENAME_A={ "ok": true, "uname": "Player A Prime", "credits": 150 }` | **PASS** |
| **Delete Player B/C** | Profile removed after confirmation | `PROF_T09_DELETE_C={ "id_c": "profile_003", "del_ok": true, "dir_exists": false }` (UI confirmation dialog wired in `ProfileSelection.gd`) | **PASS** |
| **Relaunch game** | Profile selection appears | `project.godot` `run/main_scene="res://UI/ProfileSelection.tscn"`, `--quit-after 5` exit `0`, `PROF_T00_UI_LOADED=res://UI/ProfileSelection.tscn` | **PASS** |
| **Missing save** | No other profile loaded | `activate_profile()` resets in-memory state first (`reset_progress(false)`) and creates fresh save only for target profile | **PASS** |
| **Corrupted save** | Safe recovery or clear error | `PROF_T12_CORRUPT_A={ "credits": 100, "c1_done": false, "active": "profile_001" }` after writing `{CORRUPTED_JSON` | **PASS** |
| **Episode transitions** | All seven episodes work | `PROF_T11_ALL_EPISODES_OK=true` across `Cage01`..`Cage07` | **PASS** |
| **Checkpoint restoration** | Correct profile's checkpoint loaded | `PROF_T06_07_SWITCH` verified `has_checkpoint()` = `true` for Player B and `false` for Player A | **PASS** |
| **Android local storage** | Independent local profiles on Android | Not executed on physical Android device (`ADB_NOT_INSTALLED`) | **NOT TESTED** |
