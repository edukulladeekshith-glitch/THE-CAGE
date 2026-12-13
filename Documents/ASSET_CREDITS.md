# Asset Credits & Licences — THE CAGE

## Cage 04 Zombie Character Models

All three rigged and animated zombie character models used in Cage 04 (`Zombie Arena`) are from **Zombies by vinish.dev**, licensed under **Creative Commons Attribution 4.0 International (CC BY 4.0)**:

- **Source Page:** https://vinish.dev/free-3d-models/zombies/
- **Licence:** Creative Commons Attribution 4.0 International (https://creativecommons.org/licenses/by/4.0/)
- **Local Licence Copy:** `Assets/Models/Zombies/LICENSE.txt`

### Individual Models Used

1. **Normal Zombie (`Assets/Models/Zombies/zombie-walker.glb`)**
   - Credit: `"Zombie Walker" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0`
2. **Fast Zombie (`Assets/Models/Zombies/zombie-runner.glb`)**
   - Credit: `"Zombie Runner" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0`
3. **Heavy Zombie (`Assets/Models/Zombies/zombie-brute.glb`)**
   - Credit: `"Zombie Brute" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0`

### Modifications Applied
- Animation clips (`Idle`, `Walk`, `Run`) loop flags configured in Godot 4.7.2 for continuous locomotion playback.
- Runtime PBR surface adjustments applied in `Game/Cage04/Zombie.gd` (darkened filth/grime tint, lowered roughness and subtle metallic/wetness sheen on skin, wounds, and torn clothing) for dark horror-arena readability while keeping all original geometry, rigs, and textures intact.

---

## Global Protagonist Character Model (Cages 01–04)

- **Protagonist Character (`Assets/Models/Protagonist/survivor_protagonist.glb`)**
  - Source Model: `hiker-rigged.glb` via Grab3D (`CC0 1.0` Public Domain Dedication)
  - Textures (`1024×1024` PBR): `survivor_albedo.png`, `survivor_normal.png`, `survivor_orm.png`
  - Modifications Applied: Texture-adapted in Blender/Image processing to match THE CAGE protagonist identity (olive-grey tactical jacket, dark undershirt, messy dark hair and stubble, healed cheek scar, dark cargo trousers, weathered combat boots, dark backpack). Humanoid body rig (24 body bones; no individual finger bones or facial blendshapes).

## Protagonist Animation Clips (`Assets/Models/Protagonist/survivor_anims.tres`)

- **Base Retargeted Locomotion & Combat Clips (`Assets/Models/Protagonist/survivor_anims_source.glb`)**
  - Credit: `"Character Animations" by vinish.dev (https://vinish.dev/free-3d-models/character-animations/), CC BY 4.0` (`"Mannequin Man" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0`)
  - Local Licence Copies: `Assets/Models/Protagonist/ANIMATIONS_LICENSE.txt`, `Assets/Models/Protagonist/ANIMATIONS_CREDITS.txt`
  - Licence: Creative Commons Attribution 4.0 International (https://creativecommons.org/licenses/by/4.0/)
  - Modifications Applied: Mixamo-derived bone animations retargeted onto `survivor_protagonist.glb`'s skeleton (`Idle`, `Look Around`, `Walk`, `Walk Backward`, `Run`, `Fight Idle`, `Block`, `Dodge_Left`, `Dodge_Right`, `Dodge_Back`, `Lunge`, `Pick Up`, `Hit Reaction`, `Death`), plus keyframed combat & hammer swing animations (`Punch`, `Punch_Left`, `Double_Punch`, `Kick`, `Hammer_Ready`, `Hammer_Swing`) baked into `Assets/Models/Protagonist/survivor_anims.tres`.

## Cage 04 & Shared Equipment Models

1. **Claw Hammer (`Assets/Models/Tools/claw_hammer.glb`)**
   - Source: `claw_hammer.glb` via Mint (`CC0 1.0` Public Domain)
   - Used in `Game/Cage04/ElectricalRoom.tscn` (interactive hammer vault pickup) and `Scripts/Core/ProtagonistRig.tscn` (`RightHandAttachment/HammerMount`).
2. **Rugged Camping Flashlight (`Assets/Models/Tools/camping_flashlight.glb`)**
   - Source: `rugged-camping-flashlight.glb` via Mint (`CC0 1.0` Public Domain)
   - Used in `Scripts/Core/ProtagonistRig.tscn` (`LeftHandAttachment/FlashlightMount`) across flashlight-enabled cages (Cages 02–04).
