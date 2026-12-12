# Weapons: a range of behaviours (proposal, needs sign-off)

Rule (from you, 2026-11-13): gladiatorial, and no duplicates. Each weapon is one distinct *verb*
in the sumo game (what it does to a fighter's footing, or to a ball), not a reskin of another.

## What we have, by verb

| Who | Weapon | Verb |
|---|---|---|
| Hero | wrecking ball on a chain | **swing**: momentum blows at range; the overhead whirl is a shield |
| Shieldman | gladius and scutum | **block**: frontal hits glance off; the ball must come round |
| Spearman | long spear | **keep away**: longest reach, weak inside his guard |
| Thug | two hand axes | **rush and board**: fast, leaps onto your ball |
| Netter | net and trident | **tangle**: slows you or stalls your chain |
| Brute | great axe | **chop the ball**: big bites out of a raft; heavy landings |
| Any armed enemy | spiked ball section | **ram**: the ball itself is the weapon |

## Candidates: new verbs

Each is based on a real gladiator type.

1. **Laquearius (lasso):** throws a loop and **pulls**.
   - On a fighter, it yanks him off balance toward the thrower, or off his ball.
   - On the hero's chain, it's a tug-of-war over the ball.
   - The rope can reuse the wrecking chain's sim.
2. **Scissor (arbelas, a crescent blade on the forearm):** **catches** the chain.
   - The hero's chain is caught in the crook, and the ball stalls or is redirected.
   - Up close, a short fast cut.
   - He's the counter to the hero's swing, as the shield counters her straight hits.
3. **Shield-basher (scutum, no blade):** **shoves**.
   - Charges and bashes, and braces like a wall.
   - Pure sumo: he never wounds, he only pushes.
4. **Veles (javelins or sling):** **ranged chip**.
   - Hits balls from across the water and runs from close range.
   - He forces you to close the gap.
5. **Pole-hook (contus):** **steers your ball**.
   - Hooks your ball and drags it, spins it, or holds it at arm's length.
   - It's a hand-held tether; the tethers in the plan follow from it.
6. **Boxer (caestus):** **grapples and throws**.
   - Fast short blows with big stagger.
   - Boarded, or boarding, he grabs and throws you off the ball.
   - This needs a two-body hold.

Left out as duplicates:
- Dimachaerus twin swords would rush like the thug.
- Bolas would tangle like the net.
- A trident without the net would thrust like the spear.

## Movement and animation: where we are, and what these need

- **Now (procedural, no authored clips):**
  - Each attack is a hand target per phase (guard, wind-up, strike, recover) in `EnemyPoses` (`OVERHEAD`, `SIDE`, `THRUST`).
  - Two-bone IK puts the arms on those targets.
  - A lean node tilts the body.
  - Below the waist nothing moves: no stepping, no jogging on the ball, no bracing, no landing crouch.
- **What the new verbs need beyond hand targets:**
  - Rope: lasso; the scissor's catch acts on the chain. This is within reach, because the wrecking chain sim exists.
  - A whole-body lunge: shield bash, the throw.
  - A two-body hold: grapple.
  - Readable legs: jogging the ball, bracing, heel-lock. Every fighter needs these whatever the weapon.
- **Options:**
  - **A. Stay procedural (recommended):**
    - each weapon's moves become data (keyframed hand, off-hand, lean and lunge per phase);
    - add a leg layer: foot IK planted on the ball's surface, steps driven by walk and jog speed, a wide stance when braced.
    - It works with radial "up" on a ball, and it keeps what has looked good so far.
  - **B. Authored clips (MakeHuman/Mixamo) in an AnimationTree, with IK on top:**
    - full-body motion reads better;
    - but clips assume flat ground and world up, so on a curved, rolling ball they fight the IK;
    - and every weapon needs its own clip set.
  - **C. Hybrid:** authored upper-body attack clips over procedural legs.

## Decided

- **Animation: A, stay procedural** (2026-11-13). The leg layer came first and is built (`FootPlanner`, `LegRig`):
  - planted feet are pinned to the ball's surface, so they roll with it, and step back under the hips one at a time;
  - jogging a ball on the spot reads as jogging;
  - heels locked, the stance widens;
  - in the air the feet tuck.
- **The hero keeps the wrecking ball for now** (2026-11-14). Other weapons for her may come later. The new weapons are enemy weapons.
- **First two: the scissor and the lasso** (2026-11-14):
  - **Scissor (catches the chain):**
    - A ball that would hit him from the front is caught in his arbelas instead (`catch_skill` per archetype).
    - The ball then hangs from his blade for `catch_seconds` and the hero can't spin it.
    - Yanking the hand away pulls him toward her, and a hard enough yank (he staggers) frees the chain. It's a counter-play: rip him off his own ball.
    - He doesn't board. He holds his ground and waits for the swing, and up close cuts with a short blade.
  - **Laquearius (lasso):**
    - Throws a loop at range. On a catch, a rope joins his hand to the target.
    - He hauls in pulses, which draws her toward him and off her footing; he braces against the recoil.
    - The rope drops when the ball hits him, when he goes in or leaves his feet, or after `lasso_seconds`.
    - Close in, a dagger thrust.
- **Next two: the shield-basher and the veles** (2026-11-14):
  - **Shield-basher:**
    - His blows only shove (`wounds = false`), and he lunges into each bash.
    - Braced, he takes only 35% of a shove from in front (`frontal_brace`), so the ball has to come at him from the side or behind.
    - He boards.
  - **Veles:**
    - Lobs javelins on a real arc from up to 13 m: 70% at his opponent's ball on the side facing him (it chips and shakes it), 30% at her (a wound).
    - Hangs back at a 4 m gap, and only jabs up close.
- **Last two: the pole-hook and the boxer** (2026-11-14):
  - **Pole-hook:**
    - Within 3 m of his opponent's ball he sets a hook (`PoleHook`) and holds the ball at the pole's length: a close is pushed off, a retreat dragged back, and his own ball takes the reaction by mass.
    - He twists the ball to roll its top away from him, so the rider has to jog against it.
    - He lets go when the ball hits him, when it's wrenched out past 4.4 m, or after 3 s.
  - **Boxer:**
    - Fast, short punches.
    - He boards, and on the same ball he grabs (`GrappleHold`): he holds her pinned in front of him for 0.7 s, then throws her up and off, away from him.
    - Striking him with the ball, or staggering him, breaks the hold.

---
**Signature**: P1
