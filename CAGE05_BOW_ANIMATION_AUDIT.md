# CAGE 05 — BOW & ARROW ANIMATION AUDIT

**Project:** THE CAGE (`C:\Users\EDUKULLA DEEKSHITH\AntigravityProjects\hi`)  
**Episode:** Cage 05 — THE DRAGON (`Game/Cage05/Main.tscn`)  
**Engine:** Godot `4.7.2.stable` Forward+ Vulkan (Qualcomm Adreno X1-45)  
**Test Mode:** Isolated `--user-data-dir`, `1280×720`, third-person `mode_a` + FPP check (`task-6609`), read-only audit (no project files modified).

---

## Executive Verdict

**Does the bow look and behave like a polished third-person action game?** **NO — FAIL (Gameplay/Projectile Logic PASS, Visuals & Character Animation FAIL).**

While the **input → projectile → Dragon damage** pipeline works reliably (single arrow spawn, draw-strength scaling, early-release cancel, zero-ammo guard, single-hit Dragon damage, spear non-regression), the **character animation and bow 3D model** have severe visual defects observed directly in runtime screenshots:
1. **Broken/disconnected bow geometry** (`_mount_bow_visual()`): upper and lower recurve limb segments are visibly detached from the grip and from each other, with the bowstring floating in empty air.
2. **Right hand does not touch the bowstring or arrow nock** (`r_hand_to_nock_dist = 0.551 m` at full draw): the right hand floats behind the right ear/shoulder while the string pulls back on its own.
3. **Abrupt draw/release snaps & no continuous draw interpolation** on the right arm (`_bow_draw > 0.15` hard branch).
4. **Arrow clipping** through the left hand/grip at full draw and through the character's chest/forearm during raise, draw, and prepare (`R`).
5. **Invisible bow in default `"fpp"` camera mode** (`INITIAL_CAM_MODE=fpp` hides `_bow_pivot` with no `_fpp_bow` equivalent).

---

## 1. Stage-by-Stage Audit Results

| Stage | Result | Observed Runtime & Visual Behavior |
|---|---|---|
| **1. Idle** | **FAIL** | Bow is visible (`_bow_pivot.visible = true` in `mode_a`), `_bow_aim_blend = 0.35`, left arm holds a stiff forward carry pose, but the disconnected lower bow limbs and nocked arrow point downward into the ground/rock (`01b_idle_side_3q.png`, `nock_arr_pos.y = 0.257 m`). In default `"fpp"` mode, bow is completely invisible (`_is_fpp = true`). |
| **2. Bow raise** | **FAIL** | `_bow_aiming = true`, `_bow_aim_blend` ramps smoothly to `0.997` (`02b_raise_side_3q.png`). Left arm raises toward aim, `Spine02` twists `+20°`, and camera zooms cleanly (`FOV 48°`, `dist 1.45`). However, the broken bow limbs and chest-clipping arrow fletching are immediately visible, and the right hand stays `0.500 m` away from the nock. |
| **3. Arrow nocking (`R`)** | **FAIL** | `_prepare_next_arrow()` sets `_arrow_nocked = true`, plays `_bow_nock_audio`, and triggers `_bow_prepare_timer = 0.34 s`. Visually (`03_prepare_nock.png`), there is **no nocking animation**: the bow tilts sideways across the waist, the arrow clips through the left forearm, and the right hand hangs at the right hip (`r_hand_to_nock_dist = 0.757 m`). |
| **4. Drawing** | **FAIL** | `_draw_amount` ramps smoothly from `0.12` to `1.0` over `0.65 s` (`DRAW_TIME_SEC`), and `_bow_nock_marker.position.z` pulls back from `-18.5` to `-52.5` cm (`04_drawing_mid_side.png`). However, the right forearm snaps at `_bow_draw > 0.15` instead of smoothly tracking the string, and stays `0.486–0.551 m` away from the nock. |
| **5. Holding (Full Draw)** | **FAIL** | Steady hold without timer jitter (`STAGE_5_HOLD_A` vs `STAGE_5_HOLD_B`: `_bow_draw = 1.0`, `nock_local_z = -52.5`). However, visually (`05a_hold_gameplay_cam.png`, `05b_hold_right_side.png`, `05c_hold_left_side.png`), the right hand is empty behind the right ear (`0.551 m` from the nock), the arrow passes through the bow grip/left knuckles, and the bow limbs are detached. |
| **6. Aiming (Pitch/Yaw)** | **FAIL** | Upper body, bow pivot, and arrow track `camera_pitch` (`+25°` tested in `06_aim_pitched_up.png`, `bow_fwd.y` tilts up), and reticle scales `1.0 -> 0.65` with color shift. However, the right hand remains behind the ear misaligned with the pitched arrow nock (`r_hand_to_nock_dist = 0.568 m`). |
| **7. Release** | **PASS (Logic) / FAIL (Anim)** | Releasing LMB spawns **1** `Cage05ArrowProjectile`, decrements `cage05_arrows_remaining` by **1** (`10 -> 9`), hides `_bow_nocked_arrow` (`nock_arr_vis = false`), and plays `_bow_release_audio`. Visually (`07_release_followthrough.png`), the bowstring snaps back (`nock_local_z = -18.5`), while the right hand simply moves forward in open air (`r_hand_to_nock_dist = 0.595 m`) with `RightFist` still partially clenched. |
| **8. Follow-through** | **FAIL** | `_bow_release_timer = 0.28 s` holds `r_fore_dir = Vector3(0.45, 0.18, 0.65)` (`07_release_followthrough.png`), which points the right arm forward-outward from the shoulder rather than following through from the cheek/string anchor. |
| **9. Recovery** | **PASS (State) / FAIL (Visual)** | Releasing RMB returns `_bow_aiming = false`, `_bow_aim_blend -> 0.35`, and camera returns to `mode_a` smoothly (`09_recovery_idle.png`). Repeat shots (`R` -> LMB) work reliably, though the carried bow remains visually broken. |

---

## 2. Animation & Rig Inspection Details

### Exact Node & Animation Names
- **Character Root:** `Cage05/Player` (`Scripts/Core/PlayerController.gd`) → `BodyPivot/ProtagonistRig` (`Scripts/Core/ProtagonistRig.gd`)
- **Skeleton:** `survivor_protagonist/Armature/Skeleton3D` (scale `0.01`, bone offsets in cm)
- **Procedural Bone Indices Used:** `Head` (`_head_bone_idx`), `Spine02` (`_spine02_idx`), `LeftArm` (`_left_arm_idx`), `LeftForeArm` (`_left_forearm_idx`), `RightArm` (`_right_arm_idx`), `RightForeArm` (`_right_forearm_idx`)
- **Blend Shapes:** `LeftFist`, `RightFist`
- **Bow Nodes (`LeftHandAttachment/BowMount`):**
  - `_bow_pivot` (`BowMount`)
  - `_bow_string_top`, `_bow_string_bot` (`MeshInstance3D`)
  - `_bow_nock_marker` (`ArrowNockMarker`)
  - `_bow_nocked_arrow` (`KnockedArrow`)
- **AnimationLibrary (`survivor_anims_overhaul.tres`) Available Clips:**
  `Block_Hold`, `Combat_Idle`, `Combat_Strafe_L`, `Combat_Strafe_Left`, `Combat_Strafe_R`, `Combat_Strafe_Right`, `Combat_Walk_Back`, `Combat_Walk_Fwd`, `Death`, `Dodge_Back`, `Dodge_Left`, `Dodge_Right`, `Double_Punch`, `Flashlight_Aim`, `Hammer_Ready`, `Hammer_Swing`, `Hit Reaction`, `Idle`, `Jog_Fwd`, `Kick_Front`, `Kick_Roundhouse`, `Look Around`, `Pick Up`, `Punch_Combo_Cross`, `Punch_Cross`, `Punch_Hook`, `Punch_Jab`, `Punch_Uppercut`, `Sprint_Fwd`, `Strafe_Left`, `Strafe_Right`, `Walk_Back`, `Walk_Fwd`.
- **Broken/Missing Animation References:** None throw errors, because **zero** bow clips exist; bow posing relies entirely on `_apply_post_tree_aim_layers()` in `ProtagonistRig.gd` (lines 1250–1282).

---

## 3. Input & Gameplay Validation

| Check | Result | Measured Evidence (`task-6609`) |
|---|---|---|
| **Press & hold to draw + hold tension** | **PASS** | `_draw_amount` reaches `1.0` in `0.65 s` and stays stable at `1.0` (`STAGE_5_HOLD_A` / `STAGE_5_HOLD_B`). |
| **Release to fire** | **PASS** | `FIRE_COUNTS: { before: 10, after: 9, spawned: 1 }`. Single projectile, no duplicate arrows, nocked visual hides immediately (`nock_arr_vis: false`). |
| **Early release (`< 0.15` strength)** | **PASS** | `EDGE_EARLY_RELEASE: { ammo_before: 9, ammo_after: 9, nocked: true }`. Cancels cleanly without firing or consuming ammo. |
| **Rapid press & release (8 frames / ~0.13s)** | **PASS** | `EDGE_RAPID_FIRE: { ammo_before: 9, ammo_after: 8, nocked: false }`. Fires once with minimum/scaled power. |
| **Zero / insufficient ammo** | **PASS** | `EDGE_ZERO_AMMO: { nocked: false, is_drawing: false }`. Blocked cleanly with HUD notice. |
| **Dragon hit & single-damage check** | **PASS** | `DRAGON_HIT_CHECK: { hp_before: 300, hp_after: 210, damage_applied: 90 }`. Applied once; `ArrowProjectile.gd` sets `_stuck = true` on impact and frees after `0.25 s`. |
| **Movement while aiming** | **PASS** | `MOVE_WHILE_AIMING_DIST = 1.08 m` over 20 frames; camera pitch and movement remain responsive. |
| **Spear non-regression** | **PASS** | `SPEAR_NON_REGRESSION = true` (pickup + throw in Chamber both work). |
| **FPP Camera Mode (`"fpp"`)** | **FAIL** | `INITIAL_CAM_MODE = fpp` at fresh launch; `ProtagonistRig.set_first_person_mode(true)` hides `_bow_pivot` and `PlayerController.gd` has no `_fpp_bow` model. |
| **Android touch input** | **NOT TESTED** | No physical Android device or emulator connected (`ADB_NOT_INSTALLED`). |

---

## 4. Root Causes & Files Requiring Changes (Do Not Implement Yet)

1. **`Scripts/Core/ProtagonistRig.gd` — `_mount_bow_visual()` (lines 619–742):**
   - **Root cause:** `seg1` and `seg2` use `rotation_degrees = Vector3(sgn * 16.0, 0, 0)` / `(sgn * 28.0, 0, 0)` while offsetting `z` to `-4.5` and `-13.0`. Rotating `+Y` by `+16°` around `+X` tilts the upper limb toward **`+Z`**, opposite the `-Z` position offset, disconnecting the limbs from the grip and string tips (`±53, -18.5`).
   - **Recommended fix:** Negate the X-rotation sign (`-sgn * 16.0`, `-sgn * 28.0`) and compute exact segment endpoints so `grip` -> `seg1` -> `seg2` -> `top_tip`/`bot_tip` form one continuous recurve arc, and offset `_bow_nock_marker` slightly to the side of the grip (`x ≈ 2.2 cm`) so the arrow rests cleanly on an arrow shelf instead of intersecting the grip cylinder.

2. **`Scripts/Core/ProtagonistRig.gd` — `_apply_post_tree_aim_layers()` (lines 1250–1282):**
   - **Root cause:** Right forearm uses a fixed skeleton-space direction (`Vector3(0.72, 0.16, -0.58)` when `_bow_draw > 0.15`, else `0.45`), never targeting `_bow_nock_marker.global_position`, leaving the right hand `55 cm` away from the bowstring.
   - **Recommended fix:** Compute the right shoulder/elbow/hand target dynamically from `_bow_nock_marker.global_position` (converting to skeleton space and aiming `RightArm` + `RightForeArm` so `RightHand` tracks the nock continuously as `_bow_draw` goes from `0.0` to `1.0`), smooth the release follow-through (`_bow_release_timer`), and add a distinct cross-body reach for `_bow_prepare_timer`.

3. **`Scripts/Core/PlayerController.gd` (shared — requires approval before editing) & `Game/Cage05/Cage05.gd`:**
   - **Root cause:** Default `camera_mode` is `"fpp"`, which hides `_bow_pivot` with no `_fpp_bow` rig.
   - **Recommended fix:** Either add an `_fpp_bow` viewmodel in `PlayerController.gd` (requires explicit approval) or default Cage 05 forest combat to `"mode_a"` / `"mode_b"` third-person when entering `FOREST_COMBAT` in `Cage05.gd`.

---

## 5. Screenshot Evidence (`scratch/c05_bow_shots/`)
- Idle: [01a_idle_gameplay_cam.png](file:///C:/Users/EDUKULLA%20DEEKSHITH/.gemini/antigravity/brain/de15cc35-dc8c-4f09-93e4-8bfed10babab/scratch/c05_bow_shots/01a_idle_gameplay_cam.png), [01b_idle_side_3q.png](file:///C:/Users/EDUKULLA%20DEEKSHITH/.gemini/antigravity/brain/de15cc35-dc8c-4f09-93e4-8bfed10babab/scratch/c05_bow_shots/01b_idle_side_3q.png)
- Raise & Prepare: [02b_raise_side_3q.png](file:///C:/Users/EDUKULLA%20DEEKSHITH/.gemini/antigravity/brain/de15cc35-dc8c-4f09-93e4-8bfed10babab/scratch/c05_bow_shots/02b_raise_side_3q.png), [03_prepare_nock.png](file:///C:/Users/EDUKULLA%20DEEKSHITH/.gemini/antigravity/brain/de15cc35-dc8c-4f09-93e4-8bfed10babab/scratch/c05_bow_shots/03_prepare_nock.png)
- Draw & Full Hold: [04_drawing_mid_side.png](file:///C:/Users/EDUKULLA%20DEEKSHITH/.gemini/antigravity/brain/de15cc35-dc8c-4f09-93e4-8bfed10babab/scratch/c05_bow_shots/04_drawing_mid_side.png), [05a_hold_gameplay_cam.png](file:///C:/Users/EDUKULLA%20DEEKSHITH/.gemini/antigravity/brain/de15cc35-dc8c-4f09-93e4-8bfed10babab/scratch/c05_bow_shots/05a_hold_gameplay_cam.png), [05b_hold_right_side.png](file:///C:/Users/EDUKULLA%20DEEKSHITH/.gemini/antigravity/brain/de15cc35-dc8c-4f09-93e4-8bfed10babab/scratch/c05_bow_shots/05b_hold_right_side.png), [05c_hold_left_side.png](file:///C:/Users/EDUKULLA%20DEEKSHITH/.gemini/antigravity/brain/de15cc35-dc8c-4f09-93e4-8bfed10babab/scratch/c05_bow_shots/05c_hold_left_side.png)
- Pitch Aim, Release & Recovery: [06_aim_pitched_up.png](file:///C:/Users/EDUKULLA%20DEEKSHITH/.gemini/antigravity/brain/de15cc35-dc8c-4f09-93e4-8bfed10babab/scratch/c05_bow_shots/06_aim_pitched_up.png), [07_release_followthrough.png](file:///C:/Users/EDUKULLA%20DEEKSHITH/.gemini/antigravity/brain/de15cc35-dc8c-4f09-93e4-8bfed10babab/scratch/c05_bow_shots/07_release_followthrough.png), [09_recovery_idle.png](file:///C:/Users/EDUKULLA%20DEEKSHITH/.gemini/antigravity/brain/de15cc35-dc8c-4f09-93e4-8bfed10babab/scratch/c05_bow_shots/09_recovery_idle.png)
