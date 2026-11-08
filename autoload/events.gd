extends Node
## Global event bus for application-wide events
## Provides a central hub for decoupled communication between systems

# Graphics & Rendering
signal ball_shadow_toggled(enabled: bool)
signal environment_shadow_toggled(enabled: bool)

# UI & Debug
signal forward_indicator_toggled(enabled: bool)
signal labels_toggled(enabled: bool)

# Game State
# (Add game-level events here as needed)
