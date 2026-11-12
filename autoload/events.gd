extends Node
## Global event bus for application-wide events
## Provides a central hub for decoupled communication between systems

# Graphics & Rendering
signal environment_shadow_toggled(enabled: bool)

# UI & Debug
signal labels_toggled(enabled: bool)

# Game State
# (Add game-level events here as needed)
