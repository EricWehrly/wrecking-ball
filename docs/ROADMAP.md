# Roadmap

Status as of 2026-11-05. Order is priority; first incomplete item is next. Phases come from [Development-Roadmap](design/Development-Roadmap.md); this file tracks the work. Greybox only; audio/visual ideas in [AV_LATER.md](AV_LATER.md).

## Order of things to lock in

1. ✅ UI standard and dark theme ([UI_STANDARD.md](UI_STANDARD.md)).
2. ✅ Sandbox hub (`main.tscn`) and debug keys (`DebugKeys`, `scripts/debug/debug_keys.gd`; table in the `0` overlay).
3. 🔮 Camera and input feel tuning, plus toolkit promotion (below, and the UI pieces in UI_STANDARD.md).
4. 🔮 First-fight tuning inside the sandbox.
5. 🔮 Gun pickup/drops and the in-ball build menu (the core loop).
6. 🔮 Dimension switching wired to the world (slide turn, layers from the track generator).
7. 🔮 Altar and save (parked; open questions in [ALTAR_SAVE.md](ALTAR_SAVE.md)).

Detail by phase and milestone follows.

## Phase 1: Core prototype ("prove marble physics and gun collection feel")

### Milestone 1.0: Foundation
- ✅ Project scaffold from roller-ball `6200fde` (ball, control scheme, gravity-aware physics, Jolt)
- 🔄 Design vault imported to [design/](design/README.md); stale lines (engine, status) still to fix

### Milestone 1.1: Camera and input conventions (the Phantom + GUIDE trial)
Goal: the toolkit's "the camera solution" and "the input solution" are proven against a second game, or the finding is recorded.
- ✅ Player rig: one real `Camera3D` + `PhantomCameraHost`; `OrbitShot` (user orbit, mouse and right stick) as a pcam driven by `OrbitShotDriver`; `orbit_camera.tscn` retired
- ✅ GUIDE contexts (gameplay, build_menu stub, menu) replacing the copied `InputManager`; stable context ids; rebinding is overrides-only and persisted as an `input_bindings` document; last-used-device tracking. `InputManager` remains only as an adapter because the toolkit ball calls it by name
- ✅ Gravity-frame-aware Phantom shot (the `ChaseCamera` gap): tested through 5 orientations and a 90 degree gravity slide
- ✅ Bog-needed shots as tests of the fit: build-menu camera inside the ball (blends to and from the orbit, rendered capture checked); dimension-slide turn (camera half only, tested; no world rotation yet)
- 🔮 Camera feel: distance, height, pitch limits, follow speed, stick/mouse rates are roller's numbers, not tuned for bog (needs the user's judgment)
- 🔮 Build menu: depth of field on the gun layer, the menu itself (context stub only), pausing physics while open
- 🔮 Rebinding UI (the events and store exist; nothing raises them yet) and control prompts on `ActiveInputDeviceChanged`
- 🔮 Promote proven pieces to `edub-toolkit`, each with a `migration.md` entry (see below)

Findings: [lessons-learned.md](../.github/lessons-learned.md), "Milestone 1.1".

**Looks ready to promote (game-agnostic already, no bog names):**
- Input, first: `InputActionFactory`, `InputBindingCodec`, `InputContexts`, `InputBindings` (+ the four rebind/registered events), `InputMappingBuilder`, `ActiveInputDevice(+Changed)`, and `tests/unit/input_driver.gd`. Surfer carries near-identical copies (`Surfer*`-prefixed, plus its edge-action mirroring) so this is a convergence, not a new design.
- Camera: `OrbitShotDriver` (the pcam orbit with gravity frames), and the rig scene recipe (host on the Camera3D, `tween_on_load` off, per-pcam tween resources, lend/land tween on a transition).

**Obstacles that remain:**
- The toolkit `controllers/ball.gd` hard-depends on the `InputManager` and `GameManager` autoloads; it must be decoupled before bog's adapter can go.
- `TestInputDriver` reaches `GUIDE._input_state` (private) to fake a connected pad; that belongs in the toolkit's `GuideInternals`.
- `EventBus.reset()` in tests drops singleton subscriptions (`GameManager`).
- Roller-copied `GameManager`, `Events` and the HUD/settings panels still declare signals (baseline, scheduled for replacement).
- `build_menu_toggle`-style actions must not be mapped in two swapping contexts (re-fires on a held key); a toolkit doc note.

### Milestone 1.2: Guns on a sphere (largest technical risk)
Target: 50–100 guns typical, 200+ max ([Technical-Design](design/Technical-Design.md)).
- ✅ Spike: collision-child vs jointed bodies vs kinematic followers vs visual-only, 0 to 400 guns, tick time and rolling behavior. Method, numbers and recommendation: [GUN_SPIKE.md](GUN_SPIKE.md)
- 🔄 Gun pickup and magnetic attachment (needs 2+ connections, hold ~0.5 s): seam built (`scripts/guns/`, dev scene `scenes/dev/gun_spike.tscn`); drops from enemies and the build menu are not
- 🔄 Size vs density: `GunLoad` sets radius and mass from surface and interior guns; its `drive_scale` (density effect on acceleration) is computed but not yet applied to the ball
- 🔮 Decide gun hit detection (socket lookup from the impact point vs kinematic hit bodies; see GUN_SPIKE.md)
- 🔮 Passive auto-fire from orientation; musical cadence deferred ([AV_LATER.md](AV_LATER.md))

### Milestone 1.3: First fight
- 🔮 1–2 enemy types, simple spawning
- 🔮 Bond-weakening damage (guns break away)
- 🔮 One test dimension with basic terrain

## Phase 2: System implementation (not started)
Dimension system foundation, lock framework, altar, build menu, ability unlocks (dash, jump, slam as ball abilities), save/load, boss framework. See [Development-Roadmap](design/Development-Roadmap.md).

## Investigation
- How far bog should converge with roller-ball on shared ball behavior (current rule: copy and diverge; refine later).
- Procedural curve-based terrain generator: bog-specific or a toolkit candidate beside `city_gen`.

---
**Signature**: O2 L1
