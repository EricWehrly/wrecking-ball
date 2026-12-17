# Lessons learned

Format: Context, Issue, Solution, Scope. Sections after "Wrecking ball" were inherited from ball-o-guns (the copy's source). Roller-ball's lessons that carry over (Godot 4.7 / Jolt): `roller-ball/.github/lessons-learned.md`.

## Wrecking ball (2026-11-08)

- **Context:** calming the enemy fights (fight pacing, 2026-11-14).
  **Issue:** the brief assumed fighters swung at each other too often; measuring first showed most "strikes" were hacks on the other ball (57 of ~89), which is where the constant shaking came from. Tuning wind-ups would have missed it.
  **Solution:** add the metrics to `DuelLog` and take a baseline before changing behaviour (a throwaway worktree at `HEAD` with only the measuring code copied in), and break a share metric down by kind (`opening_kinds`) before trusting it.
  **Scope:** any AI feel pass; measure the thing the complaint is about, by cause.

- **Context:** raising the ball radius from two thirds of reach.
  **Issue:** two things only worked at the old size. `leap_onto` aimed with a flat-pull estimate that overshot a much bigger ball and dropped the boarder in the water on the far side; and `test_a_spear_is_clumsy_inside_his_guard` passed only because the bodies overlapped and keep-apart pushed the spear back, not because he backed off.
  **Solution:** correct the hop against a simulated flight (a few shooting passes over the real pull model); make the brain do what the test claims (a boarded spear steps back while rolling his ball).
  **Scope:** analytic aims in a radial-gravity world; tests whose claim could be met by a side mechanism (check what actually moved).

- **Context:** recording the swing review clip with Movie Maker (`etk godot --force-windowed --write-movie ... -- --swing-demo`).
  **Issue:** a `const` built from a non-constant call (`Transform3D(Basis.from_scale(...))`) failed to compile, so the scene loaded without its root script. The scripted demo never ran and never quit, and Movie Maker kept writing frames (2 minutes of 1080p, 250 MB) until the run was stopped.
  **Solution:** run the scene headless with `--quit-after` first; it prints the parse error in seconds. Only then record. A scripted clip must quit itself.
  **Scope:** any Movie Maker or screenshot run of a scene with new scripts.

- **Context:** `test_ragdoll_rig::test_a_ball_still_pushes_a_ragdoll_with_default_ball_layers` failed on the first attempt about half the time (FLAKY in `etk test`), alone and sharded.
  **Issue:** the test measured a push against a doll that was still sliding: awake at 90 ticks, drifting 0.33 m back in the next 40 with no ball at all. The pose it reached by then was one of two, chosen by physics state left behind by earlier tests in the file, so the +0.3 m threshold sat between the push the ball gave (+0.25 m or +1.1 m). A run with the same preceding tests repeated its result exactly; the variation was between processes.
  **Solution:** wait until the doll sleeps (about 205 ticks, same resting pose every time) and assert it did, then the baseline movement is exactly 0 and a 0.05 m threshold only fires if the ball woke and moved it. Aim the ball at ground level at the doll, not at a height relative to a pose that was still moving.
  **Scope:** any physics test that measures a displacement from a fixed tick count after spawning bodies; a fixed tick count is not "settled". Check with a control run (collision off) that the baseline really is zero.

- **Context:** the long-reach launch of the wrecking ball.
  **Issue:** releasing the ball straight forward and letting a taut chain catch it at full length stops it dead: almost all of its velocity points away from the hand, and the constraint removes exactly that.
  **Solution:** make the launch a kinematic sweep. The chain pays out toward full reach while the ball keeps its boosted speed along the orbit, so it arcs across the front (`SwingSim._step_sweep`).
  **Scope:** tethered swings and grapples where "big swing" means an arc, not a throw.

- **Context:** adding enemies (`RaftEnemy`) to the raft sandbox (2026-11-11).
  **Issue:** at exit Godot 4.7.2 reported "237 ObjectDB instances were leaked" and "100 resources still in use". Tests passed and nothing else complained. Bisecting the scene script narrowed it to one member, `var enemies: Array[RaftEnemy] = []`. That leaks only while `RaftEnemy` has a `static func create(...) -> RaftEnemy` that calls `RaftEnemy.new()`. Typing the event fields with the base class didn't help.
  **Solution:** no static factory returning the class's own type. Use `RaftEnemy.new()` plus an instance `setup(...)`. A per-type value the caller needs (`mass()`) goes on the base class as a virtual, rather than `x as RaftEnemy` inside `RaftEnemy` itself. To bisect a leak like this, add one declaration at a time to the last clean version of the script and run headless with `--quit-after 60`.
  **Scope:** GDScript `class_name` scripts in typed arrays.

## Milestone 1.1: Phantom Camera and GUIDE against bog (2026-11-05)

Verdict: both fit. Nothing needed working around; the items below are surprises, gaps and costs. Evidence: `tests/unit/test_player_camera_rig.gd`, `test_orbit_shot_*.gd`, `test_gameplay_input.gd`, `test_input_bindings.gd`, and two real-renderer captures (orbit view; inside-the-ball build-menu view, `tools/capture_setups/build_menu_open.gd`).

### Camera (Phantom Camera 0.11.0.1)

- **Context:** the first user-controlled orbit shot, aware of the ball's gravity frame.
  **Issue:** Phantom has no orbit/frame-aware shot. `FollowMode.THIRD_PERSON` is a spring arm in world space; `ChaseCamera` is yaw-only.
  **Solution:** `OrbitShotDriver` (`scripts/camera/`) writes a `PhantomCamera3D` (follow and look-at NONE) each tick, reusing the toolkit's `FrameBasisTracker`/`GravityFrame`. This is the same pattern as surfer's `HandPlantOrbitCamera`. Frame awareness cost nothing extra: the host just reads the pcam's transform.
  **Scope:** any game orbiting a body with its own gravity frame; promotable as-is (it only needs `gravity_frame()` and `set_camera_basis()` on the target, both optional).

- **Context:** project has `physics/common/physics_interpolation=true`.
  **Issue:** the host then runs camera logic in `_physics_process` and interpolates the one real Camera3D. A pcam written from `_process` is sampled at 60 Hz, and look input read in `_physics_process` loses mouse motion on frames without a physics tick (any display above 60 Hz).
  **Solution:** accumulate look input in `_process` (it only turns the angles), pose the pcam in `_physics_process`.
  **Scope:** any Phantom user with physics interpolation on.

- **Context:** first shot of the scene.
  **Issue:** `PhantomCamera3D.tween_on_load` defaults to true with a 1 s tween, so the camera swoops in from the origin at start-up (it also looked like "the host is not moving the camera" in tests that only waited 10 ticks).
  **Solution:** `tween_on_load = false` and a 0 s `tween_resource` in the rig scene. Each pcam needs its own `PhantomCameraTween` sub-resource; the rig lends a tween for one transition and takes it back (surfer's `SequenceCameraHandoff` rule).
  **Scope:** every pcam scene; worth a toolkit preset.

- **Context:** the build menu looks outward from inside the ball.
  **Issue:** none structural. A `PhantomCamera3D` placed at the ball's position (position only, orientation from the orbit's yaw so the ball's spin does not turn the view) blends in and out through the host in 0.6 s; the ball mesh is back-face culled from inside, so only the shadow and forward indicator show. Depth of field ("strong, on the gun layer") is not done: `Camera3DResource` has a `CameraAttributes` slot, not tried.
  **Solution:** `BuildMenuShot`, shown or hidden on `BuildMenuToggled`; priority 20 beats the orbit's 10.
  **Scope:** guns arrive in Milestone 1.2; the shot's framing is a guess until there is something to look at.

- **Context:** the "dimension slide" (world turns 90 degrees, camera re-orients).
  **Issue:** none for the camera. A 90 degree gravity-frame change over 0.8 s turns the shot in steps under 6 degrees per tick with the orbit radius held. The test turns gravity only: nothing turns the level geometry yet, so it is not a visual proof.
  **Solution:** the existing parallel-transport `FrameBasisTracker` behaviour, unchanged.
  **Scope:** needs the world-rotation half (a level node turning with the frame) before it can be judged by eye.

- **Context:** headless/automated runs.
  **Issue:** Phantom's editor plugin checks GitHub for updates on every editor launch, including `--import`; headless that call fails with a script error.
  **Solution:** `[phantom_camera] updater/updater_mode=0` in `project.godot` (surfer has the same line).
  **Scope:** every project vendoring Phantom; belongs in the toolkit's new-game checklist.

### Input (GUIDE 0.13.0)

- **Context:** the toolkit `controllers/ball.gd` calls the `InputManager` autoload by name (`current_scheme`, `get_movement_input()`, `is_braking()`, `trigger_haptic_feedback()`); its header says it is not reusable yet.
  **Issue:** the copied `InputManager` could not simply be deleted, and the toolkit cannot be edited from here.
  **Solution:** `InputManager` stays as a small adapter over GUIDE (no signals, no `user://`). `ControlSchemeChanged` is an EventBus event. Decoupling the toolkit ball from the autoload is the real fix and a toolkit task.
  **Scope:** every game using the toolkit ball.

- **Context:** the same action mapped in two contexts (`build_menu_toggle` in gameplay and in the build menu).
  **Issue:** swapping contexts creates a fresh `Pressed` trigger for the new mapping, which sees the key still held and fires again: B opened the menu and closed it a frame later.
  **Solution:** the toggle lives in the always-on menu context. Rule: a key that is held across a context swap belongs to a context that does not swap.
  **Scope:** any GUIDE game that closes a mode with the key that opened it.

- **Context:** testing input headless.
  **Issue:** GUIDE drops pad events from a device it does not know is connected, so injected pad events do nothing in CI. Key state is applied at the end of a frame, so a test waits two process frames; mouse delta is visible for one frame only.
  **Solution:** `tests/unit/input_driver.gd` (`TestInputDriver`) connects a virtual stick (`GUIDE._input_state.connect_virtual_stick`) and injects through `GUIDE.inject_input`. It reaches a private field, which belongs next to `GuideInternals`.
  **Scope:** every GUIDE test suite; promotion candidate.

- **Context:** WASD as a 2D `move` action.
  **Issue:** each key is one input mapping with swizzle/negate modifiers. Rebinding replaces the input but keeps the modifiers, so a key slot can only usefully be rebound to another key. A rebinding UI should offer 5 slots (4 keys and the stick), not a free "bind anything".
  **Solution:** accepted. The alternative (four bool actions) makes diagonals and the stick clumsy.
  **Scope:** GUIDE composites.

- **Context:** rebinding is per context and action name.
  **Issue:** an action mapped in two contexts has independent overrides per context.
  **Solution:** avoid sharing actions across contexts (see the toggle above).

- **Context:** `EventBus.reset()` in tests.
  **Issue:** it drops every subscription, including those of long-lived singletons (`BogInput`, `GameManager`). A test later in the run saw no build-menu event.
  **Solution:** `BogInput` subscribes to nothing; it handles its own presses directly and only raises. `GameManager`'s two subscriptions are still exposed to a reset.
  **Scope:** any static-bus singleton; `test_ball_events` (and anything else that resets) runs before the input tests.

- **Context:** pause and Esc.
  **Issue:** GUIDE is `PROCESS_MODE_ALWAYS`, so Esc works while paused, but the toolkit's `MenuIntentResolver`/`InterfaceCancelGate` only close what is on `InterfaceStack`. The pause menu and settings panel each had their own `ui_cancel` handler.
  **Solution:** both register a closer while visible; their handlers are gone. Pause is `menu_toggle` (Esc/Start), not a gameplay action.

- **Context:** `MouseCapture` is "the only writer of `Input.mouse_mode`".
  **Issue:** the baseline pause menu wrote the mode directly. Fixed. `settings_panel` and others may still read it directly (reads are fine).

### Process

- **Context:** baseline tests.
  **Issue:** `test_climb_angle.gd` and `test_gravity_invariance.gd` did not parse (they use `ProfileRamp` and `ClimbBoostPickup`, left in roller), so the "70/70" excluded them. The ramp tests were dropped here; the rest of `test_gravity_invariance` runs again (and is what showed that driving with a real key press needs the key held before the loop starts, or distances differ by a tick of acceleration).

## Physics measurement

- **Context:** timing the physics tick for the gun spike ([GUN_SPIKE.md](../docs/GUN_SPIKE.md)).
  **Issue:** `Performance.get_monitor(TIME_PHYSICS_PROCESS)` read once per physics frame is a staircase, not a per-tick time: headless it held one value for about 58 consecutive ticks (0.8, 1.2, 3.7, 5.3, 2.6, 10.5 ms ...). Its p95 and max describe the machine's noise, and a ladder built on it (roller-ball's `PerfRecorder` samples it the same way) cannot rank two cheap variants.
  **Solution:** run with `-- --fixed-fps 60` (frames run back to back) and take the wall-clock delta between consecutive `physics_frame` signals. That includes a little frame overhead (about 0.5 ms with a bare ball), so compare against the N=0 row. `etk test --test-path <script> -gconfig= -- --fixed-fps 60` passes the flag through.
  **Scope:** any per-tick timing in Godot 4.7 on a headless run.

- **Context:** guns as extra shapes on one rigid body, versus as jointed or kinematic bodies.
  **Issue:** a body that sits on a box's corners rocks, hops and refuses to sleep, even though every contact is flat to the ground. Gun-sized bumps (0.1 m on a 0.5 m ball) cost 20% of top-end distance and make the ball hop 9 cm.
  **Solution:** see the recommendation in [GUN_SPIKE.md](../docs/GUN_SPIKE.md): the rolling shape stays a sphere and gun shapes do not touch the ground.
  **Scope:** rolling bodies with non-spherical collision shapes.

- **Context:** kinematic gun hit bodies on their own layer (layer 64, mask 1) inside the ball's rolling sphere.
  **Issue:** the ball sits on layer 1 and the world is on layer 1, so a mask of 1 also matches the ball: Godot collides two bodies when either one's mask matches the other's layer. The embedded bodies shoved the ball (it climbed a 50 degree ramp it must not, and failed 40 at N=400) until a run was compared against the sphere-only mode.
  **Solution:** `body.add_collision_exception_with(ball)` on every gun body (`PhysicsBody3D` API; `CollisionObject3D` does not have it). Tested in `test_gun_rig`. Compare a new physics variant against its closest baseline row before trusting it.
  **Scope:** any body embedded in another body's shape.

## Environment

- **Context:** first run in a fresh bog worktree.
  **Issue:** `lib/edub-toolkit` is empty until `git submodule update --init`; `link-addons.sh` then `--import` has to be run until it prints no parse errors. `tests/unit/test_climb_angle.gd` and `test_gravity_invariance.gd` do not compile in bog (`ProfileRamp` and `ClimbBoostPickup` stayed in roller), so `etk test --full` is green while skipping both: the "climb rules" and rotated-gravity coverage are not running here. The spike carries its own ramp in `tests/perf/gun_spike_harness.gd`.
  **Solution:** port `ProfileRamp` (or rewrite those two tests on a plain wedge) before relying on them. Until then a green suite says nothing about climbing.
  **Scope:** bog only, until the obstacle prefabs are brought across.

- **Context:** writing files from the Bash tool.
  **Issue:** a heredoc containing an apostrophe (even inside a quoted `<<'EOF'` body) made the whole command fail with "unexpected EOF while looking for matching `'`" in this session.
  **Solution:** write source files with the Write tool; keep Bash for running things.
  **Scope:** Claude Code sessions on this Windows setup.

---
**Signature**: O2 L1

## First fight (Milestone 1.3)

- **Context:** a typed parameter using a nested enum (`side: Side`) in `ProjectileField.launch`.
  **Issue:** callers elsewhere failed to compile with "Cannot pass a value of type ProjectileField.Side as Side", which also broke every script that depends on the class.
  **Solution:** the parameter is an `int`; the enum stays for the constants.
  **Scope:** GDScript 4.7, nested enums used across class boundaries.

- **Context:** finding sockets near a direction with an index band over the Fibonacci lattice (`SocketCone`).
  **Issue:** the index runs by height, so the band is narrow only near the poles; a cone at the equator spans about half the lattice. The walk is bounded by lattice size times targets, not by gun count.
  **Solution:** accepted and measured (docs/FIRST_FIGHT.md). Azimuth buckets are the next step if it matters.
  **Scope:** any query against the socket lattice.

- **Context:** adding guns after some broke away.
  **Issue:** `GunRig.fill_evenly` indexes the fill order by `_attached.size()`, so after a break-away it can place a gun on an occupied socket.
  **Solution:** `GunLoadout.add_guns` takes the first free socket in the fill order. The rig itself is not fixed.
  **Scope:** any caller that mixes `fill_evenly` with detaches.

- **Context:** tick-exact tests of the beat clock.
  **Issue:** frames of 1/60 s sum to just under or over a tick boundary, so "after 2.0 s" gave 7 or 8 ticks depending on rounding.
  **Solution:** step with 1/64 s (exact in binary) when a test needs a boundary.
  **Scope:** any accumulator test.

- **Context:** a GUT test asserting once per socket (16,000 asserts).
  **Issue:** GUT's per-assert logging made it take 75 s.
  **Solution:** count failures in the loop and assert once.
  **Scope:** GUT loops over data.

- **Context:** several arenas built inside one test.
  **Issue:** enemies share one global group, so an earlier arena's enemies were targets for a later controller.
  **Solution:** `CombatFixtures.dispose` frees the arena at once; each test normally builds one.
  **Scope:** tests that build a world twice.

- **Context:** ragdoll spike ([RAGDOLL_SPIKE.md](../docs/RAGDOLL_SPIKE.md)): cost per doll against bone count.
  **Issue:** it is easy to compare rigs by doll count. Tick cost is about 8 us per *awake* limb for any rig, a sleeping limb is nearly free, and anything that keeps limbs from sleeping (pin joints, `can_sleep = false`, ragdoll-vs-ragdoll collision in piles, a force-driven `GravityBody` per limb) turns a 0.3 ms rest cost into 4-14 ms.
  **Solution:** budget awake limbs, not dolls: cap the active ragdolls, freeze by age as well as by sleep, keep dolls from colliding with each other, and test every new physics policy at rest, not only while settling.
  **Scope:** any pile of jointed bodies on Jolt.

- **Context:** a shot impulse on one limb of a 15-22 bone ragdoll.
  **Issue:** the whole impulse on the chest stretched joints by 1-2 m (mass ratio against 0.04 kg hands and toes).
  **Solution:** apply most of it by mass to every limb (`RagdollRig.apply_shot`, `hit_share`).
  **Scope:** any jointed rig with a wide mass range.

- **Context:** the ragdoll dev work needed per-doll behavior from an `_process` hook (limb followers).
  **Issue:** a per-frame GDScript hook on every doll cost 5 ms at 200 sleeping dolls, more than all their physics.
  **Solution:** early-out when the anchor body sleeps; measure the idle state of anything that runs every frame.
  **Scope:** any pooled or resting actors with per-frame scripts.

- **Context:** reading physics activity from monitors under Jolt in Godot 4.7.
  **Issue:** `PHYSICS_3D_ACTIVE_OBJECTS`, `COLLISION_PAIRS` and `ISLAND_COUNT` read 0.
  **Solution:** count awake bodies with `PhysicsServer3D.body_get_state(rid, BODY_STATE_SLEEPING)`; Jolt project settings (iterations, sleep thresholds) can be varied per run with a temporary `override.cfg` in the project root.
  **Scope:** Godot 4.7 with Jolt.

- **Context:** generating MakeHuman characters for ragdolls (Part 2 of [RAGDOLL_SPIKE.md](../docs/RAGDOLL_SPIKE.md)).
  **Issue:** Docker Desktop's engine was down when the Blender step started; the toolkit's compose route cannot run then. The MakeHuman system assets already existed machine-wide (`Games/assets/makehuman`), only the MPFB2 zip needed downloading.
  **Solution:** the documented native fallback (`blender --background --python`, same `BLENDER_USER_EXTENSIONS` / `MH_SYSTEM_ASSETS` env) worked first try on Blender 5.0.1; check for shared assets before downloading; scale the human to the game's height *before* rigging so the rig, clothes and weights all follow.
  **Scope:** MPFB2 pipeline on this machine.

- **Context:** exporting vertex-coloured gun models from Blender 5.0.1 (`tools/blender/gen_guns.py`).
  **Issue:** the toolkit's Blender docs assume a docker compose `blender` service; bog has none, and a native install was there instead (`C:/Program Files/Blender Foundation/Blender 5.0/blender.exe`, run from the project root, no wrapper, no log). Colours I had converted to linear came out in Godot near-black: bmesh colour layers are stored sRGB-encoded and the glTF exporter linearises them, so the values were converted twice.
  **Solution:** write the hex as plain 0..1 sRGB floats and let the exporter convert; the script's reimport check does not look at colour, so confirm by reading `ARRAY_COLOR` back in Godot (a 5-line `--script` probe). The `etk` wrappers have no native Blender route yet.
  **Scope:** Blender to Godot exports with per-part vertex colours; any project without the compose service.

- **Context:** the ball's magnet shader needed per-ball `field_strength`, `warning` and `pulse`.
  **Issue:** a per-instance `ShaderMaterial` (`resource_local_to_scene`, or a `duplicate()` in `_ready`) made the headless dummy renderer log `material_get_instance_shader_parameters ... "material" is null` when two balls were freed, which GUT reports as "Unexpected Errors" in unrelated tests.
  **Solution:** one shared material and `instance uniform` parameters set through `set_instance_shader_parameter`. It also matches the later MultiMesh path.
  **Scope:** any shader parameter that differs per node and is exercised in headless tests.

- **Context:** adding a script or `class_name` in a worktree, then running `etk test`.
  **Issue:** a stale `.godot/global_script_class_cache.cfg` made hundreds of unrelated "Could not find type" parse errors, and `--test-path` still ran the whole suite (the `.gutconfig.json` directory is additive).
  **Solution:** `etk verify` refreshes the class cache first; `etk test -gselect=<name>` narrows a run; the full unit suite needs `--timeout 500` when the machine is busy (240 s was not enough once).
  **Scope:** worktrees, new `class_name` files.

- **Context:** every dev scene and the HUD were unreadable: default 14px-ish text, white straight onto the sky-blue clear colour, no panel.
  **Issue:** the precedent (surfer) exempted dev/debug scenes from its theme system, so new scenes built bare Labels and nothing noticed a pale background.
  **Solution:** one generated theme, base scenes (`UiPanel`, `DevReadout`, `HudReadout`, `UiOverlay`), a dark clear colour, and three tests (contrast over panels and skies, no overrides or literal colours, text inside a panel). No exemptions. `docs/UI_STANDARD.md`.
  **Scope:** any Godot project; promote the generator, `UiContrast` and the tests to the toolkit.

- **Context:** a text colour that "obviously" reads on the panel.
  **Issue:** `danger` failed 4.5:1 on the pressed-button fill (4.2); only the all-pairs test saw it.
  **Solution:** test every text role against every surface, panels judged over white.
  **Scope:** palette tweaks.

- **Context:** the full suite grew past the toolkit's 240 s default timeout (exit 124).
  **Issue:** time was not in the tests' logic: `log_level: 2` echoed every passing assertion through the Windows console (~60 s), and `await physics_frame` loops ran paced at 60 Hz wall clock (~110 s). `.gutconfig.json` `dirs` also made `--test-path` run the whole suite.
  **Solution:** `log_level: 1`, no `dirs` in `.gutconfig.json`, `tools/etk/test.sh` adds `-- --fixed-fps 60`, 3 shards and `--timeout 600`; compute sweeps live in `tests/integration/` (`--full`). 245 s -> ~37 s. Read `logs/test/*.xml` before guessing. `docs/TESTING.md`.
  **Scope:** any Godot GUT project run headless on Windows.

- **Context:** merging the wound-chain raft (`RaftLinks`) into main (2026-11-13).
  **Issue:** exit-time leaks came back (MultiMeshes and about 130 objects) once rafts had links. Inner `RefCounted` classes formed a loop: each `Strand` held its `Layer`, and each `Layer` held its strands. RefCounted never frees a loop, so every layer and its MultiMesh outlived the scene.
  **Solution:** break the loop when the node leaves the tree (`RaftLinks._break_reference_cycles`), or keep the back-pointer as a `weakref`. Check headless with `--quit-after` after merging anything that adds RefCounted graphs.
  **Scope:** GDScript inner classes that point at each other.

- **Context:** previewing the game in the Compatibility renderer, which a web build uses.
  **Issue:** all the water drew white: the shader rebuilt scene depth with the Vulkan clip range, so every pixel read as shallow foam.
  **Solution:** branch on `CURRENT_RENDERER == RENDERER_COMPATIBILITY` (depth is -1..1 there). Check a change to a depth or screen shader with `--rendering-method gl_compatibility` too.
  **Scope:** any spatial shader reading `hint_depth_texture`.
