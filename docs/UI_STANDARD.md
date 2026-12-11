# UI standard

Declare in the theme, read from the theme. No exemptions: dev scenes, debug overlays and the HUD all follow it (surfer exempted dev scenes and got bare Labels).

## Build a screen

1. Pick the base scene; inherit it (`New Inherited Scene`), never a bare `Control`/`Label`.
2. Put text only inside a `UiPanel`. Use a theme type variation for a look: `HeaderLabel` 22, `TitleLabel` 32, `SmallLabel` 14, `DimLabel`, `AccentLabel`, `WarningLabel`, `DangerLabel`, `DevLabel` (mono). Body is 16; 14 is the minimum.
3. No `theme_override_*`, `add_theme_*_override`, `font_size =` or `Color(...)` on UI text. Spacing (margins, separations) comes from the theme too.
4. Outside a Control tree (Label3D, materials): `UiColors.role()`/`.accent()`, the toolkit's `UiFonts.body()`/`.heading()` and `UiActiveTheme.get_active()` (sizes), or the `WorldLabel` node.
5. Raise an event of intent; UI never calls domain classes.

| Base scene | For |
|---|---|
| `scenes/ui/ui_panel.tscn` (`UiPanel`) | any backing panel; margins come from its stylebox |
| `scenes/ui/dev_readout.tscn` (`DevReadout`, set `.text`) | monospace dev/debug text on a dark panel |
| `scenes/ui/hud_readout.tscn` (`HudReadout`, set `.text`) | in-game HUD text |
| `scenes/ui/ui_overlay.tscn` | full-screen scrim + centered `OverlayPanel`; add content under `Center/Panel` |

## The theme

`tools/ui_palettes.gd` (colours, one place) -> `tools/gen_ui_theme.gd` (sizes, spacing, styleboxes, outline) -> `resources/themes/wb_dark.tres`, set as `gui/theme/custom`. Never hand-edit the `.tres`.

```bash
etk godot --headless --path . --script tools/gen_ui_theme.gd
```

Swap the palette: add an entry to `PALETTES`, regenerate, point `gui/theme/custom` at `wb_<id>.tres`. The guards below run over every generated theme. Fonts: Orbitron (body) and Audiowide (headings), both OFL, copied from surfer (`resources/fonts/*/OFL.txt`); dev text uses the system monospace.

## Guards (`tests/unit/`)

- `test_ui_theme_contrast.gd`: every text colour >= 4.5:1 (disabled 3:1) on every panel surface (judged over white) and on the clear colour and every scene's sky. A light sky or a pale text colour fails the build.
- `test_ui_theme_scan.gd`: no overrides or literal colours/sizes on UI text in `scenes/`, `scripts/`, `autoload/`; the allowlist in the test needs a reason per entry.
- `test_ui_text_in_panels.gd`: every text control in the dev and UI scenes and the raft sandbox has a `UiPanel` ancestor.

## Screens

None designed yet; the game's screens follow from [PLAN.md](PLAN.md). Pause and settings exist (restyled from the copy), and the HUD shows only FPS. Build shared widgets (meter, toast, labeled row, confirm dialog) when the first screen needs one.

**Settings, Controls tab** (the toolkit's `res://addons/edub_toolkit/ui/controls_tab.tscn`, instanced in `settings_panel.tscn`): one row per rebindable slot, built from the registered GUIDE contexts by the toolkit's `ControlsCatalog`, so a new action in the Gameplay or Swing scheme appears with no UI change. The game only supplies `WbInputContexts.controls_catalog()` (shown contexts, readable action names; add a name there when the derived one is poor), which `settings_panel.gd` hands to `ControlsTab.configure`. Section titles use `HeaderLabel` through the tab's `header_variation`. Rebinding itself (`InputBindings`, the three `InputRebind*` events) is the toolkit's; see its `docs/input_rebinding.md`. Stick, mouse-motion and wheel-axis slots are not listed.

## Promote to `edub-toolkit` later

Base default theme generator with a dark palette, `WbUiContrast` + the three guards as a template test, `UiPanel`/`DevReadout`/`UiOverlay`, `UiColors`/`WorldLabel`; so a new project is legible by default. Needs a `migration.md` entry there. Toolkit hand-drawn controls already read the theme (toolkit `CLAUDE.md`, "UI theming").

The toolkit already ships reduced `UiContrast` (no alpha compositing, one ratio), `UiFonts` (`body`, `heading`) and `UiActiveTheme` (honours a live root-theme swap); wrecking-ball uses those and keeps its richer contrast math as `WbUiContrast` (the guards judge translucent panels over the worst backdrop). Promoting that into the toolkit's `UiContrast` is the way to drop the `Wb` copy.

---
**Signature**: O2 L1
