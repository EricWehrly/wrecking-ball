# Content Examples

## Example Dimensions

This document provides detailed examples of how dimensions should be designed and implemented.

### Template Structure
Each dimension should define:
- **Lock Conditions**: Standard and challenging unlock paths
- **Ability Unlocked**: New player verb (if any)
- **Ability Mechanics**: What happens when ability is used
- **Ability Requirements**: Challenges necessitating the ability
- **Weapons**: Gun types available
- **Enemies**: Types and tactical behaviors
- **Aesthetic**: Visual theme
- **Boss(es)**: Boss encounters
- **Gameplay Mechanics**: New effects unlocked

---

## Fully Developed Example

### America / High School Dimension

**Lock Conditions**:
- **Standard**: Kill 1 boss (early game unlock)
- **Challenging**: Kill 1 boss + complete under time limit (narrower damage gap, early access to rewards)

**Ability Unlocked**: Dash
- Quick directional burst of speed
- Limited cooldown or charges

**Ability Mechanics**:
- **Dash-through damage**: Damage enemies you pass through
- **Dash-reload**: Reload all weapons while dashing
- **Dash-dodge**: Invulnerability frames during dash

**Ability Requirements**:
- **Hallway navigation**: Tight corridors require dash to avoid being surrounded
- **Charge attacks**: Some enemies have charge attacks that must be dash-dodged
- **Escape mechanics**: Dash away from overwhelming situations

**Weapons**: 
- M16s (assault rifle, medium range, medium damage)
- Colts (pistol, short range, low damage, high fire rate)
- S&Ws (revolver, medium range, high damage, slow fire rate)
- Browning rifles (long range, high damage, very slow fire rate)

**Enemies**: 
- **Pursuers**: Basic enemies that chase player, attempt to surround
- **Chargers**: Wind up and charge in straight line
- **Blockers**: Stand ground and force player to navigate around

**Aesthetic**: 
- High school setting (lockers, desks, cafeteria)
- Fluorescent lighting
- Tile floors perfect for marble rolling
- Institutional color scheme

**Boss**: Super Cop
- Dual-wields Rambo-style machine guns
- Heavy suppression fire forcing constant movement
- Occasionally charges with melee
- Drops: Dual machine gun configuration

**Gameplay Mechanics Introduced**:
- Suppression fire (reduces player accuracy when under fire)
- Basic accuracy mechanics
- Dash ability system

**Special Note**: Intentionally dark humor - requires enabling "Enable illegally dark humor" checkbox in menus

---

## Partially Developed Examples

### Demon Dimension
**Quick Summary**:
- Fire-based weapons and wax mechanics
- Vampires, devils, skeletons
- Castle aesthetic (stone, arches, fountains)
- Boss: Blue Devil (flamethrower specialist)

**Needs Development**:
- Specific ability unlock
- Lock conditions
- Enemy tactical behaviors
- Complete weapon list

### Wizard Dimension
**Quick Summary**:
- Wands and staves
- Castle aesthetic (reuse demon dimension)
- Magical spell-casting theme

**Needs Development**:
- All mechanical details
- Enemy types
- Boss design
- Unique mechanics beyond aesthetic

---

## Design Patterns

### Early Game Dimensions (1-3 Complexity)
- **Focus**: Introduce single ability
- **Enemies**: Simple attack patterns (melee, ranged)
- **Locks**: Single boss defeat
- **Mechanics**: One or two new gameplay effects

### Mid Game Dimensions (4-7 Complexity)
- **Focus**: Ability combos and synergies
- **Enemies**: Tactical behaviors (flanking, coordinated)
- **Locks**: Boss combinations or boss + world conditions
- **Mechanics**: Multiple interacting effects

### Late Game Dimensions (8+ Complexity)
- **Focus**: Mastery challenges
- **Enemies**: Complex group behaviors
- **Locks**: Multi-step quests, multiple conditions
- **Mechanics**: Powerful build-defining effects

---

## Content Creation Checklist

When designing a new dimension:
- [ ] Define clear lock conditions (standard and challenging)
- [ ] Determine if it unlocks a new ability
- [ ] List ability mechanics and requirements
- [ ] Design 3-5 weapon types with distinct roles
- [ ] Create 2-4 enemy types with tactical variety
- [ ] Establish visual aesthetic and theme
- [ ] Design boss encounter with unique mechanics
- [ ] Define new gameplay mechanics introduced
- [ ] Playtest lock difficulty and balance
- [ ] Ensure ability adds meaningful gameplay depth

---

## Related Documents
- [[Dimensions-Catalog]] - Complete dimension list
- [[Game-Design-Document]] - High-level design overview
- [[Dimension-System]] - Mechanical systems
