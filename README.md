# NPC / Borrowed Bodies

## v0 prototype — Windows export

The first Windows x86_64 prototype export is configured in
`export_presets.cfg` using the **Windows Desktop** preset. The game package
is embedded in the executable. Launch `exports/NPC — Borrowed Bodies.exe`;
the adjacent `.console.exe` launcher is available for diagnostic output.
Generated builds in `exports/` are local artifacts and are excluded from Git.
Windows gameplay validation must be performed on Windows.

To rebuild with the matching Godot export templates installed:

```sh
godot --headless --path . --export-release "Windows Desktop" "exports/NPC — Borrowed Bodies.exe"
```

Godot 4 prototype with three handcrafted levels. Open `project.godot` and press
F5 to launch the start menu. F6 on the arena scene runs combat directly for development.
Uses procedural placeholder shapes; no asset downloads
or plugins are required.

## Controls

- WASD / arrows: move; mouse: aim.
- Left mouse / Space: attack with the body's fists or gun (hold to repeat).
- Right mouse / E: swap to the eligible body closest to the mouse cursor.
- Mouse wheel: cycle eligible bodies; the chosen body stays selected even
  when the mouse moves. Right mouse / E confirms that selection.
- Q: self-damage and emergency escape.
- Escape: pause / resume; return from the controls screen to its menu.
- R: restart the run from level 1, including during play.
- L: toggle enemy movement freeze (enemies can still attack).
- K: toggle enemy attacks (cancels pending punches; enemies can still move).

The two dev toggles are independent, leave player controls active, and reset
on restart. Keybindings and swap instructions live under **Show Controls** in
the start and pause menus; gameplay has no persistent status text.

Both menus offer **Start Game** and **Show Controls**. The pause menu also offers
**Resume**; Start Game begins a fresh run. Pausing freezes combat, swap/fatal
countdowns, slow-motion transitions, and the level-clear timer. Resume preserves
the current body, window, and selected target. The bottom-right version label
comes from `application/config/version` in `project.godot` (currently 0.1.0).

The start menu is silent. Gameplay starts the music; pausing keeps the same
track running at normal pitch through a 550 Hz high-pass filter and 5.5 kHz
low-pass filter for a thin old-stereo sound. Resuming bypasses both filters
and restores the existing swap slow-motion pitch behavior.

White bodies are healthy enemies, orange bodies are tainted, and the mint
double-ring body is the player. Enemy arcs telegraph punches. During a swap
window, eligible bodies have mint rings and the selected target has a white ring.

## Current rules and tuning

Punches damage enemies directly. Enemy hits on the player open a 1.1-second
window to swap with a tainted enemy within 230 pixels.
Full-health enemies, both melee and gunners, are eligible during any open
swap window, entering player control at 50% maximum health. Tainted bodies
keep their existing health. Range and window requirements still apply.
Swaps ignore walls; punches do not. Each window allows one exchange of occupants. Bodies retain
their position, health, and fatal countdown.

With eligible targets in an open swap window, the simulation slows to 25%
speed to give time to choose. Target selection ignores walls and cycles in
stable scene order, wrapping in either direction. Ineligible targets are
skipped. If a selected target dies or leaves range, targeting falls back to
the mouse. Normal speed returns on swap, expiry, no eligible targets, death,
room clear, or scene exit/restart. Swap and fatal timers both use simulation
time (a 1.1-second window lasts 4.4 real seconds at 25% speed).

A large white pause symbol appears in the top-right corner during swap slow motion.
It fades out and in twice on activation (0.7 real seconds), then stays solid.
At 50% of the swap window elapsed, it pulses every 0.9 real seconds; at 75%,
the period shortens to 0.4 seconds. Pulses use smooth opacity fades. The symbol
hides when swapping, expiry, or loss of eligible targets ends swap mode.

Q subtracts 4 HP per press and opens a 3-second swap window with 430-pixel range.
Nonlethal self-damage does not force the body to die. Self-damage is blocked
while any swap window is open, including windows triggered by enemy hits.
After a window closes, Q can subtract another 4 HP to open a new one. Full-health bodies
are eligible during this emergency window, entering player control at 50% HP.
Tainted targets keep their existing health. Enemy hits cannot downgrade this
window. If Q reduces health to zero, a 3-second fatal countdown gives the player
one last escape window. Repeating Q cannot reset that countdown.

A lethal enemy hit grants the ordinary last-chance window before player death.
If the player escapes a zero-health body, it dies immediately. If an enemy
inherits a body with an active self-damage countdown, it dies when that countdown
expires. Clear all hostile occupants to win; the player-controlled body survives.

The 4-HP self-damage cost and lethal-hit grace are prototype tuning choices.
Damage cost, timing, range, movement speeds, and punch values are exported in the inspector.
There is no procedural generation or parry yet.

## Guns

The player starts unarmed. Two enemies have guns (visible barrels); swapping
into one gives the player that body's gun, and swapping out leaves it behind.
The barrel identifies a gun-equipped body. Guns have unlimited ammunition for this
prototype and fire moving bullets at 650 pixels per simulation second, with 500-pixel range and
25 damage. Walls and the first body stop each shot; enemies do not damage
one another. Enemy gunners navigate into range and line of sight, then stop
and telegraph for 0.75 seconds before firing. Their aim continuously tracks
the player at up to 2 radians per simulation second, including during windup.
Each bullet travels along the aim at the instant of firing and never homes.
Sidestep to dodge; bullets also slow during swap slow motion. When controlling
a gunner, a dotted aiming guide stops at the first wall/body or weapon range. Player firing cooldown is 0.35 seconds; enemy cooldown
is 1.4 seconds. These values are exported on the body scene.

L freezes gunner movement while allowing shots; K cancels pending shots and
disables enemy firing. Gunfire follows swap slow motion like melee combat.

## Scene structure

- `scenes/main.tscn`: start/pause flow and arena lifecycle.
- `scenes/menu.tscn`: shared menus, controls screen, and version label.
- `scenes/arena.tscn`: encounter controller, swap indicator, and outcome announcements.
- `scenes/levels/level_1.tscn` through `level_3.tscn`: editable wall layouts and body spawns.
- `scenes/body.tscn`: reusable physical body and collision shape.
- `scripts/arena.gd`: encounter state, targeting, swaps, grid routes, and input.
- `scripts/body.gd`: body health, movement, punch telegraph, and control behavior.

## Checks

Import before running the regression script on a fresh checkout:

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/core_test.gd
godot --headless --path . --script res://tests/menu_test.gd
```

The regression script checks combat, swap eligibility and window expiry,
wall-independent swapping, occupant/body state, emergency penalties, fatal
countdowns, defeat, and room clear. Combat feel still needs hands-on playtesting.
The menu checks cover startup, controls navigation, pause/resume, restarting,
paused level advancement, the swap indicator's fade checkpoints, clear-screen
font weight/opacity, and music playback/filter routing.

## Levels

Crowd readability: select the Arena root in the inspector to tune
`minimum_enemy_distance` (default 64 pixels between enemy centers; 0 disables
spacing). Enemies avoid closing that gap and separate existing crowds using
normal collision-safe movement. The player is exempt, as are enemies on the
opposite side of a wall. Spacing yields to walls and physically cramped areas;
it does not teleport bodies or override the L freeze toggle.

During swap slow motion, the screen dims while the player and selected body
remain at normal brightness. Dimming follows the linear speed ramp in and out.
Tune `swap_dim_strength` on Arena (default 0.6). Mouse-wheel selection still
works through walls.

1. **First Contact / Easy:** original open arena, 4 enemies (2 gunners).
2. **Crossfire / Medium:** additional wall cover and tighter approaches,
   6 enemies (3 gunners).
3. **The Gauntlet / Hard:** staggered wall corridors and crossfire angles,
   8 enemies (4 gunners).

All obstacles are walls.
Eliminate all hostiles to fade into **CLEARED** over 0.22 seconds, hold it for
3.5 seconds, then fade to black over 0.35 seconds. The next level loads under
black and fades into view over 0.45 seconds; new runs also use this reveal.
Combat stops during the clear announcement. Presentation uses real time and
freezes during pause. Tune these durations on Arena. Final victory fades into
the clear screen and holds there.
During the announcement, the screen uses black fills with white outlines.
The white banner uses Inter Black (weight 900), expanded across the full
viewport at 70% opacity. The bundled font's license is in `assets/fonts/OFL.txt`.
The surviving player body carries its health and gun into the next level.
Bullets, corpses, and swap windows are cleared between levels. Dev toggles and
music persist. Clearing level 3 displays the final win message. Death ends the
run; R starts a fresh run at level 1 with fists and full health.

## Movement feel

Body scenes expose a **Movement feel** inspector group. Times are simulation
seconds: player acceleration 0.12, braking 0.07, turning 0.08; enemy
acceleration 0.25, braking 0.12, turning 0.20. Smaller values respond faster.
Reversals brake before accelerating in the opposite direction. Stopping
finishes completely without endless sliding. Mouse aiming stays immediate.
Movement follows gameplay slow motion; camera easing still uses real time.
Enemy spacing is applied after steering, and L freezes enemies immediately.
Swapping clears movement momentum so the previous occupant's motion does
not carry into the new controls. Attack timing and melee visuals are unchanged.

## Camera

Receiving damage from an attack alerts an enemy even beyond its sensing radius.
It then pursues the player. This does not bypass gunner engagement distance,
wall checks, or the requirement to be on-screen before aiming/firing.

`swap_zoom_out_fraction` defaults to 0.4 (40% less zoom). Swap windows ease
the camera out, automatically going farther if needed to fit the entire
swap radius plus `swap_frame_padding` (24 world pixels), including follow lag.
`zoom_strength` controls this real-time easing (default 6). Normal zoom returns
after swapping, window expiry, death, or level clear.

Enemies begin idle. Each body's exported `sense_distance` defaults to 180
pixels and requires an unobstructed view through the walls before acquiring
aggro. Alerted enemies continue chasing around cover; enemies do not alert
one another. A newly enemy-controlled body must acquire the player again.
Enemy gun aim and firing additionally require `gun_engage_distance` (200
pixels by default), clear sight, and an origin at least 40 screen pixels
inside the actual camera frame. These checks cancel pending gunshots when
the player leaves cover/range or the gunner goes offscreen. Bullets already
fired continue moving. The player's inherited gun keeps its full weapon range.

Select Arena → PlayerCamera in the inspector. `zoom_amount` defaults to 1.6
(higher zooms in); `follow_strength` defaults to 4 (lower is slower/lazier).
The camera follows the current body smoothly, including after swapping, and
snaps to the spawn on level load/restart. Follow uses real time during slow
motion. HUD remains fixed; mouse aim and highlights use the camera transform.
