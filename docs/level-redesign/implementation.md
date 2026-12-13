# Implemented campaign

The new layouts replace all four playable scene files. Movement, health drain,
weapon ownership, carrier thresholds, swap windows, and nine-second recovery
retain their existing tuning.

| Level | Bounds | Guards / gunners | Structure |
|---|---|---|---|
| The Wrong Side | 1920 × 1280 | 12 / 4 | Intake loop → office → dock → exit alley |
| Switchyard | 2240 × 1280 | 16 / 7 | Either key wing first → crossing → dispatch → departure |
| The Borrowed Exit | 2304 × 1536 | 20 / 10 | Checkpoint → security ring → vault → short return pocket |
| Demolition Court | 1536 × 1024 | Boss + existing reinforcements | Three offset islands with wide circulation |

The second and third maps were trimmed below the proposal's initial bounds
targets. Their final sizes avoid simply stretching the first level's geometry.
In level 3 the exit sits beside arrival, behind a sealed shell. Entering the
return pocket requires Gamma from the vault; its guards cannot be borrowed from
the starting area. The entire escape is walkable, with no mandatory living
host or rapid sequence of swaps.

Each scene owns named cover shapes and floor landmarks. The deterministic
[layout builder](../../tools/build_levels.py) lists all authored coordinates;
it regenerates normal Godot scenes, with no generation during play. If editing
the scenes manually, synchronize those edits into the builder before rerunning
it. Landmark paint follows scene metadata rather than an assumed quadrant grid.

The boss court uses matching physical and metadata bounds. Reinforcements now
select clear, connected positions inside the boundary and respect body spacing;
the hostile reinforcement limit excludes the player.

## Renderer previews

Overviews use the real Godot compatibility renderer with fog and HUD hidden
only for inspection. Normal gameplay keeps both. These captures show initial
placements before pursuit changes them.

### The Wrong Side

![The Wrong Side](implemented-level-1.png)

### Switchyard

![Switchyard](implemented-level-2.png)

### The Borrowed Exit

![The Borrowed Exit](implemented-level-3.png)

### Demolition Court

![Demolition Court](implemented-boss.png)

### Counter swap with normal gameplay presentation

![Ordinary-wall targeting in the office](implemented-swap.png)

## Verification

Passed the objective, new level-design, core combat, menu, art, boss, and retry
collision checks in Godot. The new topology check exercises both wing orders,
carrier deaths and walking completion, initial spacing, sealed progression,
ordinary-wall flanks and their walking alternatives, recovery, the short final
escape, and reinforcement clearance near court edges.

Brief live renderer checks exercised the counter swap, movement out of the
landing, the displaced occupant acquiring aggro, the full recovery interval
with passive health drain, and renewed activation. Short live encounters in
levels 2 and 3 exercised enemy movement, targeting, and possession. These are
smoke checks; sustained difficulty and encounter feel still need player feedback.

The old core test harness was updated to stop passive physics between exact
damage assertions and to expect level 3 to advance to the existing boss.
The engine still emits the same shutdown ObjectDB/resource warnings observed
before the redesign; they did not cause check failures.

Run the focused layout check with:

```sh
godot --headless --path . --script res://tests/level_design_test.gd
```
