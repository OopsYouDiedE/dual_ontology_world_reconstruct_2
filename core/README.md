# core/ · Pure C# domain logic

- Holds engine-independent .NET 8 libraries with their own csproj and unit tests (`core/.gdignore` keeps Godot out).
- Module: `rogue_topology/` (seeded room-topology solver, tests in `rogue_topology/tests/`).
- Not here: Godot scripts or scenes; the game reaches this code only through the C# bridge in `app/`.
