# Procedural track generator

Marble-run geometry built from composable curve primitives, deterministic by seed. Code in [scripts/levelgen/](../scripts/levelgen/), playground in [scenes/dev/track_gen_dev.tscn](../scenes/dev/track_gen_dev.tscn), tests in `tests/unit/test_levelgen_*.gd` (the mesh, spec and physics sweeps are in `tests/integration/`, slow tier: see [TESTING.md](TESTING.md)).

## Try it

Open `scenes/dev/track_gen_dev.tscn` and run it (F6). The real `Ball` rolls under its normal input actions (WASD, Shift to brake, R resets to the spawn point), so no driver script exists: the dev scene only feeds the ball its camera basis through the public `set_camera_basis`.

| Key | Effect |
|---|---|
| 1 gentle road, 2 spiral descent, 3 half-pipe, 4 bowl, 5 two interweaving layers | rebuild from that preset (same seed) |
| N | new random seed |
| L | add the next layer (bigger, crosses the previous one) and spawn on it |
| B / `[` `]` | respawn / spawn on previous or next layer |
| `-` `=` | change `ball_scale` (the track is rebuilt around a smaller or bigger ball) |
| `\` | toggle resizing the ball to the spawn layer's scale (on by default) |
| Q / E | turn the chase camera |

The camera is a plain `Camera3D` that trails the ball's velocity. The ball is resized by swapping its sphere shape and mesh scale (Jolt ignores node scale on bodies), only in the dev scene.

## Method

Pipeline: `TrackSpec` (data) → `TrackPath` (centerline) → `TrackProfile` (cross-section rings) → `TrackMeshBuilder` (sweep/revolve) → `TrackMeshData` (triangle soup) → `TrackAssembly` (nodes + `ConcavePolygonShape3D`).

- **Spec.** `TrackSpec` holds `rng_seed`, `ball_scale`, `layer_growth` (1.2) and `TrackLayer`s. A layer has one profile (road, channel, half-pipe, rails), a scale (`ball_scale * 1.2^index` unless overridden), an origin/yaw and a list of `TrackSegmentSpec`s. All lengths in segments are in ball diameters. `canonical_json()`/`spec_hash()` give a stable fingerprint.
- **Centerline.** Every primitive supplies yaw, pitch and bank as closed-form functions of horizontal distance; the integrator walks them in 0.5-diameter steps. Primitives: `line`/`ramp`, `arc`, `helix` (radius can change along it, so it is also a spiral), `sine` (waveform with banking), `hill` (loop-free bump or dip), `stairs` (flat treads, vertical risers), `bowl` (terminal). Pitch and bank are blended over the first few diameters of each segment so neither jumps at a join; a path's first segment is not blended (see lessons).
- **Sine.** Yaw is `atan(A·k) · hann(u) · cos(k·u)`: the weave leaves and rejoins the straight on the start heading with no net drift and is symmetric about the centre line. Bank follows curvature.
- **Profiles.** Closed counter-clockwise rings in (right, up). Road: flat with curbs. Channel: vertical walls, quarter-circle fillets, flat floor. Half-pipe: a channel whose fillet eats the floor. Rails: two 8-sided tubes plus ties. Road/channel/half-pipe are slabs with thickness so there is no zero-thickness sheet to tunnel through.
- **Sweep.** Rings are placed on the banked frame at every sample, joined by quads and capped with `Geometry2D.triangulate_polygon`. Stairs use the sample's `drop` (world-vertical) and repeat a ring at the same position: that quad is the riser.
- **Bowl.** A (radius, height) ring revolved about the vertical axis: flat floor, quarter-circle transition, rim, flat lip. The path ends flush with the lip's outer edge, so the ball rolls over the lip and drops in.
- **Layers and interweaving.** `TrackGenerator.add_interwoven_layer` picks a point 25–60 % along the previous layer, starts the new layer over (65 %) or under it, heading 55–120° across, with a level lead-in so the crossing happens at the anchor. `TrackClearance` (wall height of the lower layer + slab + 1.6 diameters of ball headroom) rejects overlaps with every earlier layer and with itself; up to 24 seeded attempts, the last is kept if none clears. Presets: `gentle_road`, `spiral_descent`, `half_pipe`, `bowl`, `interweave`; `add_next_layer` cycles road → rails → half-pipe → spiral.
- **Collision.** One concave trimesh per piece, built from exactly the faces that are rendered, with `backface_collision = true`.

## Findings

- **Trimesh was stable at speed.** A ball on a 25° channel (≈ the scheme's speed cap within a few seconds, `continuous_cd` on) never left the track in the headless test. Solid slabs plus backface collision are the reason it is not even close: no sheet to cross. No convex decomposition was needed for static tracks.
- **Godot front faces are clockwise.** `TrackMeshData.add_triangle` orients each triangle from an expected outward normal instead of trusting vertex order; a test checks winding against stored normals.
- **The rest rule bites at spawn.** The toolkit's `RigidBodyGravityApplier` puts a still ball to sleep after 30 ticks. A ball spawned exactly on the path's first sample balances on the start cap's rim and sleeps there forever, even on a 25° slope. Spawns are therefore two diameters in, and a path's first segment starts at its own slope instead of easing in from level.
- **Rotated worlds work.** Tilting the track node and the ball's gravity together (90°, and a 120° rotation about (1,1,1)) rolls the same distance as upright. No generator code is gravity-aware; it relies on the ball's `gravity_frame`.
- **Not verified:** feel under player input (only passive rolling is tested), rails at layer scales above 1 with an unscaled ball (the gap grows with scale; the dev scene scales the ball for this reason), and stairs under a rolling ball.
- **Unused `scenes/levelgen/`:** the brief reserved it; nothing needed a scene beyond the dev one, since the track is assembled in code.

## For your judgment

- **Channel and half-pipe width.** Channel 4.5 diameters wide with 1.5 fillets and 2.5 walls; half-pipe 6 wide, radius 3. Road 4 wide with 0.5-high curbs. All in `TrackProfile.DEFAULTS`.
- **Banking.** Arcs 8–14°, spirals 18–24°, half-pipe weaves 25–35°. Roads curve with only curbs to hold the ball at speed, so a hard unsteered turn can throw it off; whether that is wanted is a design call.
- **Slopes.** 3–9° descents. Steeper slopes make the ball speed-capped quickly (the scheme's `max_speed`).
- **Scale.** 1.2× per layer on width, radius and length alike. If the ball also grows 1.2× the relative proportions stay constant; if it grows slower, later layers feel roomier. The `-`/`=` and `\` keys exist to try this.

## Promotion to the toolkit

Largely game-agnostic. `TrackSegmentSpec`, `TrackLayer`, `TrackSpec`, `TrackPath`, `TrackProfile`, `TrackMeshData`, `TrackMeshBuilder` and `TrackClearance` depend only on engine types; they have no autoloads, no `Ball`, no bog scenes. Candidates to generalise first: rename `Track*` to a neutral prefix, move the diameter-based units to a plain `unit` parameter, and give the generator a recipe registry rather than the hard-coded bog recipes. Keep in bog: `TrackGenerator`'s recipes and presets (they encode this game's ball-sized proportions), `TrackAssembly`'s layer colours and spawn heights, and the dev scene. There is no `city_gen` at the toolkit's current pin (`831acbe`), so overlap with it could not be checked; compare before promoting. Promotion needs a `docs/migration.md` entry there.

## Lessons

- A body that stills for half a second sleeps for good: never spawn on an edge or a flat patch the ball cannot leave.
- Blending a segment's pitch toward the previous segment's by lerping the values distorts the segment (a hill lost its height and did not return to level). Blend only the gap between the previous end and the segment's own entry value.
- A one-sided "sine" (yaw = sin) bulges to one side only. A symmetric weave needs a windowed cosine yaw.
- One assertion per triangle makes a GUT test take a minute; aggregate counts and assert once.

---
**Signature**: O2 L1
