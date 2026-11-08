# Ball O' Guns - Game Design Document

**Version**: 0.1 (Working Draft)  
**Last Updated**: November 16, 2025  
**Document Status**: Living Document - In Active Development

---

## Table of Contents

1. [Executive Summary](#executive-summary)
2. [Core Concept](#core-concept)
3. [Player Experience](#player-experience)
4. [Game Systems](#game-systems)
5. [Content & Examples](#content--examples)
6. [Technical & Development](#technical--development)

---

## Executive Summary

### High Concept
**Vampire Survivors meets Katamari Damacy in a dimension-hopping marble run skate park**

You are a sentient magnetic field that rolls like a ball, collecting guns and growing larger as you dimension-hop through increasingly complex realities. Each dimension unlocks new abilities and mechanics while maintaining additive complexity.

### Target Audience
- Fans of bullet heaven/auto-battler games (Vampire Survivors, Brotato)
- Players who enjoy buildcraft and theorycrafting
- Katamari Damacy enthusiasts
- Roguelike/roguelite players who appreciate meta-progression

### Key Differentiators
1. **Physical player form**: You ARE the magnetic ball - no separate character
2. **Spatial buildcraft**: Gun arrangement on sphere matters for synergies
3. **Ability-driven progression**: Dimensions unlock gameplay verbs, not just stats
4. **Discovery-based unlocks**: Lock conditions are puzzles to solve
5. **Additive complexity**: Layer dimensions instead of replacing them

### Platform & Scope
- **Initial Target**: PC (Steam)
- **Engine**: Godot 4.7 (decided 2026-11-04)
- **Team Size**: TBD
- **Development Timeline**: TBD

---

## Core Concept

**See**: [[Core-Concept]] for detailed information

### Player Identity
You're a **sentient magnetic field** manifesting as a rolling ball that:
- Picks up and holds guns together magnetically
- Grows by collecting more guns
- Balances size (surface area) vs. density (compactness)
- Rolls through marble run skate park environments

### Core Loop
```
Roll & Collect → Arrange Guns → Fight Enemies → Defeat Bosses 
     ↓                                                ↑
     ←────── Unlock New Dimension ←──────────────────┘
     ↓
New Abilities & Mechanics → Enhanced Buildcraft
```

### Unique Selling Points
1. **You don't control weapons - you ARE the magnetic force holding them**
2. **Gun placement matters** - adjacency creates synergies
3. **Marble physics** - momentum and density affect gameplay
4. **Dimension layering** - additive complexity, not replacement
5. **Lock discovery** - puzzle-like progression system

---

## Player Experience

### Core Gameplay Fantasy
**"I'm a chaotic ball of guns rolling through impossible dimensions, discovering powerful synergies and unlocking reality-bending abilities"**

### Moment-to-Moment Gameplay
- **Roll** through mathematically-generated skate park terrain
- **Collect** guns automatically as you touch them
- **Grow** larger or denser based on collection strategy
- **Fight** enemies passively (guns fire automatically based on arrangement)
- **React** using dimension-unlocked abilities (dash, jump, slam)

### Short-Term Goals (Per Run)
- Defeat bosses to unlock new dimensions
- Discover lock conditions for specific dimensions
- Experiment with gun arrangements and synergies
- Master new abilities unlocked by dimensions

### Long-Term Goals (Meta Progression)
- Unlock component library for altar customization
- Discover all dimension lock conditions
- Map dimensional navigation paths
- Collect boss weapons and recipes
- Master risk/reward lock choices

### Emotional Beats
- **Discovery**: Finding new lock conditions and dimensions
- **Mastery**: Learning ability combos and gun synergies
- **Power**: Growing from small ball to massive gun sphere
- **Strategy**: Choosing lock paths and build directions
- **Surprise**: Unexpected dimension combinations and emergent gameplay

---

## Game Systems

**Detailed system documentation in dedicated files:**

### Player Systems
- **[[Core-Mechanics]]** - Movement, damage, gun arrangement, dimension-unlocked abilities
- **[[Weapons-System]]** - Gun components, altar customization, gems and enchantments

### Progression Systems  
- **[[Dimension-System]]** - Lock system, intensity scaling, navigation, erosion mechanics
- **[[Encounters]]** - NPCs, special entities, and unlock requirements

### Combat & Environment
- **[[Enemies-and-Bosses]]** - Attack progression, boss mechanics, additive spawning
- **[[Level-Design]]** - Mathematical marble run construction, dimension layering

### Content Reference
- **[[Dimensions-Catalog]]** - Complete dimension list with mechanics and themes

---

## Content & Examples

**See**: [[Content-Examples]] for detailed dimension design examples and patterns

### Design Pillars for Dimensions
1. **Ability Focus**: Each major dimension introduces a new player verb
2. **Mechanical Depth**: Abilities enable mechanics and require mastery
3. **Visual Distinction**: Clear aesthetic identity per dimension
4. **Difficulty Options**: Standard and challenging lock paths
5. **Discovery Rewards**: Complex locks lead to powerful mechanics

### Content Creation Philosophy
- Start with ability unlock (what new verb does player learn?)
- Design mechanics around that ability (what can you do with it?)
- Create challenges requiring the ability (how must you use it?)
- Establish lock conditions matching difficulty tier
- Theme aesthetic and weapons to dimension identity

---

## Technical & Development

### Technical Design
**See**: [[Technical-Design]] for complete architecture and implementation details

**Key Technical Challenges**:
- Additive dimension system (layering without performance loss)
- Gun arrangement physics (magnetic connections, sphere topology)
- Procedural level generation (mathematical curves)
- Save system (minimal file size, complex state)

### Development Roadmap
**See**: [[Development-Roadmap]] for complete phase breakdown, timelines, and milestones

**Phase Overview**:
1. **Core Prototype** - Marble physics and gun collection feel
2. **System Implementation** - Progression systems and abilities
3. **Content Creation** - Initial dimension set and bosses
4. **Polish & Balance** - Tuning and refinement
5. **Launch Preparation** - Additional content and marketing

---

## Appendices

### Documentation Index
- [[README]] - Project overview and entry point
- [[Core-Concept]] - High-level game identity
- [[Core-Mechanics]] - Player mechanics and controls
- [[Dimension-System]] - Progression and dimension mechanics
- [[Weapons-System]] - Gun customization and mechanics
- [[Enemies-and-Bosses]] - Combat design
- [[Level-Design]] - Environment construction
- [[Dimensions-Catalog]] - Dimension content reference
- [[Design-and-Development]] - Technical notes and tools
- [[Rambling-Archive]] - Original design notes

### Design Philosophy
1. **Abilities over stats**: Progression through new gameplay verbs
2. **Discovery over grind**: Puzzle-like lock conditions
3. **Buildcraft matters**: Spatial gun arrangement creates depth
4. **Difficulty is gated**: Boss encounters guard progression
5. **Additive, not replacement**: Layer complexity through dimensions

### Open Questions & Design Debates
_(To be maintained as development progresses)_

- Which dimension is lost on death? (most recent, random, player choice?)
- How many dimensions before difficulty becomes overwhelming?
- Balance between gun quantity and performance
- Optimal scale progression (1.2x per dimension?)
- Conditional preference logic complexity limits

---

**Document Maintenance**: This GDD should be updated as design decisions are finalized and systems are implemented. Major changes should be noted in version history.

**Next Steps**: Review and refine Phase 1 prototype scope, select engine and tools, establish development timeline.
