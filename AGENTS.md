# Agent Instructions: Tombo-Warrior (2D Raycaster 3D)
*See [CODEX.md](file:///c:/Code/Tombo-Warrior/CODEX.md) for full architecture and game programming standards.*

## Quick Rules for Codex & AI Agents
1. **Engine**: Godot 4.7+ Mono / GDScript 2.0.
2. **Typing**: Strict static typing on all variables, parameters, and return types (`func foo(bar: float) -> void:`).
3. **Raycaster**: Keep rendering allocation-free in `_draw()` and use perpendicular wall distance to eliminate fisheye distortion.
4. **Validation**: Validate changes with headless Godot CLI before finishing tasks.
