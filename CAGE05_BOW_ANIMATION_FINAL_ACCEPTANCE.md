# CAGE 05 — BOW & ARROW FINAL ACCEPTANCE REPORT

**Project:** THE CAGE (`C:\Users\EDUKULLA DEEKSHITH\AntigravityProjects\hi`)  
**Episode:** Cage 05 — THE DRAGON (`Game/Cage05/Main.tscn`)  
**Engine:** Godot `4.7.2.stable` Forward+ Vulkan (Qualcomm Adreno X1-45)  
**Test Mode:** Isolated `--user-data-dir` (`scratch/ud_bow_audit`), `1280×720`, real `user://the_cage_save.json` untouched.

---

## 1. Authorized Changes Applied

1. **`Scripts/Core/ProtagonistRig.gd`** (backup: `scratch/backup_c05_bow_repair_20261222/ProtagonistRig.gd`):
   - `_mount_bow_visual()`: Fixed recurve limb X-rotation sign (`-sgn * 18.0`, `-sgn * 32.0`) and computed exact connected segment endpoints (`P0 -> P1 -> P2`) so upper/lower limbs and string tips (`±51.89, -19.69`) form one continuous recurve bow; offset `_bow_nock_marker` to `(-2.2, 3.5, -19.69)` so the arrow rests beside the grip instead of intersecting it.
   - `_update_bow_visual_pose()`: Added subtle limb flex (`limb_flex_cm = _bow_draw * 2.2`) during draw, hid `_bow_nocked_arrow` during the first half of `_bow_prepare_timer` so nocking reads naturally, and added a relaxed upright-forward carry pose in Idle.
   - `_aim_two_bone_ik_plus_y()` & `_apply_post_tree_aim_layers()`: Replaced static right-arm directions with continuous 2-bone analytical IK targeting `_bow_nock_marker.global_position` in `Skeleton3D` space, with smooth follow-through recoil at the cheek anchor (`_bow_release_timer`) and a cross-body nocking reach (`_bow_prepare_timer`), strictly gated behind `_has_bow`.
2. **`Game/Cage05/Cage05.gd`** (backup: `scratch/backup_c05_bow_repair_20261222/Cage05.gd`):
   - `_activate_bow_loadout()`: Switches `"fpp"` camera mode to `"mode_a"` third-person when equipping the bow so the third-person bow, arrow, and archery animations remain visible without modifying protected `PlayerController.gd`.

**Protected Files Untouched:** `PlayerController.gd`, `GameState.gd`, `MobileControls.gd`, `project.godot`, Dragon AI/damage/HP, and Cages 01–04, 06–07.

---

## 2. Final Acceptance Checklist

| Component | Required result | Status | Test Evidence (`task-6680`, `task-6681`, Visual Inspection) |
|---|---|---|---|
| **Idle** | PASS | **PASS** | `STAGE_1_IDLE`: `_bow_pivot.visible = true`, bow carried cleanly at left side (`01b_idle_side_3q.png`) without ground/leg clipping. |
| **Bow raise** | PASS | **PASS** | `STAGE_2_RAISE`: `_bow_aiming = true`, `_bow_aim_blend = 0.993`, `r_hand_to_nock_dist = 0.026 m` (`02b_raise_side_3q.png`), smooth OTS zoom (`FOV 48°`, `dist 1.45`). |
| **Arrow nocking** | PASS | **PASS** | `STAGE_3_PREPARE` (`R`): `_bow_prepare_timer` smoothly brings right hand across to nock (`r_hand_to_nock_dist = 0.131 m`, `03_prepare_nock.png`) with zero sideways bow tilt. |
| **Drawing** | PASS | **PASS** | `STAGE_4_DRAWING`: `_bow_draw = 0.901`, `nock_local_z = -50.34 cm`, right hand tracks string continuously (`r_hand_to_nock_dist = 0.036 m`, `04_drawing_mid_side.png`). |
| **Holding** | PASS | **PASS** | `STAGE_5_HOLD_A` / `STAGE_5_HOLD_B`: steady `_bow_draw = 1.0`, `nock_local_z = -53.69 cm`, `r_hand_to_nock_dist = 0.031–0.032 m` (`05a_hold_gameplay_cam.png`, `05b_hold_right_side.png`, `05c_hold_left_side.png`). |
| **Aiming** | PASS | **PASS** | `STAGE_6_AIM_UP` (`+25°` pitch): upper body, bow limbs, arrow, and right hand stay synchronized (`r_hand_to_nock_dist = 0.031 m`, `06_aim_pitched_up.png`). |
| **Release** | PASS | **PASS** | `FIRE_COUNTS`: `{ before: 10, after: 9, spawned: 1 }`; `nock_arr_vis = false`, single projectile launched, `EDGE_EARLY_RELEASE` cancels cleanly (`9 -> 9`). |
| **Follow-through** | PASS | **PASS** | `STAGE_7_RELEASE`: `_bow_release_timer = 0.113`, right hand recoils cleanly at cheek anchor without backpack clipping (`07_release_followthrough.png`). |
| **Recovery** | PASS | **PASS** | `STAGE_9_RECOVERY`: `_bow_aim_blend = 0.35`, smooth return to idle carry (`09_recovery_idle.png`); repeated `R` + rapid fire (`9 -> 8`) verified. |
| **Arrow projectile logic** | PASS | **PASS** | `FIRE_COUNTS` (`spawned: 1`), `EDGE_EARLY_RELEASE` (no fire `< 0.15`), `EDGE_RAPID_FIRE` (fires once), `MOVE_WHILE_AIMING_DIST = 1.0 m`. |
| **Dragon damage** | PASS | **PASS** | `DRAGON_HIT_CHECK`: `{ hp_before: 300, hp_after: 210, damage_applied: 90 }` — single-hit damage applied once. |
| **Ammunition handling** | PASS | **PASS** | `SHOP_PURCHASE`: `bow_10` (`sel_ok: true, conf_ok: true`, `arrows: 10`), decrements `10 -> 9 -> 8`, `EDGE_ZERO_AMMO` (`nocked: false, is_drawing: false`). |
| **Spear non-regression** | PASS | **PASS** | `SPEAR_NON_REGRESSION = true` (Chamber spear pickup and throw verified). |
| **Shared rig regression checks** | PASS | **PASS** | `task-6681` (`_test_shared_rig.gd`): `SHARED_RIG_REGRESSION={ "bow_vis_idle": false, "bow_vis_after": false, "state_info": { "state": "Combat", "clip": "Punch_Jab", ... } }` — non-bow Idle, Combat, Hammer, Spear, Flashlight, and Cage 06 pistol poses all run cleanly with bow hidden. |
| **Android input** | PASS only after real device/emulator test | **NOT TESTED** | No physical Android device or emulator connected (`ADB_NOT_INSTALLED`). |
