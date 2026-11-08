# Core Mechanics

## Player Character: The Magnetic Field

### Identity
You're a sentient magnetic field that picks up and holds guns together. You roll like a marble through skate park environments.

### Size and Density System
**Surface Area vs. Interior Space**
- Guns on the surface provide area coverage and weapon functionality
- More surface guns = larger sphere = more pickup capacity but slower movement
- Interior guns = higher density = faster acceleration and impact damage
- Player must balance growth strategy: spread out or compact

### Damage System
**Magnetic Field Weakening**
- You don't take traditional damage
- Magnetic bonds between guns weaken when hit
- Visual feedback: brightness lowers, color shifts red
- Guns with few active bonds break away first when bonds are damaged
- Losing guns reduces your size/density/power
- Guns that break away are lost forever

### Controls
**Base Controls**
- **Density/Spread Buttons**: 
  - Become more dense: compress interior space, faster movement, higher accuracy
  - Become more spread out: expand surface area, more weapon coverage, slower movement
  - Larger size = more pickup capacity

**Dimension-Unlocked Abilities** (see [[Dimension-System#Intensity System]]):
- **Dash**: Quick directional burst of speed
  - Can unlock: dash-through damage, dash-reload, dash-dodge
- **Jump**: Leave ground, access vertical areas
  - Can unlock: jump-impact AoE, aerial attacks
- **Slam**: Ground-pound attack
  - Can unlock: shockwave effects, interrupt abilities
- **Additional abilities**: Unlocked through dimensional progression

**Ability-Based Mechanics**:
- Each ability can have effects trigger when used (dash damage, jump impact, etc.)
- Environmental challenges may require specific abilities
- Enemy patterns may demand ability usage for counters

## Gun Arrangement System

### Auto-Pickup
- Guns drop from enemies
- Automatically connect to closest available bonding points
- Must connect to 2+ existing guns without breaking existing connections between those guns
- And maintain connection for some time (0.5s?)

### Build Menu (Pause Mode)
**Camera Perspective**: View from inside center of ball, looking outward at gun layer
- Strong depth of field focused on gun layer
- Sidebar shows selected gun details and synergies

**Gun Manipulation**
- Pick up and move any gun freely in the web
- Modifier buttons for placement modes:
  - **Place**: Put gun in empty connection spot
  - **Replace**: Swap gun with existing gun
  - **Insert**: Add gun between existing connections
  We need to have visual preview "explaining" the mechanics of those.
  - Ideally modifiers should activate while triggers or equivalent modifier keys (ctrl, alt) are held

### Connection System
Wires / magnetic fields between guns
**Visual Feedback**
- **White**: Uninteracted gun
- **Half-opacity white**: Seen but not moved
- **Yellowish tint**: New weapon type or utility behavior not yet experienced

**Synergy System**
- Adjacent/directly linked guns create combo effects
- Connections colored to show active synergies
- Known synergies displayed in sidebar

## Related Systems
- [[Weapons-System]] - Gun types, components, and customization
- [[Dimension-System]] - How complexity scales with dimensions
- [[Level-Design]] - Marble physics and environment interaction
