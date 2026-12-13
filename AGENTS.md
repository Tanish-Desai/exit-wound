# Project

A Godot 2D game-jam project for the theme **NPC**: a tactical action
roguelike built around body swapping and inherited weapons.

## Proposed design baseline

- Use a top-down view. The player controls one body at a time.
- The player starts with fists. Some enemies carry guns; swapping inherits
  the new body's weapon. Guns and fists stay with bodies, not occupants.
- Gunners continuously track at a limited angular speed. Fire moving bullets
  along the current aim; bullets follow simulation slow motion. Player gunners
  have a dotted aim guide clipped by the first wall/body or weapon range.
- Bodies retain their health and equipment across swaps. Keep body state
  separate from the identity controlling it.
- An enemy below full health is **tainted** and eligible for normal swaps.
  Swapping passes through ordinary walls, but sealed walls and closed gates
  block it. Constrain it by range and sealed geometry.
- Full-health enemies without keys, including melee enemies, are eligible during any
  open swap window. They enter player control at 50% maximum health.
- Direct attacks can kill enemies. Repeatable self-damage costs 4 HP per
  use and enables a longer swap window and extended swap range.
- During that self-damage window, full-health enemies without keys can also be targeted,
  at a cost of half their health on possession.
- An enemy hit on the player opens a brief normal swap window. Self-damage
  opens a longer window; only lethal damage starts a fatal countdown.
- Swapping exchanges occupants: the target enemy controls the vacated body.
  Fatal countdowns remain with bodies. A full-health emergency target enters
  player control at 50% of its maximum health. Each window permits one swap.
- Three large handcrafted levels progress from 12 to 16 to 20 enemies. Clear each level
  by opening the Alpha (red), Beta (blue), and Gamma (yellow) gates, then
  reaching the exit. Killing all enemies does not clear a level. Preserve the
  surviving body, health, and weapon. Level 3 ends in victory; R restarts the run.
- Keys belong to bodies and have colored key symbols. Possess a carrier to
  use its key, or kill it to transfer its keys to the current player body.
  Approaching a matching gate consumes its key and opens it permanently.
  New levels reset keys and gates. Carriers can be melee enemies or gunners.
- Sealed walls and closed gates obscure the view beyond them with cloudy
  grain. Ordinary walls remain swap-permeable and do not create this fog.
- Mouse wheel cycles eligible swap targets through ordinary walls in stable
  order; sealed walls and closed gates exclude targets.
- Block self-damage while any swap window is open, including normal windows.
  A wheel-selected target stays selected until invalid or the window ends.
- Slow the simulation to 25% while a swap window has eligible targets.
  Window and fatal countdown timers both follow simulation time. Restore
  normal speed after swapping, expiry, no eligible targets, or scene exit.
- Treat these as initial recommendations; explicit user decisions override them.
- Enemy spacing is configured by `minimum_enemy_distance` on Arena (64 pixels
  center-to-center by default). Player bodies are exempt. Respect walls and
  the movement-freeze toggle; never teleport enemies to separate a crowd.
- During swap slow motion, dim the screen while redrawing the player and
  selected body at normal brightness. Fade dimming with the speed transition.
- PlayerCamera smoothly follows the currently possessed body using real-time
  easing. Export zoom and follow strength; snap on level load/restart only.
- Enemies acquire aggro only inside their exported sensing distance with a
  clear wall-free view. Once alerted they pursue; new enemy occupants reset aggro.
- Newly alerted enemies briefly show a bouncing exclamation mark that fades out.
  Alert presentation uses real time, inherits pause, and clears on possession.
- Receiving positive attack damage also alerts enemies beyond sensing range;
  gunner firing range and on-screen restrictions still apply.
- Enemy gunners track/fire only inside their exported engagement distance,
  with clear sight and an on-screen origin. Cancel windup if these checks fail.
- Swap mode smoothly zooms out by an exported fraction (40% default), farther
  if needed to fit the swap radius plus padding, then eases back on exit.

## Scope and phases

1. **Core prototype:** one handcrafted arena, movement, one enemy type,
   punches and guns, body wounds and swapping, readable targeting, death/restart,
   and a room-clear condition. Placeholder art is sufficient.
2. **Jam build:** a short replayable sequence of handcrafted rooms, a few
   enemy patterns and upgrades, basic sound, onboarding, and an ending.
3. **Combat expansion:** parries, alternative swap resources, and a boss
   with clearly signaled swap windows. Add and evaluate one system at a time.
4. **Narrative and polish:** expand the NPC perspective and consequences
   of displaced harm; improve presentation and accessibility.

## Implementation

- Movement uses quick player acceleration, stronger braking, and responsive
  turns; enemies accelerate and steer more gradually. Export timing values
  on Body. Keep mouse aiming immediate and movement on simulation time.
- Apply enemy spacing after steering. Dev freeze stops movement immediately;
  changing occupants clears velocity to avoid inheriting old movement intent.

- Use Godot 4 and typed GDScript unless the user chooses otherwise.
- Prefer small scenes and scripts with one clear responsibility. Use signals
  for cross-scene events; avoid speculative frameworks and unnecessary autoloads.
- Keep body health/wounds separate from player control and enemy behavior.
- Centralize simulation-speed control. Use delta-based timers consistently;
  document any timer intentionally measured in real time.
- Use a minimal palette, with shapes and animation reinforcing important cues.
- Present self-injury abstractly and non-graphically. Narrative consequences
  should acknowledge the NPCs affected by the mechanic.
- Work on the current phase only. Do not add later-phase features implicitly.
- Dev controls: L toggles enemy movement; K toggles enemy attacks independently.
  Keep player movement, attacks, and swapping usable with either toggle active.
- After gameplay changes, check the affected loop in Godot when available;
  report what was verified and any checks that could not be run.

## Current balance pass

- Key carriers require 75% HP or less before possession, during all windows.
- Normal swap range is 180 px; self-damage range is 240 px.
- Swapping starts nine simulation seconds of recovery, blocking Q and further
  swaps and hit-triggered swap windows while HP is positive. At zero HP,
  the living body always permits its last-chance swap mode regardless of
  recovery or ordinary window expiry; fatal countdown expiry still kills it. The 4 HP self-damage cost is unchanged.
- Level bounds are scene metadata; maps have branching district routes and
  sealed key pockets. Keep each key reachable before its matching gate.
- A bottom-right minimap remembers explored terrain across swaps, respects
  sealed barriers, marks discovered gates and their unlocked state, and always
  marks the exit. Exploration resets between levels and on restart.
- User preference: keep test runs brief; prioritize gameplay feedback over
  lengthy automated playthroughs.

## HUD and readiness cues

- Show only three large colored key icons in the top-left HUD; no key names,
  status text, bottom gameplay tips, or minimap legend.
- The player's outer ring is grey when activation is unavailable and cyan
  when available. Fade to grey on activation, fill clockwise from noon with
  cyan over swap recovery, and pulse outward/inward once when ready again.
- Recovery fill follows simulation time. Ring fade and heartbeat use real time
  and inherit pause. Preserve the existing swap and recovery rules.

## Death presentation

- At zero HP, replace the player's body visuals with a beating cyan heart
  during the fatal countdown; allow movement at 75% of normal-mode speed in real time, even in slow motion, and swapping, but block attacks.
- On defeat, flicker between heart and skull for 1.3 real seconds, then hold
  the skull and fade into a red outlined Game Over screen matching the clear
  screen's typography. Ease music down to 45% pitch and playback speed.
- Death animation and outcome transition inherit pause. Restart restores the
  normal presentation and music.
- Restart after Game Over retries the current level with its entry body,
  health, and weapon. Restart during active play still starts a fresh run.

- Defeat titles randomly select Body Less, Ghosted, Stranded, or Second Death
  once per death, with a small GAME OVER subtext. No decorative skull beneath
  the banner; the player's world-position skull remains.
