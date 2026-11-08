class_name UiPanel
extends PanelContainer
## Base of every backing panel. A text control that is not inside a UiPanel has no guaranteed
## background, which `tests/unit/test_ui_text_in_panels.gd` rejects. Style comes from the theme
## (`theme_type_variation`), margins from the panel's stylebox: put children straight in.
