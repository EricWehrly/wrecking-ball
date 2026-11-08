# Development Roadmap

**Status**: Draft - Timeline TBD  
**Last Updated**: November 16, 2025

---

## Development Phases

### Phase 1: Core Prototype
**Goal**: Prove core marble physics and gun collection feel

**Deliverables**:
- [ ] Basic marble rolling physics (momentum, friction, slopes)
- [ ] Gun pickup and magnetic attachment
- [ ] Size vs. density mechanics (visual and physics impact)
- [ ] Simple enemy spawning (1-2 types)
- [ ] Test dimension with basic terrain
- [ ] Gun firing (automatic based on orientation)

**Success Criteria**:
- Marble physics feel satisfying and controllable
- Gun collection creates visible growth
- Size/density trade-off is meaningful
- Core loop is engaging for 5-10 minutes

**Timeline**: TBD  
**Dependencies**: Engine selection

---

### Phase 2: System Implementation
**Goal**: Implement core progression systems

**Deliverables**:
- [ ] Dimension system foundation (additive layering)
- [ ] Lock condition framework (evaluation and tracking)
- [ ] Altar customization system (UI and persistence)
- [ ] Build menu UI (3D gun manipulation)
- [ ] Ability unlock system (dash, jump, slam)
- [ ] Save/load system (dimensional state)
- [ ] Boss encounter framework

**Success Criteria**:
- Can unlock and layer 2-3 dimensions
- Altar preferences save and apply correctly
- Build menu allows intuitive gun rearrangement
- At least one ability feels impactful
- Save system preserves progress

**Timeline**: TBD  
**Dependencies**: Phase 1 completion

---

### Phase 3: Content Creation
**Goal**: Create initial dimension set

**Deliverables**:
- [ ] 5-7 fully realized dimensions (see [[Content-Examples]])
- [ ] Boss encounters with unique mechanics (1 per dimension)
- [ ] Boss weapon drops
- [ ] Lock conditions and puzzles
- [ ] Enemy attack type progression (melee → gunpowder)
- [ ] Dennis (NPC guide) implementation
- [ ] Gem system and dealer encounter

**Success Criteria**:
- Each dimension feels distinct (mechanics and aesthetic)
- Lock conditions encourage exploration
- Boss fights are challenging and fair
- Attack progression creates clear difficulty curve
- Dennis provides useful guidance

**Timeline**: TBD  
**Dependencies**: Phase 2 completion

---

### Phase 4: Polish & Balance
**Goal**: Refine gameplay feel and progression

**Deliverables**:
- [ ] Ability balance and feel tuning
- [ ] Lock difficulty tuning (standard vs. challenging)
- [ ] Synergy system depth (meaningful adjacency effects)
- [ ] Visual polish (VFX, UI, animations)
- [ ] Audio implementation (SFX, music)
- [ ] Playtesting and iteration
- [ ] Performance optimization

**Success Criteria**:
- Abilities feel responsive and powerful
- Lock discovery is satisfying
- Synergies create build diversity
- Game runs at target framerate
- Audio enhances experience

**Timeline**: TBD  
**Dependencies**: Phase 3 completion

---

### Phase 5: Launch Preparation
**Goal**: Ready for early access or release

**Deliverables**:
- [ ] Additional dimensions (expand to 10-15)
- [ ] Meta-progression features (permanent unlocks)
- [ ] Tutorial and onboarding (first 10 minutes)
- [ ] Performance optimization (target platforms)
- [ ] Marketing materials (trailer, screenshots, Steam page)
- [ ] Community features (leaderboards, sharing builds)
- [ ] Bug fixing and stability

**Success Criteria**:
- Content sufficient for 10+ hours of gameplay
- New player onboarding is clear
- Performance meets targets on min spec
- Marketing materials generate interest
- Critical bugs eliminated

**Timeline**: TBD  
**Dependencies**: Phase 4 completion

---

## Milestone Tracking

### Current Phase
**Phase**: Pre-Phase 1 (Planning)  
**Status**: Documentation and design

### Completed Milestones
- [x] Core concept documentation
- [x] System design documentation
- [x] Initial dimension catalog
- [x] Game design document

### Next Milestones
- [ ] Engine selection
- [ ] Team formation (if applicable)
- [ ] Timeline establishment
- [ ] Phase 1 scope refinement

---

## Risk Management

### Technical Risks
- **Gun physics complexity**: Magnetic sphere with hundreds of objects
  - Mitigation: Early prototype, performance testing
- **Dimension layering**: Performance degradation with additive content
  - Mitigation: LOD system, content streaming
- **Save system**: Encoding complex dimensional state
  - Mitigation: Design simple state representation early

### Design Risks
- **Ability progression**: May not be satisfying enough
  - Mitigation: Early playtesting, iteration budget
- **Lock discovery**: May be too obscure or frustrating
  - Mitigation: Hint system, Dennis guidance
- **Complexity ceiling**: Too many dimensions = overwhelming
  - Mitigation: Playtesting, difficulty curve balancing

### Scope Risks
- **Content creation burden**: Many dimensions with unique assets
  - Mitigation: Reuse systems (e.g., castle aesthetic), procedural elements
- **Feature creep**: Adding systems without completing core
  - Mitigation: Strict phase gates, MVP mindset

---

## Resource Planning

### Team Composition (TBD)
- Game Designer: ?
- Programmer(s): ?
- Artist(s): ?
- Audio Designer: ?
- QA/Playtesting: ?

### Tool Requirements
- Engine: Godot 4.7
- 3D Modeling: TBD
- Audio: TBD
- Version Control: Git (confirmed)

### Budget Considerations
- Engine licensing: ?
- Asset purchases: ?
- Audio licensing: ?
- Marketing: ?

---

## Related Documents
- [[Game-Design-Document]] - Overall design vision
- [[Technical-Design]] - Technical implementation details
- [[Content-Examples]] - Dimension design examples
