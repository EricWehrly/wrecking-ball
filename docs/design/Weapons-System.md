# Weapons System

## Gun Collection
Guns drop from enemies and are auto-equipped to your magnetic sphere. Each gun contributes to your overall power and creates synergies with adjacent guns.

You collect various components as they appear on enemy weapons.

## Gun Components

### Component Types
- Stocks
- Barrels
- Grips
- Foregrips
- Rails (top/fore/under)
- Hilts
- Blades
- Frames

**Note**: Different gun types may have different component slots available.

## Altar Customization System

### How It Works
- Each dimension has an altar
- Bring one gun body that drops in that dimension to the altar
- This unlocks customization for that gun type
- Configuration saved per gun type / body and persists between runs

### Preference System (Not Concrete Assignments)
**Priority Chain**: "Ideally X. If not in stock, then Y, then Z, then A..."
- Player expresses component preferences, not concrete requirements
- Dimensions are additive, so stock varies by complexity level
- **Conditional preferences**: Eventually customize with logic (e.g., "don't take silencers if explosives are equipped")
- Robust controls for re-ranking:
  - +/- 1/10/100 with keypress modifiers (Ctrl, etc.)
  - Direct input: "make this #13"

### Retrieving Configured Guns
- Visit altar to retrieve "your" gun for that dimension
- Auto-equips you with saved configuration
- Any gun of that base type converts to your saved configuration
- Works across ALL dimensions
- Component unlocks persist between runs - restore familiar arsenal easily

### Visual Style System
Base guns and components are rendered in the style of the dimension that introduces them (visual only or should that also influence properties?).

**Dynamic Appearance**: Same components take on different appearances across runs/configurations based on where they were unlocked:
- Silencer from medieval high-tech realm vs. leopard-print feline realm
- Rifle scope: fleshy and demonic vs. hot pink
- Creates visual variety and reflects dimensional journey

## Boss Weapons

### Unique Drops
- Each boss drops "their" weapon in configuration they used
- Powerful unique randomly-rolled items
- Must overcome boss to obtain
- **Exception**: Boss weapons don't unlock components for customization
- Recipes can be saved if you have unlocked components

## Gameplay Mechanics (Unlocked via Dimensions)

### Status Effects
Unlocked through high-complexity dimensions (see [[Dimension-System#Intensity System]]):
- **Slow**: Reduces enemy movement speed
- **Stun**: Temporarily disables enemy
- **Freeze**: Stops enemy completely for duration

### Damage Modifiers
- **Damage over Time (DoT)**: Poison, burn, bleed effects
- **Chain attacks**: Arc/jump between multiple enemies
- **Piercing**: Projectiles pass through enemies
- **Area of Effect (AoE)**: Splash damage radius
- **Critical hits**: Random high-damage strikes
- **Lifesteal**: Vampiric healing from damage dealt

**Unlock System**: More complex dimensions (requiring harder lock conditions) introduce more powerful mechanics. Creates risk/reward progression.

## Gems and Enchantments

### Gem Sockets
Found in weapon components (e.g., hilts with gem receptacles)

### Enchantment Examples
- **Rubies** (Medieval dimension): Lifesteal
- **Emeralds** (Swamp dimension): Poison (DoT)
- **Dense objects** (cheap fills): Reduce spread or improve recoil/refire time or target-tracking speed

### Trans-Dimensional Gem Dealer
**See**: [[Encounters]] for encounter requirements and details

**Function**:
- Exchange 3 gems for 1 standard gem of your choosing
- Inventory may be save-file-permanent
- Expanding options as you play more

## Special Boosts / Utility Items

### Environmental Modifiers
Become available at multiverse complexities reflecting real-world complexity (e.g., 37 disciplines to make fridge = available at 37+ dimensions)

**Examples**:
- **Refrigerator**: Set attack type to ice, slows enemies
- **Lightning Rod**: Charge electrical attacks
- **Capacitor**: Higher max capacity for lightning (max damage, forks)
- **Battery**: Hold more lightning charge (duration/damage?)

### Energy Weapons
Various energy weapons with power cells or charging mechanisms that can serve to charge things up.


## Gun Firing Cadence

### Musical Timing System
Guns fire on musical cadences to create rhythmic, thematic gunfire and avoid cacophony.

**Timing Categories**:
- **Fast**: Every 8th note
- **Medium**: Every 4th note  
- **Slow**: Every 1/2 note (half-measure)
- **Very Slow**: Every whole note

**Benefits**:
- Thematic gunfire sound
- Reasonable grouping of shots
- Avoids chaotic timing overlap
- Creates satisfying audio rhythm

**Upgrades**:
- Guns can be sped up into a more frequent timing category (rare upgrade)
- Maintains musical structure while increasing DPS

## Related Systems
- [[Core-Mechanics]] - Gun arrangement and synergy system
- [[Dimension-System]] - How altar system works across dimensions
- [[Enemies-and-Bosses]] - Boss weapon drops and configurations
- [[Dimensions-Catalog]] - Dimension-specific weapon types
