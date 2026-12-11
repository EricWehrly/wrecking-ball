# Migration log

Changes to wrecking-ball that a branch or worktree started earlier has to adapt to. Newest first.

| Date | What changed | How a branch adapts |
|------|--------------|---------------------|
| 2026-12-11 | Rebinding moved to the toolkit (pin bumped past toolkit `31f3d45`). Deleted from `scripts/input/`: `input_bindings`, `input_binding_codec`, `input_contexts`, `input_context_registered`, `input_rebind_requested`, `input_rebind_restore_requested`, `input_rebind_reset_all_requested`, `input_action_factory`, `controls_catalog`; and `scripts/ui/controls_tab.gd`, `scenes/ui/controls_tab.tscn`. The same `class_name`s now come from `addons/edub_toolkit/input/` and `ui/controls_tab`. `ControlsCatalog` is an instance; its game lists live in `WbInputContexts.controls_catalog()`. `tests/unit/test_input_bindings.gd` and `test_controls_tab.gd` are gone (toolkit coverage); `test_wb_controls.gd` keeps the game checks. | Merge main, then drop any of your own copies of the deleted files (duplicate `class_name`s do not parse). `ControlsCatalog.ACTION_NAMES` / `SHOWN_CONTEXTS` / `rows()` become `WbInputContexts.controls_catalog().rows()`. Point any scene at `res://addons/edub_toolkit/ui/controls_tab.tscn` and call `configure(WbInputContexts.controls_catalog())`. Look up row buttons with `ControlsTab.binding_button_name(...)`. |
