# Ball O' Guns - Technical Design

## Architecture Overview

### Key Technical Challenges
1. **Additive dimension system**: Layering content without performance degradation
2. **Gun arrangement physics**: Magnetic connections and sphere topology
3. **Procedural level generation**: Mathematical curve-based terrain
4. **Save system**: Dimensional state persistence with minimal file size
5. **Visual style mixing**: Components rendered in dimension-specific styles

### Performance Considerations
- Katamari-style scaling (environments grow with player)
- Additive enemy spawning (multiple dimension enemies active)
- Gun quantity management (potentially hundreds on sphere)
- Particle effects for abilities and weapons

### Data Architecture
- Dimensional state machine
- Lock condition evaluation system
- Component unlock and preference database
- Gun synergy lookup tables

---

## Engine & Tools

### Engine Selection
**Status**: Decided 2026-11-04: Godot 4.7 on edub-toolkit (Jolt physics). The list below is the original comparison.

**Considerations**:
- Unity: Familiar, good asset ecosystem, C# scripting
- Unreal: Superior graphics, Blueprint visual scripting
- Godot: Open source, lightweight, GDScript
- Custom: Maximum control but high development cost

### Development Tools
- Version control: Git
- Project management: TBD
- Art pipeline: TBD
- Audio tools: TBD

---

## System Implementations

### Dimension System
**Core Requirements**:
- Additive layering without full scene replacement
- Lock condition evaluation framework
- Dimensional state persistence
- Erosion mechanics (connection decay over time)

**Technical Approach**: TBD

### Physics System
**Core Requirements**:
- Marble rolling physics with momentum
- Size vs. density affecting movement
- Gun magnetic attachment and breakage
- Impact damage calculations

**Technical Approach**: TBD

### Gun Management
**Core Requirements**:
- Dynamic gun attachment to sphere surface
- Synergy calculation between adjacent guns
- Visual representation of connections
- Build menu 3D manipulation

**Technical Approach**: TBD

---

## Performance Targets

### Frame Rate
- Target: 60 FPS consistent
- Minimum acceptable: 30 FPS

### Gun Count
- Expected average: 50-100 guns on sphere
- Maximum supported: 200+ guns

### Dimension Complexity
- Target support: 10+ simultaneous dimension layers
- Content streaming strategy: TBD

---

## Save System

### What to Save
- Unlocked dimensions and their states
- Component unlocks (permanent)
- Altar preferences per gun type (permanent)
- Current run state (dimensional complexity, gun configuration)
- Boss defeat records
- Lock elimination history

### Save Format
- Goal: Minimal file size (encoding/encryption like Mega Man X)
- Compression strategy: TBD
- Cloud save support: TBD

---

## Related Documents
- [[Game-Design-Document]] - High-level game design
- [[Core-Mechanics]] - Mechanical requirements
- [[Dimension-System]] - System design for dimensions
