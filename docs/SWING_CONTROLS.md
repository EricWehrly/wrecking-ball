# Swing controls: spin speed, lock, brake, chain length

Status: 🔮 proposal, awaiting sign-off. Replaces the click-to-spin / click-to-arm / mouse-placed-hand scheme in `SwingInputScheme`, `WreckingRig` and `SwingSim`. Written 2026-11-28 from the owner's description and answers.

## The scheme (owner's words, restated)

| Input | Mouse + keys | Pad | Effect |
|---|---|---|---|
| Accelerate | hold left click | hold RT | spin speed rises while held |
| Lock | tap right click (released 0.12 s to 1.5 s after press) | tap LT | spin speed freezes where it is |
| Brake | hold right click past 1.5 s | hold LT past 1.5 s | spin speed falls while held past the threshold |
| Chain length | wheel up extends, wheel down retracts, to its limits | RB extends, LB retracts | sets the spin radius |
| Launch | left click once locked | RT once locked | the existing armed-launch: the ball goes when the sweep faces forward |
| Parry | left click / RT while an enemy attack is imminent | same | replaces right click / X parry |
| Camera | | right stick X | LB/RB no longer turn it; Q/E stay on keys |

Under test first, owner suspects it is wrong: lifting left click while spinning also launches, without a lock. Build it behind one flag (`release_launches`) so it can be switched off.

Presses shorter than 0.12 s are ignored as bumps. Lock happens on release, not at 1.5 s.

## What changes in the code

- **`SwingSim`** keeps its modes (FLAIL, SPIN, ARMED, FLIGHT, REEL). SPIN stops auto-spooling to `spin_rate_max`: `spin_rate` follows a `target`, raised by Accelerate, frozen by Lock, lowered by Brake. `spin_radius` becomes the player's chain length, clamped to `[flail_length, reach_length]`. Unlocked and not accelerating: open question 2.
- **`SwingInputScheme`** gains accelerate, lock/brake, chain-length and (pad) retract/extend actions; `hand`, `hand_stick` and the single `swing` action go. A small `PressDuration` reader (pure, unit-tested with fake clocks) turns one button into `tap` / `brake held`, so keys and pad share it.
- **`WreckingRig`**: hand placement (`move_hand`, `steer_hand`, `hand_offset`) goes if the owner confirms the chain length replaces it (open question 1). The sandbox's `mouse_degrees_per_pixel = 0.0` then no longer needs to be zero.
- **Parry** becomes a timing window on the attack input: an `AttackImminent` query on enemies (their wind-up) lets the same press parry instead of accelerating. Needs a look at what enemies already expose before it is sized.
- **Controls tab** needs nothing: new actions appear from the registered context. Wheel inputs are not rebindable until the codec learns them (the mouse-button type landed with this branch; wheel and mouse axes did not).

## Slices (each shippable, tests first)

1. `PressDuration` + the new actions, old scheme still wired. Unit tests on tap / brake boundaries (0.12, 1.5).
2. Sim: spin speed driven by accelerate / lock / brake, no launch change.
3. Chain length (wheel and LB/RB) with limits.
4. Launch from lock; the `release_launches` experiment.
5. Remove hand placement; camera on right stick X (and mouse look if confirmed).
6. Parry on attack timing.

## Open questions

1. Does chain length fully replace mouse hand placement? (The owner thinks so and wants to be sure.) If so, should the mouse turn the camera?
2. Spinning, not accelerating, not locked: hold speed, decay slowly, or drop to flail?
3. Spin direction on the first accelerate with no hand motion to read: last direction, or a fixed one?
4. After a brake brings speed to zero, does the ball reel back to flail?
5. Pad X was parry; once parry moves to attack timing, what takes X?
6. Chain length limits: the existing `flail_length` (1.45) to `reach_length` (11.0), or tighter for the spin?

---
**Signature**: P1
