# Enemies and Bosses

## Enemy System

### Additive Spawning
- Enemy types are **additive** per dimension
- Fight new enemies for each dimension entered
- Earlier dimension enemies still present in later dimensions

### Attack Type Progression (Early Dimensions)
Early difficulty dimensions should follow enemy attack type progression:
1. **Melee**: Basic close-range attacks
2. **Polearm**: Mid-range thrust attacks
3. **Sword & Board**: Defensive enemies with shields
4. **Arcing Arrows**: Projectiles with arc trajectory
5. **Bolts with travel time**: Crossbow-style with lead time required
6. **Cannonballs**: Heavy projectiles with physics

**Critical Threshold**: Things escalate once enemies have hitscan gunpowder+ guns (same as player)

### Content Strategy (Early Development)
- Spawn only ONE enemy type per dimension hop
- Multiple types may be available for that dimension
- Allows dimension reuse until sufficient content is created
- Reduces content creation burden for early drafts

## Boss System

### Boss Mechanics
**Weapon Configuration**
- Bosses get additive potential weapon configurations
- Each dimension unlocked allows bosses to express weapon preferences (like player altar system)
- Configurations become more complex with dimension count

**Weapon Drops**
- Each boss drops "their" weapon in the configuration they used
- Provides powerful unique randomly-rolled items
- Must overcome boss to obtain
- Boss weapons don't unlock components, but recipes can be saved

### Boss Design Philosophy
Exaggerated versions of enemies from their dimension

### Boss Examples

#### Pirate Skeleton (Ocean/Pirate Dimension)
- Fights with saber
- Prioritizes biggest, most obnoxious cannonballs
- Effects: Knockback, bounce, large area damage

#### Blue Devil (Demon Dimension)
- Tries for hottest, fastest flamethrower possible
- Fire and wax theming

#### Super Cop (America Dimension)
- Dual-wields Rambo-style machine guns
- Heavy suppression fire

#### Dystopian Hunter (Dystopian Dimension)
- Wallhacks to find player location
- Demands to see papers (flavor)
- Headshot point-blank no-scope noob-tube grenade launcher
- Real PITA but can scale to hit softly
- **Conditional spawning**: Only spawn if player has enabled relevant functions (e.g., dual wielding)

#### Baron Samedi (Voodoo/Swamp Dimension)
- Voodoo-themed boss
- Swampy, New Orleans aesthetic

### Boss Spawning
**Dimension Transition**
- Kill boss to initiate dimension transition
- Collection of bosses spawn each time you expand new dimension
- Boss selection has influenceable RNG
- **Unlock condition**: Need 3 boss kills to trigger new dimension
- Boss combination often determines which dimension is reached

## Enemy Variants by Dimension
See [[Dimensions-Catalog]] for dimension-specific enemy theming and weapon types.

### Example Theming
- **Medieval**: Cavalry charges, sword-wielding knights
- **Wizard**: Magical enemies, spell-casters
- **Sci-fi**: Laser/pulse weapon users
- **America/High School**: M16s, Colts, S&Ws, Browning rifles
- **Demon**: Vampires, devils, skeletons
- **Voodoo/Swamp**: Enemies that cause friendly fire or self-damage

## Related Systems
- [[Dimension-System]] - Boss kills trigger dimension changes
- [[Weapons-System]] - Boss weapon configurations and drops
- [[Dimensions-Catalog]] - Enemy types per dimension
