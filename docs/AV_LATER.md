# Audio / visual ideas (parked)

Greybox first; park audio and visual ideas here.

- Gun firing on musical cadences (see [Weapons-System](design/Weapons-System.md)).
- Bond brightness and red shift as the magnetic field weakens (see [Core-Mechanics](design/Core-Mechanics.md)).
- Combat presentation (greybox placeholders live in `scripts/combat/gun_presentation.gd` and `shot_fx.gd`): real muzzle flash, tracers, hit sparks, per-gun-type shot and hit sounds (the `_play_shot_sound` / `_play_hit_sound` hooks), enemy hit/death effects and enemy health feedback, a visible arc for enemy shots, drop pickup effect, break-away burst.

## Visuals pass 1 (done: greybox-plus)

Done, all with placeholders a human should judge for colour, shape and silhouette:

- **Ball:** a nearly see-through gel bubble (`shaders/ball_magnet.gdshader`: faint fill, fresnel rim, idle breathing, `squash` / `squash_axis` / `wobble_amount` instance uniforms) with the magnetic field drawn as animated bolts between attached guns just under the surface (`scripts/ball/ball_bolts.gd` + `shaders/ball_bolts.gdshader`): one ribbon mesh rebuilt only when the gun set changes, each gun joined to its 2 nearest attached neighbours, flicker, braided second strand and travelling pulses in the shader. No core, no focus on the centre; with no guns it is just the faint bubble. `BallVisual` is the seam for gameplay: `set_field_strength`, `set_warning` (blue to red), `flash`, `set_squash`, `set_wobble`, `kick(strength, axis)` (spring squash and ripple for a landing, negative for a jump; no jump mechanic exists yet). It follows `CombatController.bond_ratio()` and flashes on `GunAttached`. `rim_fresnel.gdshader` is still the climb-boost overlay. Look-dev scene: `scenes/ball/ball_preview.tscn` (keys in `scripts/ball/ball_preview.gd`, K / J kick the membrane). Tunables are uniforms at the top of both shaders.
- **Guns:** pistol, rifle and cannon from `tools/blender/gen_guns.py` (details in [GUN_MODELS.md](GUN_MODELS.md)); bond wear tints through a per-gun instance uniform.
- **Enemies:** capsules; the chaser is short and squat, the shooter tall and slim (`body_radius_scale`, `body_height_scale` on `EnemyDef`).
- Capture setup: `tools/capture_setups/visuals_showcase.gd` (env `SHOWCASE_GUNS`, `SHOWCASE_WEAR`, `SHOWCASE_DISTANCE`); screenshots in `docs/screenshots/visuals/`.

Still parked:

- Real muzzle flash, tracer, hit-spark and shot-sound art (the flash is still a box, now at the model's muzzle), audio of any kind.
- Bond brightness polish: the ball glow and gun wear read the same total bond ratio; a per-bond glow or wire between guns (Core-Mechanics "wires / magnetic fields between guns") is not drawn. Gun wear only reddens the palette.
- A `pulse` for more events than attach (break-away, hit taken, field surge).
- A MultiMeshInstance3D per gun type (see GUN_MODELS.md) once 200 guns are measured on a real GPU.
- Guns stand off the ball up to 0.3 m, past the rolling sphere; they can visually clip floors and walls. Shorter models or a lay-flat pose for the long guns if it bothers.
- Enemy hit and death effects, health feedback beyond the existing shrink, and enemy models proper (capsules stay until then).
- Rim/overlay look for the climb boost on top of the new ball shader has not been re-tuned.
- Ball field first version: bolts are fixed ribbons between gun pairs (no re-routing around a gun that just broke away until the next frame's rebuild); the rebuild is GDScript and untimed at 200 guns, and a MultiMesh or compute-free vertex-only variant is the fallback if it hitches. Guns do not follow squash or wobble (the membrane deforms under rigid guns). A local flare where a bolt is hit is not done.
