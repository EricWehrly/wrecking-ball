# Input: Claude's first take (before the design brief)

Written 2026-11-08 from the game pitch alone, before the user's own mouse + keyboard scheme arrived, so the two can be compared. Not a decision.

## Mouse + keyboard

| Input | Action |
|---|---|
| `WASD` | Walk on the raft. Camera-relative, projected onto the tangent plane at the player's feet; "up" is always the radial direction from the raft centre. |
| `Space` | Hop (radial impulse; falls back to the shell, no world gravity). |
| Cursor (visible, not captured) | Aim point for the ball. The cursor ray is intersected with a sphere of radius *reach* around the player's hand; the ball is pulled toward that point. The far hit is used when the near one is inside the raft, so the ball can be driven *through* the raft. |
| `LMB` hold | Grip the chain: the ball chases the aim point (kinematic spring on the chain, speed-capped). |
| `LMB` release | Let go of the aim: the ball keeps its velocity and swings on the taut chain (tethered momentum, damped), it is not thrown away. Grab again with `LMB`. |
| Mouse wheel | Reach: chain length between short (close swings, fast) and long (sweeps, slow). |
| `Shift` hold | Reel the ball in hard toward the player (defensive, and to drag a hooked floater home). |
| `RMB` hold while ball touches a floater | Hook it to the ball; releasing `RMB` drops it on the raft. |
| `E` | Interact: open a bag, push through a curtain. |
| `Q` / `E`-less alternative: middle-mouse drag | Orbit the camera yaw around the player's radial up. The camera otherwise auto-follows behind the player at a fixed pitch. |

Reasoning: the mouse is busy with the ball, so the camera must not need the mouse for normal play; that is why the cursor stays visible and the camera follows on its own.

## Gamepad swing (a swing at it)

- Left stick walks, right stick is the ball's direction in screen space (deflection = distance from the player's hand, up to *reach*).
- `RT` hold = grip (ball chases the stick), release = free swing. `LT` = reel. Bumpers step reach. `A` hop, `X` interact.
- Spinning the right stick in circles produces the big orbit swings; a quick flick produces a strike.

## Open questions

1. Does release mean "let go of the aim" (above) or "throw the ball" (it leaves the chain's arc until the chain snaps taut)?
2. Can the player strike their own raft on purpose (e.g. to shed mass and speed up), or is raft damage purely a penalty?
3. Is the ball's height above or below the raft limited, or is the full sphere around the player in play?
