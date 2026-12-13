# exit-wound

## Windows and Linux exports

The Windows x86_64 export is configured in
`export_presets.cfg` using the **Windows Desktop** preset. The game package
is embedded in the executable. Launch `exports/win64/v1/exit-wound_v1.exe`;
the adjacent `.console.exe` launcher is available for diagnostic output.
Generated builds in `exports/` are local artifacts and are excluded from Git.
The **Linux** preset exports to `exports/linux/exit-wound-Linux_v1.x86_64`.
Windows gameplay validation must be performed on Windows.

To rebuild with the matching Godot export templates installed:

```sh
godot --headless --path . --export-release "Windows Desktop" "exports/win64/v1/exit-wound_v1.exe"
```

Godot 4 prototype with three handcrafted objective levels and a boss court. Open `project.godot` and press
F5 to launch the start menu. F6 on the arena scene runs combat directly for development.
Uses original overhead guard sprites, animated parasite possession, and a procedurally
dressed industrial depot. No asset downloads or plugins are required.

Linux uses the Mobile Vulkan renderer to bypass an observed AMD Radeon 780M /
Mesa OpenGL GPU memory fault during gameplay. Other platforms retain Compatibility.
This is a driver workaround; the intermittent fault was confirmed in kernel logs,
but could not be reproduced reliably in a short attack check. To exercise real
attack, damage and death rendering, run on a display:

```sh
godot --path . --script res://tests/attack_render_test.gd
```

## Controls

- WASD / arrows: move; mouse: aim.
- Left mouse / Space: attack with the body's fists or gun (hold to repeat).
- Right mouse / E: swap to the eligible body closest to the mouse cursor.
- Mouse wheel: cycle eligible bodies; the chosen body stays selected even
  when the mouse moves. Right mouse / E confirms that selection.
- Q: self-damage and emergency escape.
- Escape: pause / resume; return from the controls screen to its menu.
- R: retry the current level after Game Over; during play, restart the run from level 1.
- L: toggle enemy movement freeze (enemies can still attack).
- K: toggle enemy attacks (cancels pending punches; enemies can still move).

The two dev toggles are independent, leave player controls active, and reset
on restart. Keybindings and swap instructions live under **Controls** in
the start and pause menus. The upper-left HUD shows three large colored key
icons, brightening when carried or used to open their gate. Gameplay has no
bottom text tips or numeric swap cooldown label.

The title menu offers **Learn to Play** (focused by default), **Start Run**, **Controls**, and **Quit**, beside the large
EXIT WOUND lettering. The pause menu uses **STILL HERE / PAUSED**, with **Resume**,
**Restart Run**, **Controls**, and **Quit to Menu**. Restart and leaving the run
open small translucent confirmations; Escape cancels them. Outlined grey-cyan
buttons and panels blur the scenery behind them.

Pausing freezes combat, swap/fatal countdowns, slow-motion transitions, swap
animations, and the level-clear timer. The menu fades in while the camera eases
out by 12%; Resume fades directly back into play and restores the pre-pause zoom,
including swap framing. The body, window, and selected target are preserved.
Tune `pause_zoom_out_fraction` on Main and `fade_seconds` on Menu. These menu
transitions use real time while gameplay stays paused. The bottom-right version label
comes from `application/config/version` in `project.godot` (currently 0.1.0).

The start menu is silent. Gameplay starts the music; pausing keeps the same
track running at normal pitch through a 550 Hz high-pass filter and 5.5 kHz
low-pass filter for a thin old-stereo sound. Resuming bypasses both filters
and restores the existing swap slow-motion pitch behavior.

## Tutorial

Choose **Learn to Play** for one continuous handcrafted training level. Move
straight into play and follow the floor arrows: a sparring guard, a counter that
can only be crossed by swapping, three key gates, an optional last-chance pad,
then EXIT. Bodies, wounds, keys, opened gates and explored terrain persist
throughout. There are no instruction pages, Continue
buttons, drill resets or scripted pauses.

Short location and action tips appear in compact frosted-glass boxes with black
outlines. They explain controls when useful, including hit windows, Q, wheel
selection, weapon inheritance, recovery, both key methods, sealed barriers,
and heart escapes. Tips never consume combat input.

Training uses the real costs, ranges, recovery and health drain. Early guards
have gentler attacks. If the player's heart expires, the same body revives in
place with its equipment and keys; gates, other bodies and exploration are
untouched. Required practice hosts can revive if lost. Standing still on the
cyan HEART TEST pad activates a safe lethal-damage example. The tutorial has
no boss or reinforcements.

**Skip Tutorial** stays in the upper-right corner. Both skipping and reaching
EXIT after opening the three gates start level 1 with full HP, fists and no
keys. **Start Run** on the title menu still starts gameplay directly. Esc pauses normally;
R explicitly restarts the whole tutorial. F6 on `scenes/tutorial.tscn` runs
training directly for development.

Run the brief tutorial check with `godot --headless --path . --script
res://tests/tutorial_test.gd`. On a display, omit `--headless` and append
`-- --screenshots` to capture wide/narrow tutorial layouts in `/tmp/npc-tutorial-*.png`.

Guards retain their olive uniforms across possession. Orange health bars and wound
arcs identify tainted enemies; a swimming cyan crescent inside the host and the
readiness ring identify the player. Enemy arcs telegraph punches. During a swap
window, eligible bodies have mint rings and the selected target has a white ring.

## Current rules and tuning

Punches damage enemies directly. Enemy hits on the player open a 1.1-second
window to swap with a tainted enemy within 180 pixels.
Full-health enemies without keys are eligible during an open swap window,
entering player control at 50% maximum health. Key carriers must first be
wounded to 75% HP or less (one bullet or punch). Tainted bodies
keep their existing health. Range and window requirements still apply.
Swaps ignore ordinary walls. Violet-gasketed reinforced **sealed walls** and closed colored
gates block swapping, movement, attacks, and enemy sight. Each window allows
one exchange of occupants. Bodies retain their position, health, keys, and
fatal countdown.

With eligible targets in an open swap window, the simulation slows to 25%
speed to give time to choose. Target selection ignores ordinary walls and cycles in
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

Q subtracts 4 HP per press and opens a 3-second swap window with 240-pixel range.
Nonlethal self-damage does not force the body to die. Self-damage is blocked
while any swap window is open, including windows triggered by enemy hits.
After swapping, a nine-second simulation-time recovery blocks further swaps
and Q. Nonlethal hits are blocked from opening swap mode during recovery. At zero
HP, the last-chance swap mode overrides recovery and ordinary window expiry
until the body dies. Once recovery and the current window end, Q is usable again. Full-health bodies without keys
are eligible during this emergency window, entering player control at 50% HP.
Tainted targets keep their existing health. Enemy hits cannot downgrade this
window. If Q reduces health to zero, a 3-second fatal countdown gives the player
one last escape window. Repeating Q cannot reset that countdown.

A lethal enemy hit grants a last-chance escape before player death, including
during recovery.
If the player escapes a zero-health body, it dies immediately. If an enemy
inherits a body with an active self-damage countdown, it dies when that countdown
expires. Open all three colored gates and reach the exit to clear a level;
surviving enemies can be left behind.

The 4-HP self-damage cost and lethal-hit grace are prototype tuning choices.
Damage cost, timing, range, movement speeds, and punch values are exported in the inspector.
There is no procedural generation or parry yet.

## Guns

The player starts unarmed. The objective maps have 4, 7, then 10 gunners (visible barrels); swapping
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
- `scripts/key_gate.gd`, `level_key.gd`, `level_exit.gd`: body keys, colored locks, and exit.
- `scripts/barrier_fog.gd`, `shaders/barrier_fog.gdshader`: cloudy visibility beyond sealed barriers.
- `scripts/objective_hud.gd`: three large colored key icons.

## Checks

The level 4 boss turns toward the player at 2 radians per simulation second.
At close range it telegraphs a melee strike, requiring the player to remain
within 30 degrees of its facing and within reach when the strike lands.
It can defend itself during dash recovery. Dashes use quadratic ease-out
motion while preserving their travel distance and locked telegraph direction.
Killing the boss immediately unlocks the exit and stops reinforcements;
reach the exit to win, even if summoned enemies remain alive.
Tune `boss_turn_speed` and `boss_melee_angle` on the boss body.
Run the focused check with `godot --headless --path . --script res://tests/boss_test.gd`.

Import before running the regression script on a fresh checkout:

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/core_test.gd
godot --headless --path . --script res://tests/menu_test.gd
godot --headless --path . --script res://tests/objective_test.gd
godot --headless --path . --script res://tests/level_design_test.gd
```

The regression script checks combat, swap eligibility and window expiry,
wall-independent swapping, occupant/body state, emergency penalties, fatal
countdowns, defeat, and exit progression. The combat checks use the original
arena as an isolated fixture; objective checks solve all three current layouts.
Combat feel still needs hands-on playtesting.
The menu checks cover startup, controls navigation, pause/resume fades and zoom,
confirmation cancellation and keyboard focus, restarting and returning to title,
narrow layouts, frozen swap animations and level advancement, the swap indicator's
fade checkpoints, clear-screen font weight/opacity, and music playback/filter routing.
The lightweight objective check loads all three layouts, checks spawn clearance,
key/gate/exit reachability, the wounded-carrier rule, recovery, and fatal key
transfer. Balance changes are intended for hands-on feedback; the old extended
scripted traversal has been replaced by this quick smoke check.

## Levels

The bottom-right minimap remembers explored terrain for the current level,
including across possession changes. Sealed walls and closed gates block
exploration reveal; ordinary cover is mapped through. Colored squares mark
discovered locked gates, and checked rings mark opened gates. The mint dot and
heading line show your current body. The minimap is compact with a translucent background and no legend.
EXIT is never marked, including after exploration or unlocking. Exploration resets on level change
or restart and pauses with gameplay. Tune `reveal_radius` on HUD → Minimap.

Crowd readability: select the Arena root in the inspector to tune
`minimum_enemy_distance` (default 64 pixels between enemy centers; 0 disables
spacing). Enemies avoid closing that gap and separate existing crowds using
normal collision-safe movement. The player is exempt, as are enemies on the
opposite side of a wall. Spacing yields to walls and physically cramped areas;
it does not teleport bodies or override the L freeze toggle.

During swap slow motion, the screen dims while the player and selected body
remain at normal brightness. Dimming follows the linear speed ramp in and out.
Tune `swap_dim_strength` on Arena (default 0.6). Mouse-wheel selection still
works through ordinary walls; sealed barriers and closed gates exclude targets.

1. **The Wrong Side:** 1920 × 1280, 12 enemies / 4 gunners. An intake loop
   folds into a back office and loading dock. Possess across the service counter,
   then choose between keeping a gun and taking the faster blue carrier.
2. **Switchyard:** 2240 × 1280, 16 enemies / 7 gunners. Red freight and blue
   maintenance wings are accessible in either order. Their gates open opposite
   approaches to a central crossing; a sealed dispatch dogleg holds yellow.
3. **The Borrowed Exit:** 2304 × 1536, 20 enemies / 10 gunners. Work inward
   through a checkpoint and security ring into a vault. Gamma opens a short,
   guarded return pocket ending at an exit beside the arrival area. The pocket
   is sealed from arrival, so its guards cannot be borrowed at the start.
4. **Demolition Court:** 1536 × 1024. Three offset cover islands and broad
   circulation lanes surround the existing boss encounter. Reinforcements alternate
   melee guards and shooters, starting with melee on each attempt. They use
   clear, reachable positions inside the court; boss death unlocks its exit.

Ordinary-cover flanks place useful bodies inside normal swap range, with
walkable detours around each partition. Key gates are embedded in sealed walls;
each carrier is reachable before its matching gate. Initial encounters offer
nearby non-carriers even when entering in a fragile body. Navigation, scenery,
fog, and minimap framing use each scene's `level_bounds` metadata.

The scenes are normal editable Godot layouts. `tools/build_levels.py` stores the
explicit authored coordinates and regenerates all four scenes; if editing a
scene by hand, update the builder before regenerating. Floor landmarks come
from `Walls` → `metadata/landmarks`, rather than a repeated four-district grid.
The brief `level_design_test.gd` checks both Switchyard wing orders, locked
progression, walking completion with dead carriers, the three ordinary-wall
flanks, recovery, and safe reinforcement landings.

Each level has exactly three keys: **Alpha / red**, **Beta / blue**, and
**Gamma / yellow**. Colored key icons and Greek letters identify their carriers;
either melee bodies or gunners can hold them. Kill a carrier to transfer all its
keys to the current body, or wound it to 75% HP or less and possess it to use its key without killing it.
Keys remain on the physical body when swapping away. A carrier that dies during
a fatal countdown also transfers its keys, preventing a lost-key dead end.

Walk close to the matching gate with its key to unlock it automatically; no new
interaction binding is needed. The key is consumed and that gate stays open for
the rest of the level. Closed gates cannot be bypassed by swapping. Violet-gasketed
reinforced sealed walls obscure the space behind them with a grainy cloud mask;
open gates reveal a view through their passage. Ordinary gray cover still
permits through-wall swaps. Fog tracks the current body and smoothed camera,
including swap zoom, and covers the swap-focus overlay to avoid revealing
hidden bodies. Tune `obscurity` on Arena → BarrierFog → Clouds (default 0.97).

Open all three gates to activate **EXIT**, then enter the outlined exit gate.
Neither collecting keys nor eliminating every enemy completes the level.
Level scenes expose `key_mask` on bodies (Alpha, Beta, Gamma flags), `key_id`
and `gate_size` on gates, and the exit position. Keep each key reachable before
its matching gate; place physical wall shapes under `Walls` for ordinary cover
or `SealedWalls` for swap/visibility blockers. Arena's `level_scenes` list sets
the run order. The layouts use axis-aligned rectangular walls and gates.

Reaching the active exit fades into **CLEARED** over 0.22 seconds, holds it for
3.5 seconds, then fades to black over 0.35 seconds. The next level loads under
black and fades into view over 0.45 seconds; new runs also use this reveal.
Combat stops during the clear announcement. Presentation uses real time and
freezes during pause. Tune these durations on Arena. Final victory fades into
its own cyan-framed **STILL BEATING** screen with **ALL LEVELS COMPLETE**, a
large throbbing cyan heart, and **R / NEW RUN**. Its double heartbeat uses real
time, inherits pause, and resets on a new run. It appears only after the boss
exit; intermediate clears keep their existing presentation.
During the announcement, the screen uses black fills with white outlines.
The white banner uses Inter Black (weight 900), expanded across the full
viewport at 70% opacity. The bundled font's license is in `assets/fonts/OFL.txt`.
The surviving player body carries its health and gun into the next level.
Keys, gates, bullets, corpses, and swap windows reset between levels. Dev toggles and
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

## Swap readiness ring

The player body's outer ring is grey while activation is unavailable and cyan
when Q can open a swap window. Opening a window fades the ring to grey over
0.16 real seconds. After a successful swap, a cyan arc fills clockwise from
12 o'clock, linearly with the existing nine simulation seconds of recovery.
When activation becomes available again, the full ring expands and shrinks
once over 0.32 real seconds. This animation follows the currently possessed
body, including the slow-motion focus redraw, and freezes during pause.

## Last chance and Game Over

At zero HP, the possessed body is drawn as a beating cyan heart during its
last-chance swap window. It moves at 75% of normal-mode speed in real time (including slow motion) and cannot attack; swapping remains available
under the existing rules. A failed escape triggers a 1.3-second real-time
heart/skull flicker, settling on a skull. The defeat screen then fades in using the clear screen's Inter Black banner
and outlined world, with red outlines and frame. Each death chooses one title:
Body Less, Ghosted, Stranded, or Second Death. A small GAME OVER subtext sits
below the title, with no decorative skull beneath it. Defeat titles use a
shared, expanded letter proportions based on the CLEARED banner. Each title
uses the same horizontal and vertical scaling, with 48 px side margins and
word wrapping; shorter words are not independently stretched to fill a line. Music eases to 45% pitch/playback speed. After Game Over, R retries the current level with its entry body, health, and weapon. Presentation
and its transition pause with gameplay; a fresh run restores normal music.

A quick check is available with `godot --headless --path . --script
res://tests/death_test.gd`. Without `--headless`, append `-- --screenshots` to
capture the heart and Game Over presentation in `/tmp`.

## Depot art and animation

`assets/art/guard_atlas.png` contains eight 128 × 128 frames per row: idle,
walk, punch, armed idle, armed walk, recoil, hit, and fallen. All frames have
a fixed center pivot and face right; Godot draws them at 64 world pixels. The
carbine is a separate asset so aiming remains immediate in every pose.
`guard_outline.png` preserves those silhouettes on the clear/defeat screens.
The original source generator is `tools/generate_depot_assets.py`; regenerate
with `python3 tools/generate_depot_assets.py` (Pillow is an authoring dependency
only). Existing sprites under `assets/sprites/` are untouched.

`BodyArt` owns only cosmetic state. Idle, distance-based stepping, punch, recoil,
and flinch follow simulation time. The internal cyan organism and possession
settling use real time so they remain readable during swap slow motion. All
animation inherits pause. Health, weapons, recovery and targeting rules stay
in their existing scripts. Wounded uniforms retain their material colors.

`DepotScenery` draws seeded concrete slabs, worn sector stencils, loading bays,
tire scuffs, shell casings, crate straps, wall shadows and reinforced panels.
It redraws on level load rather than regenerating decoration every frame.
Decoration adds no collision, light-based visibility rules or navigation changes;
existing wall/gate footprints and sealed fog remain authoritative.

A brief check is available with `godot --headless --path . --script
res://tests/art_test.gd`. Run without `--headless` and append `-- --screenshots`
to capture the depot, swap focus and possession motion in `/tmp/npc-depot-*.png`.
