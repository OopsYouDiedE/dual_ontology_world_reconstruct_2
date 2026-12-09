# framework/input

Global input & window-focus guards shared across all levels.

- `WindowFocusMouseGuard.gd`: Autoload that releases `MOUSE_MODE_CAPTURED` / `CONFINED` back to `MOUSE_MODE_VISIBLE` whenever the Godot window loses OS focus.
