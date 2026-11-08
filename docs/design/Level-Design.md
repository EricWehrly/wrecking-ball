# Level Design

## Core Concept
Marble run skate park with interweaving layers built from mathematical expressions of curves, angles, spirals, and waveforms.

## Mathematical Construction

### Expression-Based Geometry
- Build levels from mathematical curves (like CS:GO skate levels)
- More sophisticated than typical skate levels - true skate park with interweaving layers
- "Skate" lines made of mathematically expressed:
  - Angles
  - Curves
  - Spirals
  - Waveforms

### Physical Elements
Translate mathematical expressions into physical structures:
- **Skate bowls**: Accommodate variably-sized marble (player)
- **Half-pipes**: Scale with player size
- **Marble rails**: Different from board rails, suitable for ball movement
- **Roads/paths**: General traversal routes

**Note**: Avoid grind rails (board-game specific, not suitable for ball movement)

## Dimension-Based Layering

### Additive Environment System
Each dimension adds environmental components based on what other dimensions have already populated.

### Layer Priority Examples
- **First dimension visited**: Half-pipes or bowls (0th dimension is null prep room like Hades training area)
- **Early dimensions**: General roads/paths must come first
- **Later dimensions**: Rails, larger obstacles, specialized structures

### Scaling with Complexity
- Each dimension adds larger obstacle types
- Environment grows bigger to accommodate growing ball (Katamari-style)
- "Infinite" composition because dimensions include environmental building blocks

## Composition Philosophy

### Voxel Surface Concept
Like tracing surface area of voxel shape, one cube's surface at a time. Could visualize map this way.

### Interweaving Design
Multiple layers of skate lines should interweave, creating:
- Multiple path options
- Vertical complexity
- Jump opportunities
- Speed variation zones

## Environmental Features by Dimension

### Dimension-Specific Additions
Each dimension adds:
1. New obstacle type(s)
2. Aesthetic theming (see [[Dimensions-Catalog]])
3. Size increase for accommodating player growth
4. Complexity appropriate to dimension count

### Transition Elements
- **Doors**: Break before opponents appear (good 0th → 1st dimension transition)
- **Combat zones**: Areas optimized for enemy encounters
- **Verticality**: Gaps and jumps increase with dimensions
- **Antagonism separation**: Non-combat areas possible (Norman Rockwell dimension)

## Related Systems
- [[Core-Mechanics]] - Marble physics and movement
- [[Dimension-System]] - How layers add environmental features
- [[Dimensions-Catalog]] - Aesthetic and structural themes per dimension
