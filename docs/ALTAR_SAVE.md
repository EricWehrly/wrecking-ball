# Altar preferences and save codec

Status 2026-11-05. Pure logic, codec, persistence wiring and a debug scene; no gameplay hookup. Design sources: [Weapons-System](design/Weapons-System.md) (altar), [Technical-Design](design/Technical-Design.md) (save system), [Dimension-System](design/Dimension-System.md).

## Try it

Open `scenes/dev/altar_debug.tscn` and run it (F6). Everything starts unlocked with every dimension in stock.

- Pick a gun body (top left), then a slot (left list). Its priority chain is the middle list.
- Add parts from the "unlocked, not in chain" list (double-click, Enter, "Add to end", "Add at #"). "Add 'leave empty'" puts a stop in the chain.
- Re-rank the selected chain entry: buttons +1/+10/+100 and -1/-10/-100, or **Alt+Up / Alt+Down** (+Shift = 10, +Ctrl = 100), "Set #" for a direct rank, Delete or "Remove". Ranks clamp to the chain ends.
- Untick a dimension to remove the parts it introduces from stock, and watch the right-hand panel fall back along the chain, with the reason for every skipped entry.
- Tick the conditional rules (right). "no explosive if silencer equipped" together with "no silencer if explosive equipped" shows the non-convergence note.
- "Lock to starter" locks everything outside `dim_origin`; locked parts cannot be added to a chain.
- Save / Load go through the toolkit persistence service under the document id `debug_altar` (the real save id is untouched). Save prints the byte size and a typeable password.

## Pieces

| Area | Files |
|---|---|
| Definitions | `scripts/altar/gun_component_def.gd`, `gun_body_def.gd`, `gun_slot_type.gd`, `gun_catalog.gd`; data in `resources/guns/placeholder_catalog.json` |
| Preferences | `component_preferences.gd` (chains, re-rank, rules, `resolve`), `preference_rule.gd`, `gun_configuration.gd`, `slot_resolution.gd` |
| Progress | `progress_model.gd` |
| Codec | `scripts/save/save_codec.gd` (frame, layers, hooks), `save_layout_v1.gd`, `save_value_codec.gd`, `save_bytes_writer.gd` / `save_bytes_reader.gd`, `save_checksum.gd`, `save_password.gd` |
| Persistence | `scripts/save/progress_store.gd` |
| Debug UI | `scripts/altar/altar_presenter.gd`, `altar_view_model.gd`, `events/*`, `debug/altar_debug_view.gd`, `scenes/dev/altar_debug.tscn` |

## Model decisions

- **Preferences are per body, per slot.** A body's slots are an ordered list (`rail_top`, `rail_under` are separate slots of type `rail`). Chains hold component ids; a part fits any slot of its type. Rank 1 is top priority.
- **Slot index is the persisted address.** Bodies may append slots, never reorder or insert.
- **Resolution** (`ComponentPreferences.resolve(available_ids)`): per slot, the first chain entry that is in stock and not blocked by a rule wins. `@empty` in a chain means "leave the slot empty" and stops the fallback. A chain that runs out yields the body's shipped default for that slot (always usable, ignores stock and rules), else empty. Every slot returns a `SlotResolution` (outcome, rank, skipped entries with reason); `GunConfiguration.explain()` renders them.
- **Conditional rules** are "if `when` is (not) equipped in another slot, forbid `forbid`", optionally limited to one slot. A reference is a tag (`silencer`) or a component id. Conditions can mention later slots, so the resolver iterates to a fixed point (max 8 passes). Contradictory rules do not converge; the result carries `converged = false`, a note, and is still deterministic.
- **Stock is the caller's input.** `GunCatalog.stock_for_dimensions` and `ProgressModel.available_stock` give "unlocked parts introduced by the active dimensions".
- **Any gun of that base type converts** by being resolved through that body's preferences; there is no per-gun state.
- **Boss weapons** (`GunBodyDef.is_boss_weapon`) have no altar preferences. `unlock_component(..., BOSS_WEAPON)` is a no-op. `save_boss_recipe` needs the boss defeated and every part already unlocked.
- **Progress model** holds unlocks, altar-enabled bodies (bringing a body to the altar), preferences, gems, boss defeat counts, boss recipes, and `dimension_state` as an opaque Dictionary.
- **Codes.** Components, bodies, gems, bosses and tags carry permanent integer codes in the catalog. Never renumber or reuse one. Unknown codes in a save are skipped on load, not fatal.

## Save format (version 1)

```
[version u8] [flags u8] [body ...] [crc32 LE, 4 bytes]
```

Layers, each recorded in `flags`: (1) varint body layout; (2) DEFLATE, only applied when smaller; (3) XOR obfuscation, off by default and explicitly not encryption. The checksum covers the transformed bytes. Body sections: unlocked-component bitset, altar-enabled body codes (delta), per-body chains and rules, gems, boss defeats, recipes, then the opaque dimension state as a self-describing value (null, bool, int, float, string, array, dictionary, bytes; other types are refused at encode).

Versioning: `decode` reads the version byte first. Newer than the build gives `VERSION_TOO_NEW` even if the checksum is bad. Older versions go through `SaveCodec.register_reader(version, callable)` (returns that layout's dictionary) and `register_migration(from_version, callable)` (lifts one version). No reader gives `VERSION_UNSUPPORTED`. Errors are returned in a `SaveDecodeResult`, never thrown. Decoding is bounds-checked: forged counts, overlong varints, deep nesting, oversized declared inflate size and trailing bytes are rejected.

### Sizes

Measured by `tests/unit/test_save_size.gd` (bytes of the frame; base64 is what goes into the JSON document; password is Crockford base32 with dashes excluded):

| Save | Frame (no deflate) | Frame (deflate if smaller) | base64 chars | password chars |
|---|---|---|---|---|
| Fresh | 14 | 14 | 20 | 27 |
| Placeholder catalog (31 parts, 4 bodies), everything unlocked, every chain complete, all gem types, all bosses, small dimension state | 256 | 214 | 288 | 411 |
| 200 parts, 8 bodies x 6 slots, chains 40% filled | 775 | 663 | 884 | 1273 |
| 200 parts, 8 bodies x 6 slots, every chain complete (worst case) | 1495 | 1308 | 1744 | 2511 |

Chains dominate (one byte per entry while codes stay under 128, two after). Random-order chains compress poorly (about 12%). The CRC costs 4 bytes; a 2-byte check would save 2 bytes per save and miss about 1 in 65,000 accidental corruptions.

## Persistence finding

The toolkit stores each document as a JSON envelope (`PersistEnvelope`, `LocalFileBackend`: `<root>/profiles/<id>/<doc_type>/<doc_id>.json`); payloads go through JSON, so there is no binary blob type. `SettingDef`/`SettingsStore` hold scalar player preferences (toggle, number, integer, choice, text) as overrides in one machine-wide `settings` document; progress is neither scalar nor a preference, so it does not belong there.

What I did instead (no custom writer): `ProgressStore` registers a `DocumentType` `bog_progress` (PROFILE-owned, schema 1, sync NEVER) and saves `{"blob": "<base64 of the codec bytes>"}` with `PersistenceService.save_document`. That keeps the toolkit's atomic write, corrupt-file quarantine, backups, migration plumbing and the newer-build overwrite prompt. Costs: base64 adds a third, and the envelope adds roughly 250 bytes of JSON metadata, so the "minimal file size" goal is met by the codec but not by the on-disk file. Two version numbers coexist: the document's `schema_version` (stays 1) and the codec's version byte (owns layout changes). If a real minimal file is wanted, the toolkit would need a binary-capable backend/encoding (the envelope already reserves an `encoding` field); that is a toolkit change, not done here.

Headless and `--persist-memory` runs use `MemoryBackend`, so tests and tooling never touch real data.

## Questions for you

1. **Stock definition.** I assumed stock = parts introduced by the dimensions active in the run, intersected with permanent unlocks. Should an unlocked part be usable at the altar regardless of the dimensions currently active ("restore familiar arsenal easily")?
2. **Exhausted chain.** I fall back to the body's shipped default part, ignoring stock and rules. The alternative is an empty slot. Which should a gun get when none of your preferences exist in this run?
3. **Rule vocabulary.** Rules are tag/id based and negative-only ("no X if Y equipped / not equipped"). Do you want positive rules ("prefer X if Y"), numeric conditions (weight, slot count) or slot-scoped conditions? Contradictory rules are allowed and flagged, not rejected at edit time; should the altar refuse them?
4. **Password-style saves.** A fully customized save is 400 to 2,500 password characters, far from a Mega Man X password. Options: accept a copy/paste code, cap chain length (chains stop mattering after a handful of entries, which would cut the dominant cost), or keep the password for progress only and chains in the file.
5. **Is a file this small worth a binary on-disk format?** See the persistence finding; the toolkit path costs about 1.6x plus envelope.
6. **Chain content.** Should chains be allowed to hold parts not yet unlocked (aspirational rank), or only unlocked ones as now?
7. **Dimension progress snapshots.** The dimension design saves on every new dimension and allows reloading to any retained dimension. This model holds one opaque dimension state; chronological snapshots need either several saves or a list inside the opaque part. Not designed here.
8. **Catalog authoring.** Permanent integer codes are a burden for content authors; `GunCatalog.problems()` catches duplicates and wrong slot types, but there is no tooling to allocate codes.

## Lessons (to move into `.github/lessons-learned.md` by whoever owns it)

- A class enum named `Error` shadows Godot's global `Error` and breaks every use as a parameter type; name such enums `Code`/`Failure`.
- `StringName` `<` is not alphabetical, so `Array.sort()` on ids gives an unstable-looking order; sort with a `String` comparison.
- `PackedByteArray.decompress` on bad input raises an engine error (GUT sees it); validate the declared size first and, in tests, use `assert_engine_error`.
- A fresh worktree needs `git submodule update --init` and the toolkit's `link-addons.sh` before `etk` works; the baseline project prints parse errors during import and in the test footer (`ball.gd` resolution, `ProfileRamp`, `ClimbBoostPickup`) that are not from this work, and `etk test --full` still exits 0.
- The Bash tool rejected multi-line heredocs containing apostrophes in this environment; the Write tool is the reliable way to create files.

---
**Signature**: L1
