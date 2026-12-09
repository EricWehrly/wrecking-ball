# Roadmap

Status as of 2026-11-08. Order is priority; first incomplete item is next. Detail and reasoning: [PLAN.md](PLAN.md). Greybox only; audio/visual ideas in [AV_LATER.md](AV_LATER.md).

## Phase 1: "The swing feels good"

### Milestone 1.0: Foundation
- ✅ Repo from ball-o-guns `285d57e`, toolkit `831acbe`, private GitHub remote
- ✅ Plan ([PLAN.md](PLAN.md)); open questions still waiting on you
- ✅ Trim bog-only systems (guns, dimensions, altar, save codec, track generator, rolling ball, hub, build menu), rename `Bog*` to `Wb*`

### Milestone 1.1: Raft and walking
- ✅ `RaftFrame` (radial up and height, no engine gravity)
- ✅ Raft of chain links (`RaftLinks`, first-pass look, not greybox)
- ✅ Kinematic player walker, camera with radial up (`OrbitShotDriver` via `gravity_frame()`)
- 🔮 Walking feel, camera feel (your call)

### Milestone 1.2: Ball and chain
- ✅ Hand from mouse; flail, spin, launch (kinematic sweep); GUIDE swing context
- ✅ Video of spin, carry behind the head, long-reach launch (`-- --swing-demo`)
- 🔄 Raft strikes: link spray and mass loss by side wired (`RaftStrikes`); no mass consequence yet (open question)
- 🔄 First-pass VFX (spray, impact, splash, trail, chain rattle); in-arena tuning not done

### Milestone 1.3: Enemies
- ✅ Arena cast from MakeHuman: player, thug, netter, brute ([CHARACTERS.md](CHARACTERS.md)); player arms posed by IK
- 🔮 Leg IK and stepping on the curved shell
- 🔮 MakeHuman walker enemies, melee, health
- 🔮 Ball damage and knockback; kill or knock-off into ragdoll

### Milestone 1.4: Rooms
- ✅ Opening run: empty arrival, camera tilt, mace at the first gateway, one enemy per room, then pairs and crowds ([PLAN.md](PLAN.md#the-run-opens-gently-built-2026-12-08-from-you))
- 🔮 Mace thrown to the hero instead of picked up (talk it through)
- 🔮 Raft travel on a track between rooms, adaptive difficulty director, the two exit gates, health rules

### Milestone 1.5: Loot and score
- 🔮 Floaters and the bag (money, heal, 1-up, mass refill)
- 🔮 Score, persisted high score, game over

## Phase 2: "One more run"
- 🔄 Drowned-colosseum look: first pass (arcades, water, vines, audience with flowers, curtain gate)
- 🔮 Shop and weapon upgrades; more enemy types; procedural animation polish

---
**Signature**: O2
