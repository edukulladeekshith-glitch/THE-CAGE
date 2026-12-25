# PLAYER PROFILE SYSTEM — REGRESSION TESTS

**Test Script:** `p_profile_tests.gd` (`task-7402`, isolated root `ud_profiles_test`)

| # | Test Requirement | Observed Result | Status |
|---|---|---|---|
| 1 | Create Player A (plus empty & case-insensitive dup check) & start Cage 01 | `empty_ok: false`, `dup_ok: false`, `id_a: "profile_001"`, `credits: 100, c1_unlocked: true, c2_unlocked: false` | **PASS** |
| 2 | Complete Cage 01 & earn coins | `claimed: 50, credits: 150, c2_unlocked: true` | **PASS** |
| 3 | Simulate exit & relaunch | In-memory reset + `activate_profile("profile_001")` | **PASS** |
| 4 | Select Player A & verify saved progress | `credits: 150, c1_done: true, c2_unlocked: true` | **PASS** |
| 5 | Create Player B & verify fresh progress | `id_b: "profile_002", credits: 100, c1_done: false, c2_unlocked: false` | **PASS** |
| 6 | Advance Player B without changing Player A | Player B `credits: 250, c2_done: true`, isolated `profile_002/cage06_checkpoint.json` & `cage07_checkpoint.json` | **PASS** |
| 7 | Switch between both profiles repeatedly (A → B → A) | `a1.credits: 150, a1.c6_has: false`; `b1.credits: 250, b1.c6_has: true`; `a2_credits: 150` | **PASS** |
| 8 | Rename Player A & verify progress intact | `ok: true, uname: "Player A Prime", credits: 150` | **PASS** |
| 9 | Delete test profile C with confirmation | `id_c: "profile_003", del_ok: true, dir_exists: false` | **PASS** |
| 10 | Reset Player A via New Game & verify Player B untouched | Player A `credits: 100, c1_done: false`; Player B `credits: 250, c2_done: true` | **PASS** |
| 11 | Episode transitions Cage01–Cage07 | `PROF_T11_ALL_EPISODES_OK=true` | **PASS** |
| 12 | Corrupted `progress.save` on Player A without loading B | `credits: 100, c1_done: false, active: "profile_001"` | **PASS** |
| 13 | Fresh Profile D after completed session (no stale flags) | `credits: 100, c1: false, c5_drag: false, c7: false` | **PASS** |
