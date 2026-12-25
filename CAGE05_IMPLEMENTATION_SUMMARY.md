# CAGE 05: THE DRAGON'S GATE - Implementation Summary

## Files Created

### Core Systems
| File | Purpose |
|------|---------|
| `Game/Cage05/Spear.gd` | Spear projectile with physics, ballistic trajectory, embedding, retrieval |
| `Game/Cage05/SpearPickup.gd` | Spear pickup interaction with visual feedback |
| `Game/Cage05/GateMechanism.gd` | Chain/gear animation, 3.5s gate closing sequence |
| `Game/Cage05/Dragon.gd` | Full state machine AI (13 states), 5 attack types, 3 phases |
| `Game/Cage05/Cage05.gd` | Cage orchestrator: objectives, progression, HUD, completion |
| `Game/Cage05/Main.tscn` | Complete scene: chamber, gate, dragon arena, lighting, UI |

### Modified Files
| File | Changes |
|------|---------|
| `Scripts/Core/GameState.gd` | Added Cage 5 reward (250 coins), unlock fix (`< 5`), save/load for cage05_* vars |
| `Scripts/Core/PlayerController.gd` | Spear throw input (Q), FPP spear mount, equip/throw logic, cooldown |
| `Scripts/Core/ProtagonistRig.gd` | Spear attachment (RightHand), SpearReady state, Spear_Throw action |
| `Game/Cage04/Cage04.gd` | Completion overlay now links to CAGE05_SCENE |

## Gameplay Sequence

1. **Enter Cage 05** → Player spawns at chamber entrance (z=5)
2. **Find Spear** → Spear pickup at (-6, 0.5, -6) with glint particles
3. **Pick Up Spear** → E to interact, equips to right hand, updates HUD
4. **Learn Gate Mechanism** → Target plate glows at mechanism (-9, 2.5, 9.5)
5. **Throw Spear** → Q to throw, physics-based trajectory with gravity
6. **Spear Hits Target** → Validates mechanism target, triggers sequence
7. **Gate Closes** → 3.5s sequence: chains pull (1.2s) → gears turn → gates slide shut → heavy thud + lock
8. **Dragon Awakens** → Spawns in arena (z=-12), roars, Phase 1 begins
9. **Combat** → Dragon AI selects attacks based on range/cooldown/phase
   - Phase 1 (HP 800-600): Basic attacks
   - Phase 2 (HP 600-400): +Fire breath, faster cooldowns
   - Phase 3 (HP 400-200): +Enraged speed, all attacks faster
   - Phase 4 (HP <200): Maximum aggression
10. **Dragon Defeated** → Death animation, completion overlay, 250 coin reward

## Dragon Attack Patterns

| Attack | Range | Damage | Cooldown | Telegraph |
|--------|-------|--------|----------|-----------|
| Bite | 4.5m | 45 | 6s | Head pulls back, jaw opens |
| Claw L/R | 5.0m | 35 | 4s | Shoulder rotates, forelimb raises |
| Tail Swipe | 6.5m | 50 | 8s | Body rotates, tail winds up |
| Wing Gust | 8.0m | 30 + knockback | 10s | Wings spread, flap down |
| Fire Breath | 12m | 15 DPS | 15s | Head aligns, mouth opens (Phase 2+) |

## Key Technical Details

### Spear Physics
- RigidBody3D with CCD enabled
- Launch speed: 38 m/s + 2.5 upward compensation
- Gravity: 9.8 m/s²
- Embed depth: 0.35m on impact
- Oriented along velocity during flight

### Gate Mechanism
- State machine: IDLE → CHAINS_PULLING → GATE_CLOSING → LOCKED → FULLY_CLOSED
- Chains animate rotation + position over 1.2s
- Gears rotate 720° (2 full turns)
- Gates slide 4m inward over 3.5s with SINE easing
- Dust particles, rumble audio, heavy thud on close

### Dragon AI
- Weighted random attack selection
- Respects attack cooldowns and range
- Clear telegraph windows (0.35-0.75 progress)
- Vulnerability windows after each attack
- Phase transitions at HP thresholds

### HUD Elements
- Player HP bar
- Spear status (NOT FOUND / EQUIPPED)
- Gate status (OPEN / CLOSED)
- Boss HP bar (appears when dragon spawns)
- Phase indicator (PHASE 1-4)
- Objective panel with current goal

## Missing Assets (Need to Provide)

### Required Models
1. **`Assets/Models/Tools/spear.glb`** - 2.5m spear with shaft + head
   - Bone: Root → Shaft (cylinder) → Head (cone)
   - Pivot at butt end for throwing
   - Materials: weathered wood shaft, worn steel head

2. **`Assets/Models/Creatures/dragon.glb`** - Dragon with skeleton
   - Required bones: Root, Spine, Neck, Head, Jaw, Wing_Left, Wing_Right, Tail, Leg_0-3
   - Required animations (16):
     - Dragon_Idle, Dragon_Alert, Dragon_Roar
     - Dragon_Walk, Dragon_Run
     - Dragon_Bite, Dragon_Claw_Left, Dragon_Claw_Right
     - Dragon_Tail_Swipe, Dragon_Wing_Gust, Dragon_Fire_Breath
     - Dragon_Hit, Dragon_Death

### Procedural Fallbacks Included
- If spear.glb missing: Creates procedural spear in code
- If dragon.glb missing: Creates procedural dragon with basic animations

## Testing Checklist

- [ ] Enter Cage 05 from Cage 04 completion
- [ ] Spear pickup interaction works
- [ ] Spear equips to right hand (3rd person + FPP)
- [ ] Q throws spear with correct trajectory
- [ ] Spear embeds in target plate
- [ ] Gate mechanism activates (chains → gears → gates)
- [ ] Dragon spawns and roars
- [ ] Dragon attacks are readable and dodgeable
- [ ] Player can damage dragon (punch/kick/spear)
- [ ] Dragon phases change at HP thresholds
- [ ] Dragon death triggers completion
- [ ] Completion overlay shows 250 coin reward
- [ ] Claim reward → unlock works
- [ ] Save/load preserves cage05_* state
- [ ] Mobile controls show THROW button when spear equipped

## Integration Notes

### Mobile Controls
Added to Cage 05 context:
```gdscript
"custom_actions": [
    {"name": "throw_spear", "label": "THROW", "icon": "spear", "highlighted": true}
]
```

### Input Action
Added `throw_spear` bound to KEY_Q in GameState.ensure_input_actions()

### Progression Flow
Cage 04 completion → Claim 200 coins → Unlock Cage 5 → Continue → Cage 05 loads

## Known Issues / TODO

1. **Spear model needed** - Currently uses procedural fallback
2. **Dragon model needed** - Currently uses procedural fallback
3. **Spear throw animation** - Needs "Spear_Throw" clip in survivor_anims_overhaul.tres
4. **Spear hold/idle animations** - Need "Spear_Hold", "Spear_Ready" clips
5. **Dragon animations** - All 16 clips needed for full quality
6. **Particle effects** - Could enhance impact dust, fire breath, wing gust
7. **Sound variations** - Could add more dragon vocalizations
8. **Retry logic** - Player death in dragon fight needs retry overlay

## Performance

- Dragon: ~200 particles for fire breath, 40 for wing gust
- Gate dust: 30-50 particles
- Spear trail: 12 particles
- All particles use billboard quads, unshaded materials
- Dragon hurtboxes: 5 areas (head, body, tail, 2 wings)
- Dragon attack hitboxes: 5 areas (bite, 2 claws, tail, fire)
- Physics: Spear uses CCD, dragon uses CharacterBody3D

---

*Generated: 2026-12-13*
*Godot Version: 4.7.2*