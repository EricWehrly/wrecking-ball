# Swing controls: spin speed, lock, brake, chain length

Status: ✅ built: slices 1 to 4 and the pad (2026-12-09), parry on attack timing (2026-12-26). Not built: the pad hand-placement scheme option in slice 5. Replaces the click-to-spin / click-to-arm / mouse-placed-hand scheme. Written 2026-11-28 from the owner's description and answers.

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

- **`SwingSim`** keeps its modes (FLAIL, SPIN, ARMED, FLIGHT, REEL). SPIN stops auto-spooling to `spin_rate_max`: `spin_rate` follows a `target`, raised by Accelerate, frozen by Lock, lowered by Brake, and falling by itself when unlocked and not accelerating, with the chain reeling in as it falls until the ball rests. `spin_radius` becomes the player's chain length, clamped to `[flail_length, reach_length]`.
- **`SwingInputScheme`** gains accelerate, lock/brake, chain-length and (pad) retract/extend actions; `hand`, `hand_stick` and the single `swing` action go. A small `PressDuration` reader (pure, unit-tested with fake clocks) turns one button into `tap` / `brake held`, so keys and pad share it.
- **`WreckingRig`**: hand placement (`move_hand`, `steer_hand`, `hand_offset`) stays on mouse XY. Whether the pad keeps it is open question 1; the pad's right stick turning the camera in the table above assumes it does not.
- **Parry** is a timing window on the attack input. An accelerate press within 0.35 s of a blow that could reach you (`RaftEnemy.is_strike_imminent`) is a parry instead: it catches the blow if the press is in the last 0.22 s (less with an off-arm wound), and is too early otherwise. Feints read as real. A button already held is not a parry, so parrying mid-spin means letting go and pressing again, which launches the ball while `release_launches` is on.
- **Controls tab** needs nothing: new actions appear from the registered context. Wheel inputs are not rebindable until the codec learns them (the mouse-button type landed with this branch; wheel and mouse axes did not).

## Slices (each shippable, tests first)

1. `PressDuration` + the new actions, old scheme still wired. Unit tests on tap / brake boundaries (0.12, 1.5).
2. Sim: spin speed driven by accelerate / lock / brake, no launch change.
3. Chain length (wheel and LB/RB) with limits.
4. Launch from lock; the `release_launches` experiment.
5. Pad: camera on right stick X, with a scheme option for the alternative (open question 1).
6. Parry on attack timing.

## Decisions (owner, 2026-11-28)

- **Hand placement:** chain length replaces it only if it has to. The owner's mental model is the mouse XY moving the hand, which leaves the pad without a way to place it once the right stick turns the camera. So hand placement stays on mouse XY for now, and the scheme gets options to try variants (see open question 1).
- **Unlocked, not accelerating:** the spin decelerates.
- **Deceleration reels the ball in:** the chain shortens as speed falls. Below a speed where the ball is no use even as a block it comes to rest (FLAIL).
- **First spin direction:** as before (`SwingSim._start_spin`: carried momentum, overridden by the hand's recent turn).
- **Pad X:** unassigned.
- **Chain length limits:** the maximum is the existing `reach_length` (11.0); the minimum is the resting length (`flail_length`, 1.45) that the reel-in settles at.

## Open questions

1. Pad hand placement vs camera on the right stick. Options to put behind scheme settings and try: right stick places the hand and the camera turns elsewhere (Q/E equivalents on the pad, D-pad); or no hand placement on pad. Which first?
2. The speed below which a decelerating spin gives up and rests, and how fast it reels in (tuning values, set in slice 2).
3. Should the wheel / LB / RB keep working while the ball is at rest, so a player can pre-set the chain length before accelerating?

---
**Signature**: P1
