# Underground Act — design pack (3 new screens + new boss)

A continuation of the City Campaign. After the mini-boss falls in the city, the survivor **descends
underground**: Subway → flooded Sewers → a maintenance cavern showdown vs the **Mutant Brute**.

**Flow:** `stage2_boss` (mini-boss defeated) → **stage3_subway** → **stage4_sewer** → **stage5_brute** →
final victory. Reuses the campaign infra: `player_campaign`, `AnimZombie` + `CombatDirector` (placed field,
perception AI), `CampaignPickup`, `FireVFX`, `CampaignFX` (Forward+ shadows/SSR/SSAO), `CampaignPrep`,
`GameOver`/`win_screen`, the stage-director pattern.

Concept reference renders (greybox mockups, generated via the Godot CLI) live next to this file:
`design/concept_subway.png`, `design/concept_sewer.png`, `design/concept_brute.png`.

---

## Screen 1 — Subway Station  (`stage3_subway.tscn`)
- **Layout:** a long platform beside a track trench; pillars down the middle, turnstiles at the entrance,
  a stopped train car along the track. Player spawns at the turnstiles, advances along the platform to a
  tunnel mouth at the far end → exit trigger to the sewer.
- **Mood:** dark, **flickering** ceiling lights (a few real OmniLights pulsing), tinted fog, emergency
  signage glow. Cramped corridor framing.
- **Enemies:** placed field of ~5 `AnimZombie` along the platform (sight/sound AI). Single-file pressure.
- **Props (reuse + new):** barrels, debris, dumpster, cones; benches/pillars (greybox); a **train car**
  (sourced or boxed); puddles (glossy SSR floor).
- **Pickups:** 1 ammo + 1 health.

## Screen 2 — Flooded Sewers  (`stage4_sewer.tscn`)
- **Layout:** branching tunnel (a main corridor with a couple of alcoves), knee-deep **water plane**
  (glossy, SSR), big **pipes** along the walls, grates/ladders. Player wades to a maintenance door → boss.
- **Mood:** very dark, green-tinted fog, dripping; a few caged work-lights. Claustrophobic.
- **Enemies:** ~5 `AnimZombie` (some emerging from alcoves). Tight quarters.
- **Props:** pipes (cylinders), valves, barrels, debris, grates; water splashes.
- **Pickups:** 1 ammo + 1 health.

## Screen 3 — Maintenance Cavern  (`stage5_brute.tscn`) — BOSS: **Mutant Brute**
- **Layout:** a wider rough cavern/plant room with catwalks and **burning** debris (FireVFX), steam vents,
  a few cover blocks. Player enters at one side; the Brute waits at the centre.
- **Boss — Mutant Brute:** a hulking enemy. **If an animated CC0 monster is sourced**, it drives its own
  clips; **otherwise reuse `mini-boss.fbx` scaled ~1.8×** with the Creature pack (`MiniBrute extends
  MiniBoss`), recoloured + bigger HP (~2000), slower, with a **ground-pound** (AoE telegraph) on top of
  swipe + charge. Defeat → the real "YOU SURVIVED" win.
- **Mood:** dark, red/orange firelight from burning debris + steam, sparks.

---

## Assets
- **Reused:** all campaign scripts/scenes; props in `model/props/` + cars in `model/cars/`; `vfx/` fire.
- **New (sourced CC0, this act):** any subway/sewer props found (train, pipes), and the **Brute** model
  (a new animated monster if available, else the scaled mini-boss). New models saved under `model/`.
- **New character:** if a suitable CC0 animated humanoid is found it can become an alt survivor skin;
  otherwise the existing `player.fbx` hero carries the act.

## Build notes
- Each stage = a thin `.tscn` (Player + CameraRig + Camera + director) + a code builder for the geometry,
  mirroring `stage1_city` / `city_builder`. Underground builders make tunnels/platforms/water from boxes +
  a glossy water/floor material so SSR reflects the lights/fire.
- Transitions are deferred `change_scene_to_file` (body_entered fires in physics).
- Verify each stage headless + render a concept screenshot; keep 17/17 green; commit + push to `godot-re`.
