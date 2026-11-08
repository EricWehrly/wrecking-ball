# Gun models

Three low-poly guns (pistol, rifle, cannon) authored in Blender and shown by `Gun` in place of the greybox box. Guns stay
visual only: no collision, nothing here changes attach, hold, bond or combat behaviour.

## Files

| What | Where |
|---|---|
| Generator (Blender, one script for all three) | `tools/blender/gen_guns.py` |
| Exported models (committed) | `assets/guns/pistol.glb`, `rifle.glb`, `cannon.glb` |
| Type to model mapping | `GunSpec.model` (a `PackedScene`), set in `resources/combat/gun_*.tres` |
| One shared material | `resources/guns/gun_material.tres` using `shaders/gun_flat.gdshader` |
| Tests | `tests/unit/test_gun_models.gd` |

Regenerate from the project root (native Blender 5.0.1 ran here; the toolkit's docker route is `blender.sh gen_guns.py`):

```bash
"C:/Program Files/Blender Foundation/Blender 5.0/blender.exe" --background --python tools/blender/gen_guns.py
```

The script exports straight to `assets/guns/`, re-imports each file and exits non-zero on a triangle-budget, node-name,
barrel-direction or vertex-colour failure. Following the toolkit's rule (`running.md`), the generator and the `.glb` are
both committed: the file at the real path gives a real diff on every regenerate. Godot only re-imports a changed `.glb`
in an editor pass (`etk godot --headless --editor --import --quit`), so run that before trusting tests.

## Conventions

- **Authoring:** barrel along Blender `+Y`, which lands on Godot `-Z`. Origin is the centre of the rear face (the mount).
  Two nodes per file: `Body` (the mesh) and `Muzzle` (an empty at the barrel tip).
- **In the game:** a gun's own `+Y` is outward (the socket normal; the greybox box's short axis). `Gun` instances the model
  as `Model`, turned so the barrel runs along `+Y` and moved down half the spec's `size.y` so the rear sits on the ball.
  `Gun.muzzle_position()` is where `GunPresentation` puts the flash and starts the tracer; a gun with no model keeps the
  old `(0, 0.12, 0)`.
- **Palette:** one vertex colour per part (steel, dark, and one accent per gun: amber pistol, lime rifle, orange cannon).
  The Godot material is the only material; the glb's own is ignored.
- **Wear:** `GunPresentation.show_bond_ratio` sets the instance uniform `wear` (0 fresh, 1 about to break) through
  `Gun.set_wear`. The shader mixes the palette toward red, so a worn gun keeps its shape and colour cues.
- **Budget:** under 300 triangles each (76 / 132 / 108 as exported). The test fails above 300.

## Rendering cost and the MultiMesh path

Not measured, and not built. Today a model gun is one `MeshInstance3D` (one draw call) sharing one material, so 200 guns are
about 200 draws plus their nodes. The structure is chosen so a `MultiMeshInstance3D` per gun type can replace the nodes
later without touching combat:

- The batching key is `GunSpec.model`: every gun of a type has the same mesh and the same material.
- Per-gun state is only transform and `wear`. `wear` is an instance uniform today and becomes `INSTANCE_CUSTOM.x` in the
  same shader with a `MultiMesh` that uses custom data.
- `Gun` keeps `muzzle_position()` and the mount transform as data, so presentation and tracers do not depend on the mesh
  node existing. A batcher would own the meshes, and `Gun` would stay a logical node (state, spec, socket) with no
  `MeshInstance3D`.
- `GunRig` already positions every gun from its socket in one pass (`_sync_physical`); a batcher reads those transforms.

Measure first on a real GPU with the 200-gun first-fight scene before building it (see `docs/GUN_SPIKE.md`).

## Judgment calls (open)

Colours, silhouettes, and how far the longer guns stand off the ball (the rifle is 0.31 m long, past the ball's
`radius + 0.05` rolling sphere) are first guesses for a human to judge.
