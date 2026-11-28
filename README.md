# NPC / Borrowed Bodies

Godot 4 core prototype. Open `project.godot` and press F6 on the arena scene
or F5 to run the project. Uses procedural placeholder shapes; no asset downloads
or plugins are required.

## Controls

- WASD / arrows: move; mouse: aim.
- Left mouse / Space: attack with the body's fists or gun (hold to repeat).
- Right mouse / E: swap to the eligible body closest to the mouse cursor.
- Mouse wheel: cycle eligible bodies; the chosen body stays selected even
  when the mouse moves. Right mouse / E confirms that selection.
- Q: self-damage and emergency escape.
- R: restart, including during play.
- L: toggle enemy movement freeze (enemies can still attack).
- K: toggle enemy attacks (cancels pending punches; enemies can still move).

The two dev toggles are independent, leave player controls active, and reset
on restart. Their current state is displayed at the bottom of the HUD.

White bodies are healthy enemies, orange bodies are tainted, and the mint
double-ring body is the player. Enemy arcs telegraph punches. During a swap
window, eligible bodies have mint rings and the selected target has a white ring.

## Current rules and tuning

Punches damage enemies directly. Enemy hits on the player open a 1.1-second
window to swap with a tainted enemy within 230 pixels.
Full-health gunners are also eligible during normal windows, entering player
control at 50% maximum health. Healthy unarmed enemies require an emergency window.
Swaps ignore walls; punches do not. Each window allows one exchange of occupants. Bodies retain
their position, health, and fatal countdown.

With eligible targets in an open swap window, the simulation slows to 25%
speed to give time to choose. Target selection ignores walls and cycles in
stable scene order, wrapping in either direction. Ineligible targets are
skipped. If a selected target dies or leaves range, targeting falls back to
the mouse. Normal speed returns on swap, expiry, no eligible targets, death,
room clear, or scene exit/restart. Swap and fatal timers both use simulation
time (a 1.1-second window lasts 4.4 real seconds at 25% speed).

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
The HUD shows the current weapon. Guns have unlimited ammunition for this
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

- `scenes/arena.tscn`: handcrafted walls, five body instances, and HUD.
- `scenes/body.tscn`: reusable physical body and collision shape.
- `scripts/arena.gd`: encounter state, targeting, swaps, grid routes, and input.
- `scripts/body.gd`: body health, movement, punch telegraph, and control behavior.

## Checks

Import before running the regression script on a fresh checkout:

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/core_test.gd
```

The regression script checks combat, swap eligibility and window expiry,
wall-independent swapping, occupant/body state, emergency penalties, fatal
countdowns, defeat, and room clear. Combat feel still needs hands-on playtesting.
