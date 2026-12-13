# Cage 04 Implementation & Protagonist Architecture — THE CAGE

## 1. Scope Summary
Upgraded **THE CAGE** (Godot `4.7.2.stable`, `Forward Plus`, `1280×720`) around one permanent, third-person human protagonist across Cages 01–04, with Dual Camera switching, simultaneous equipment handling, refined Cage 04 melee combat, global Mobile Controls `CAMERA` toggle integration, isolated test verification, and bug fixes for Cage 04 progression.

---

## 2. Critical Bug Fixes Implemented
1. **Cage 04 Zombie Encounter Skip Fixed (`Scripts/Core/GameState.gd`, `Game/Cage04/Cage04.gd`)**
   - `GameState.prepare_cage_entry(4)` resets Cage 04 replay flags safely (`cage04_zombie_completed`, `cage04_electrical_completed`, `cage04_has_hammer`, `cage04_exit_unlocked`) without resetting coins or prior cage completions.
   - `GameState.load_progress()` sanitizes dependent Cage 04 flags if `cage04_zombie_completed` is `false`.
   - `Cage04.gd` calls `GameState.ensure_cage4_defaults()` on load and enforces the `Marker_ElectricalRoom` lock until all three zombies in `ZombieArena` are defeated.
2. **Simultaneous Hammer + Flashlight Fixed (`Scripts/Core/ProtagonistRig.gd`, `Game/Cage04/Cage04.gd`)**
   - Right hand (`RightHandAttachment/HammerMount`) holds `claw_hammer.glb`, while Left hand (`LeftHandAttachment/FlashlightMount`) independently holds `camping_flashlight.glb` + `HandFlashlightSpot`.
   - Pressing `F` or tapping the mobile `TORCH` button toggles `HandFlashlightSpot` and lens emission without hiding or unequipping the hammer.
   - `GameState.cage04_flashlight_on` and `Cage04.is_flashlight_and_hammer_active()` track both states together.
3. **Cage 04 ExitZone & Coin Economy Fixed (`Game/Cage04/Main.tscn`, `Scripts/Core/GameState.gd`)**
   - Expanded `ExitZone` trigger volume (`2.4 × 2.4 × 2.4` at `(0, 1.2, 5.8)`) for reliable detection when walking through the unlocked exit.
   - Verified completion progression across Cages 1–4 (`100 -> 150 -> 250 -> 400 -> 600 COINS`) with one-time claim enforcement (`CAGE_REWARDS`: `1: 50`, `2: 100`, `3: 150`, `4: 200`).

---

## 3. Permanent Protagonist & Animation System
- **Shared Character Rig:** `Scripts/Core/ProtagonistRig.tscn` & `Scripts/Core/ProtagonistRig.gd` instanced by `Scripts/Core/PlayerController.tscn` across Cages 01, 02, 03, and 04 (`allow_flashlight = false` in Cage 01, `true` in Cages 02–04).
- **Character Model:** `Assets/Models/Protagonist/survivor_protagonist.glb` (`CC0` Grab3D `hiker-rigged.glb`) with `1024×1024` adapted PBR textures (`survivor_albedo.png`, `survivor_normal.png`, `survivor_orm.png`): olive-grey tactical jacket, dark undershirt, dark cargo trousers, combat boots, messy dark hair/stubble, healed facial cheek scar, and dark backpack.
- **Animation Library (`Assets/Models/Protagonist/survivor_anims.tres`, 20 clips):**
  - Locomotion & Idle: `Idle`, `Look Around`, `Walk`, `Walk Backward`, `Run`, `Fight Idle`
  - Combat (`A`/`S`/`D`/`Space`/`Shift`): `Punch`, `Punch_Left`, `Double_Punch`, `Kick`, `Block`, `Dodge_Left`, `Dodge_Right`, `Dodge_Back`, `Lunge`, `Hit Reaction`, `Death`
  - Equipment & Interaction: `Pick Up`, `Hammer_Ready`, `Hammer_Swing`
- **Equipment Attachment & Impact Timing:**
  - Hammer: `claw_hammer.glb` (`CC0` Mint) replaces primitive blocks in `Game/Cage04/ElectricalRoom.tscn` (`ClawHammerPickup`), plays `Pick Up` on collection, seats steel claw upward-forward in `RightHandAttachment`, and plays `Hammer_Swing` (`0.58s`) with box strike sync at `0.28s` (`DestructibleBox`: cracks on strikes 1 & 2, breaks on strike 3).
  - Double Punch (`CombatRig.gd`): Strike 1 (`double_punch_1`) uses reduced `0.1×` knockback so the zombie remains within range for Strike 2 (`double_punch_2`, `20 + 20 = 40` dmg).
  - Modular `SpearSlot` anchor reserved on `RightHandAttachment` (hidden until future cages).

### Honest Rig Limitations
- `survivor_protagonist.glb` uses a 24-bone humanoid body skeleton (`Hips`, spine/neck/head, shoulders/arms/hands, legs/feet) with sculpted 5-finger palm meshes, **no individual finger phalanx bones**, and **no facial blendshapes or eyelid/jaw bones**.
- Subtle procedural breathing (`Spine`) and camera-driven head look-tracking (`Head`) are active in `ProtagonistRig.gd`, while eyelid blinking, lip/jaw movement, and dynamic finger curling around handles are not supported by this skeleton without external Blender rigging.

---

## 4. Global Dual Camera & Mobile Controls
- **Dual Camera (`Scripts/Core/GameState.gd`, `Scripts/Core/PlayerController.gd`):**
  - **Mode A (Wide 3P):** `SpringArm3D` offset `(0.32, 0.24, 0.0)`, length `2.10m`, FOV `68.0°`; body turns toward forward/strafe movement outside combat/flashlight aim.
  - **Mode B (Close RE4 OTS):** `SpringArm3D` offset `(0.46, 0.08, 0.0)`, length `1.25m`, FOV `52.0°`; body tracks camera look orientation.
  - `C` key (`toggle_camera`) on desktop and global `CAMERA 3P / OTS` button (`CameraBtn`) on `UI/MobileControls.tscn` switch modes smoothly across all Cages 01–04 and persist via `GameState`.
- **Save Isolation Support (`Scripts/Core/GameState.gd`):**
  - Added `save_file_path` property (defaults to `SAVE_PATH = "user://the_cage_save.json"`) so automated test suites can point `GameState.save_file_path` at an isolated scratch file without altering real player save data.

---

## 5. Verification & Performance (Observed Results)
- **Test Harness (`verify_all_upgrades.tscn` + `verify_all_upgrades.gd` in scratch):** Executed against an isolated temporary save file (`test_isolated_save.json`, automatically deleted on exit). Verified `the_cage_save.json` and `user_save_backup.json` SHA-256 checksums (`DE8B5C87...54BD91FE`) remained byte-identical before and after testing.
- **Passed Assertions (All 4 test sections completed, 0 failures):**
  - **Cage 01:** `PlayerController` + `ProtagonistRig` (>=18 clips), flashlight disabled, Mode A (`2.10m`, `68°`) <-> Mode B (`1.25m`, `52°`), terminal door unlock, `ExitZone`, `+50 COINS` once (`100 -> 150`).
  - **Cage 02:** Camera mode persists across scenes, `F` flashlight toggles ON with visible SpotLight, keypad unlocks door, `+100 COINS` (`150 -> 250`).
  - **Cage 03:** `ProtagonistRig` + flashlight active, strict `5s ON / 2s OFF` cycle verified, `+150 COINS` (`250 -> 400`).
  - **Cage 04:** Initial lock (`Marker_ElectricalRoom` locked), `MobileControls` + `CameraBtn` toggle, Zombie Arena spawns 3 zombies (`100 HP` each), `A` Punch (`-20`), `S` Kick (`-30`), `D` Double Punch (`-40`), `Space` Dodge (`is_dodging`), `Shift` Block (`is_blocking`), Electrical Room unlocks after 3 kills, `ClawHammer` model in `ElectricalRoom`, wire puzzle + hammer pickup, simultaneous Hammer + Flashlight active together, 3-strike `DestructibleBox` (`1/3`, `2/3` intact, `3/3` destroyed), keypad + `ExitZone` completion, `+200 COINS` once (`400 -> 600`), save/load persistence on reload.
- **Measured Performance (`Qualcomm(R) Adreno(TM) X1-45 GPU`, Vulkan 1.3.295, `1280×720`):**
  - Cage 04 Main Chamber (30 blinking ceiling lights): **60.0 FPS** (`90` measured frames after warmup).
  - Cage 04 Zombie Arena (3 active rigged zombies): **60.0 FPS** (`90` measured frames after warmup).
- **Pending Verification Note:** Physical Android touchscreen testing was not run on an Android device; `MobileControls` input behavior was verified via Godot desktop runtime simulation (`GameState.set_mobile_mode("force_on")` + `CameraBtn` signal trigger).
