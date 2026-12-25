# PLAYER PROFILE SAVE RELIABILITY REPORT

**Project:** `C:/Users/EDUKULLA DEEKSHITH/AntigravityProjects/hi`  
**Engine:** Godot `4.7.2.stable.official.ed1daf0bf` (Forward+)  
**Backup Recovery Point:** `C:\Users\EDUKULLA DEEKSHITH\AntigravityProjects\hi_patch_bak_20261225`

---

## 1. Files Changed

- `Scripts/Core/ProfileManager.gd`: Added `atomic_write_json()`, `read_json_dict_with_recovery()`, and `_parse_json_dict_file()`; routed `_write_json_dict()` and `_read_json_dict()` (`profiles_index.json`, `profile.json`, `inventory.save`) through atomic write + `.bak` recovery.
- `Scripts/Core/GameState.gd`: Routed `save_progress()` and `load_progress()` (`progress.save`) through `atomic_write_json()` and `read_json_dict_with_recovery()`; updated `activate_profile()` so corrupted primary+backup never silently initializes a damaged profile as a new player; added `last_profile_error` and `last_profile_recovered`.
- `Game/Cage07/CopySaveService.gd`: Routed `save_checkpoint()` and `load_checkpoint()` (`cage07_checkpoint.json`) through `atomic_write_json()` and `read_json_dict_with_recovery()`; updated `clear_checkpoint()` to remove `.bak` and `.tmp`.
- `UI/ProfileSelection.gd`: Added `_error_dialog` (`AcceptDialog`) to display `GameState.last_profile_error` when both primary and backup saves are corrupted, and `.bak` recovery notice when recovered.
- `UI/MainDashboard.gd`: Fixed `get_theme_stylebox()` / `get_theme_color()` API call on `SwitchProfileButton` (caught by `task-7447`).

## 2. Save & Recovery Strategy

- **Atomic Write (`ProfileManager.atomic_write_json`):**
  1. Write JSON to `<path>.tmp`, `flush()`, and `close()`.
  2. Re-open and validate `<path>.tmp` parses as a `Dictionary` (abort without touching primary or `.bak` on failure).
  3. If primary exists and is valid JSON `Dictionary`, copy primary to `<path>.bak` (never overwriting a good `.bak` with a damaged primary).
  4. Replace primary with `<path>.tmp` via `rename_absolute` (with `copy_absolute` fallback, restoring `.bak` if replacement fails).
  5. Verify the resulting primary parses as a `Dictionary`.
- **Recovery (`ProfileManager.read_json_dict_with_recovery`):**
  - Prefer valid primary; if missing or corrupted, inspect `<path>.bak`, restore `.bak` → primary if valid, and flag `recovered_from_bak = true`.
  - If both primary and `.bak` are corrupted, return `corrupted = true, ok = false` without overwriting either file.

## 3. Acceptance Test Results (`p_save_reliability_tests.gd`, `p7_regression.gd`)

| Test | Observed Evidence | Status |
|---|---|---|
| **1. Normal save & reload** | `REL_T01_NORMAL={ "prim_exists": true, "bak_exists": true, "credits": 250 }` | **PASS** |
| **2. Interrupted `.tmp` write** | `REL_T02_TRUNC_TMP={ "credits": 250, "recovered": false }` (truncated `.tmp` ignored) | **PASS** |
| **3–4. Corrupted primary + valid `.bak`** | `REL_T03_04_CORRUPT_PRIM={ "ok": true, "recovered": true, "credits": 250 }` | **PASS** |
| **5. Missing primary + valid `.bak`** | `REL_T05_MISSING_PRIM={ "ok": true, "recovered": true, "prim_restored": true, "credits": 250 }` | **PASS** |
| **6. Both primary & `.bak` corrupted** | `REL_T06_BOTH_CORRUPT={ "ok": false, "err": "Save file and backup are both corrupted...", "not_overwritten": true }` | **PASS** |
| **7–8. Repeated saves & switching (2 profiles)** | `REL_T07_08_REPEAT_SWITCH={ "b_credits": 150, "c_credits": 250 }` | **PASS** |
| **9. Cage 07 checkpoint recovery** | `REL_T09_C7_RECOVERY={ "ok": true, "cp_id": "cp_1" }` | **PASS** |
| **10. Legacy migration** | `REL_T10_LEGACY={ "leg_write": true, "imported_credits": 777 }` | **PASS** |
| **11. Android filesystem behaviour** | Not executed on physical Android device (`ADB_NOT_INSTALLED`) | **NOT TESTED** |

## 4. Remaining Risks
- Android-specific `user://` filesystem rename/copy behaviour has not been verified on a physical Android device.
