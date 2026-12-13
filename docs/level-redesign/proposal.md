# Exit Wound: level redesign proposal

Design review of the working tree, 13 December 2026. This is a proposal; playable scenes and gameplay rules have not been changed.

Sources: [level 1](../../scenes/levels/level_1.tscn), [level 2](../../scenes/levels/level_2.tscn), [level 3](../../scenes/levels/level_3.tscn), [boss layout](../../scenes/levels/level_boss.tscn), [arena rules](../../scripts/arena.gd), and [body behavior](../../scripts/body.gd).

## What is going wrong

The three objective maps are variations of one design: four mirrored courts, identical cover motifs, an L-shaped sealed key pocket in each court, and a sealed cross dividing the map. Three gates turn that cross into a single district sequence. Cover allows local detours, but there is little strategic route choice. Enlarging that template does not teach a new way to play.

![Current scene geometry](current-levels.png)

Measured from the scene files and a brief headless Godot load of each level:

| Current map | Bounds | Enemies / guns | Closest enemy to spawn | Enemy pairs within 240 px, with an unblocked swap segment |
|---|---|---:|---:|---:|
| 1 | 2400 × 1440 | 12 / 6 | 356 px | 0 |
| 2 | 2880 × 1728 | 16 / 8 | 427 px | 4 |
| 3 | 3360 × 2016 | 20 / 10 | 499 px | 0 |

These are initial placements, before enemies pursue. Pair counts describe opportunities between enemy bodies, not the player's immediate eligibility. Full-health key carriers still require damage before possession.

Specific consequences:

- **Difficulty is mostly travel and attrition.** Level 3 has 96% more bounding area than level 1 but only 67% more enemies. Enemy density falls about 15%. Swap and sensing distances never scale with the map.
- **The geometry underuses possession.** Most ordinary walls are obstacles on the walk to a key, rather than carefully staged opportunities to change sides, steal a firing position, or leave a dangerous body behind.
- **Every district asks a similar question.** Find the carrier near a sealed elbow, get the key, find the next gate. Mirroring makes the four locations hard to remember even with the minimap.
- **The encounters do not establish a clear learning order.** All three maps give half their enemies guns. There is no deliberate progression from an isolated swap, to a weapon trade, to a pressured route decision.
- **Long routes conflict with current health drain.** `Arena._physics_process` continuously removes 2 HP per simulation second, including outside combat. A fresh full-health possession gives 50 HP: 25 simulation seconds before passive depletion, less after Q or attacks. Nine seconds of swap recovery alone consumes 18 HP. Empty space is a real resource tax.
- **Kills can simplify objectives considerably.** A dead carrier transfers its key directly to the current player, regardless of distance. A design cannot assume the player must physically collect or possess every carrier. Taking the carrier's body should offer a positional or movement advantage that makes this choice interesting.

A simple walking witness through carriers and gates measured approximately 5.6k, 5.6k, and 7.4k px. This is one navigation route through each map, **not** an optimal route or measured completion time. Swaps, ranged kills, combat, and actual player decisions change it substantially.

The runtime also loads a fourth boss scene after level 3. Its boundary colliders are scaled to a much smaller physical arena while its metadata still reports 3360 × 2016. Arena's rectangle extraction ignores collider scale. That mismatch affects navigation, fog/map geometry, and scenery placement; resolve it before evaluating the boss layout.

## The replacement campaign

Each map needs a recognizable silhouette, one signature possession opportunity, and a different routing problem. Keep 12 → 16 → 20 enemies. Increase simultaneous decisions and exposure gradually. Preserve current combat, key ownership, carrier health thresholds, swap distances, recovery, fog, and enemy behavior.

![Proposed route structures](proposed-routes.png)

The diagrams are route schematics, not collision plans. Dashed connections on level 1 show optional possession opportunities through ordinary cover. Colored gate edges block movement, sight, and possession until opened. Enemy allocations include carriers; they are divided into separate reveals within each region.

| Map | Identity | Starting bounds target | Enemies: melee / gun | Intended peak pressure | Main skill |
|---|---|---|---|---|
| 1 | The Wrong Side | 1920 × 1280 | 8 / 4 | 1–2 alerted enemies | Change sides; then survive in the new body |
| 2 | Switchyard | 2240 × 1536 | 9 / 7 | 2–3 alerted enemies | Choose an approach and control crossfire |
| 3 | The Borrowed Exit | 2560 × 1664 | 10 / 10 | 3–4 alerted enemies, briefly | Plan an entry and leave a viable escape |

Bounds and pressure are greybox targets, not verified balance. Start at these dimensions, then trim empty terrain. Keep sensing at 180 px and gun engagement at 200 px initially; shape the encounters around those values.

## Level 1 — The Wrong Side

**A folded service depot with counters, a back office, and a loading dock.** The player learns that an ordinary wall can be a door when someone stands on the other side.

Route: arrival → intake loop / red carrier → Alpha → split office loop / blue carrier → Beta → loading dock / yellow carrier → Gamma → exit.

Enemy budget: intake **3** (all melee); office **4** (2 melee, 2 guns); dock **5** (3 melee, 2 guns). The dock's five split into a carrier encounter of three and a separately occluded exit pair.

1. **A readable first contact.** The first guard stands 220–260 px from spawn, visible down an unobstructed approach but initially outside sensing. The player can approach one melee enemy without waking another. A short counter creates a loop for dodging its punch. The red carrier is the third guard, behind a separate corner, and has fists. One punch wounds it enough for possession.
2. **The memorable move: steal the back office.** Two walkable aisles run alongside a long ordinary counter. Across it, place the first gunner 120–160 px from the approach. The counter blocks sight and bullets but permits possession. Walking around its end is always possible. Possessing the gunner skips that approach and gains a weapon; the displaced enemy inherits the player's old body and must come around the counter. For the next nine seconds, an L-shaped desk and two exits support movement and gunplay while swapping recovers.
3. **Make weapon ownership matter.** The blue carrier is melee, beyond a second ordinary partition. Wound and possess it to gain the faster body and a shorter route to Beta, leaving the gun behind; kill it to retain the gun and walk the longer approach. Both choices work. Do not place the carrier directly in an exposed gun lane.
4. **Finish with a small combination.** The yellow gunner carrier has one melee escort and a second guard around the dock corner. A forklift-shaped ordinary wall lets the player break the gunner's sight and flank. Gamma opens a short exit alley with the separate final pair; no further possession is required to finish.

Alpha joins the intake loop to the office, Beta opens the dock, and Gamma opens the exit alley. Their carriers are accessible on the near side. Keep branches short and rejoining. The lesson should be obvious without adding HUD instructions.

Landmarks: curved queue counter; rectangular office desks; diagonal loading-bay paint and broad dock cover. These landmarks describe different spaces instead of relabeling the same courtyard.

## Level 2 — Switchyard

**Two key wings surround a compact freight crossing.** Choose which access to open first; use the first route to improve your approach to the second.

Initial access: arrival fork → red freight wing **or** blue dispatch wing. Both carriers and the near sides of both gates are reachable before opening either gate. Alpha opens a direct west entrance to the central crossing. Beta opens a longer east maintenance route to that same crossing. From there, reach the yellow carrier in dispatch, open Gamma, and leave. All three gates must still be opened.

Enemy budget: red wing **3** (2 melee, 1 gun); blue wing **3** (1 melee, 2 guns); central crossing **4** (2 melee, 2 guns); yellow dispatch **4** (3 melee, 1 gun); exit lane **2** (1 melee, 1 gun). Total: **16**, including 7 guns.

1. **A meaningful initial fork.** Freight contains a melee red carrier and wider fighting space. Dispatch contains a gunner blue carrier and more segmented cover. Inspect the entrance to either wing before committing. The direct route suits a healthy fast body; the maintenance approach suits a fragile body that needs more sight breaks.
2. **The memorable move: switch tracks.** Two parallel freight aisles are separated by ordinary cargo walls. At one deliberate decision point, an enemy body is 140–170 px across the divider while the walking detour is around 400–500 px. A swap changes the attack angle immediately, but the destination has an offset cover island and two ways out. It is a tactical choice, never the only way forward.
3. **Crossfire in stages.** In the central crossing, one gunner watches each of two offset approaches. Neither has a 500 px active firing lane: actual combat begins inside the current 200 px engagement distance and on-screen checks. Ordinary baffles prevent both gunners from covering the entire court. Entering deeper can alert a melee flanker. The fourth enemy sits beyond another cover turn, limiting the opening to three active threats.
4. **Use sealed space for a reveal.** The yellow melee carrier is inside a dispatch pocket reached through an open dogleg. Its sealed outer shell prevents a swap directly from the crossing. Once inside, ordinary desks create an exit-side flank. Gamma opens the departure lane rather than another copy of the same courtyard.

Opening both Alpha and Beta creates a real loop around the crossing. A player can retreat through one wing and re-enter through the other. Avoid requiring repeated trips to the initial fork: carriers, gate approaches, and the shared crossing should sit within a compact loop.

Landmarks: two long freight blocks; a central diamond of open floor; a small sealed dispatch hut. Cargo is static scenery and collision, not moving trains or a new hazard system.

## Level 3 — The Borrowed Exit

**An inward heist followed by a short outward escape.** The exit is seen near arrival. Reaching the innermost key opens a different way back, making route preparation matter.

Route: outer checkpoint / red carrier → Alpha → security ring / blue carrier → Beta → vault / yellow carrier → Gamma → dedicated return lane → exit near arrival.

Enemy budget: outer checkpoint **4** (2 melee, 2 guns); security ring **6** (3 melee, 3 guns); vault **6** (3 melee, 3 guns); return lane **4** (2 melee, 2 guns). Total: **20**, including 10 guns. Six-enemy regions split into separate three-enemy encounters, with only brief overlap near their seam. The return lane's four split into two pairs.

1. **Show the destination, then turn away.** Arrival overlooks the inactive exit and a sealed return-lane boundary. Red's melee carrier sits in an asymmetric checkpoint loop with a gunner covering one approach and a separate second pair. Alpha opens the security ring. There is no necessary backtracking through a cleared outer courtyard.
2. **The memorable move: borrow a firing position.** The security ring bends around sealed vault walls. Each side contains ordinary booth partitions. A gunner inside a booth is a tempting short swap, while the blue gunner carrier occupies a different, exposed crossing. Possessing the carrier gains the key and forward position, but the player must then survive nine seconds without another routine swap. Killing it keeps the current host and requires traversing the crossing. A covered route remains available.
3. **Make the last key a body choice.** Beta opens the vault. The yellow carrier has fists and stands in a hooked ordinary-cover arrangement that can be approached from two sides. It is never enclosed behind its own Gamma gate. Keeping a gun favors fighting the inner guards; taking the carrier favors reaching the return route quickly. Avoid arranging all six vault enemies within one shared line of sight.
4. **Escape through a new piece of the map.** Gamma opens a sealed shortcut from the vault into a return lane. Its guards exist from level load and remain behind sealed geometry until the lane opens; no scripted ambush or reinforcements are needed. Each pair has a sight-breaking bend between it and the next. The lane rejoins the exit seen at the beginning. It should be about 500–700 px long, with a useful body before its halfway point, not a second full gauntlet.

Leave the inward route open as a fallback. A player who killed every useful body can still walk back; no route ever depends on a particular enemy staying alive. Ordinary cover enables local flanks, while the sealed vault shell prevents skipping the key sequence.

Landmarks: recognizable arrival/exit court; broken U-shaped security ring; compact square vault; narrow bent return lane. The silhouette should communicate inward progress followed by outward escape.

## Existing boss — Demolition Court

Retain the current boss mechanics as the fourth encounter. Rebuild its empty rectangle into a compact court, roughly 1536 × 1024, with three offset ordinary cover islands, wide connections, and a clear outer circulation route. Put the boss about 400–450 px from arrival, initially visible. Keep its existing reinforcement system and exit-on-boss-death rule.

The islands create places to break pursuit and recover after ejection; open lanes let the existing dash remain legible. Test their clearances against the doubled boss collider and full dash travel. Avoid tiny corridors, sealed pockets with no escape body, and cover that lets the player fire safely forever. Validate reinforcement spawn clearance and accessible swap targets after ejection using the existing spawner. Correct metadata and collider scale together so visual, physical, and navigation bounds agree.

## Rules for the greybox pass

- **Author encounters in pixels, not proportions.** Ordinary swap partitions should place body centers about 120–170 px apart at the decision point. Use 190–220 px gaps only for clearly optional extended-range opportunities. Respect 64 px enemy spacing. Keep primary passages at least 128 px clear and important fighting loops around 160–224 px clear; check them against the 32 px navigation grid.
- **Never require rapid swap chains.** Every intended landing needs a playable fight or escape route for nine simulation seconds. Clear sight to cover matters more than an arbitrary large room. At least one route around every ordinary swap shortcut must remain walkable.
- **Budget living bodies as resources.** With passive drain, early encounters should offer the first viable host within roughly 5–8 simulation seconds of purposeful play. Later routes should offer another useful body within roughly 10–15 seconds after recovery, without forcing possession immediately. These are playtest targets, not timers or new mechanics. Enemy movement means placement alone cannot guarantee them.
- **Do not depend on untouched enemies remaining still.** Alerted enemies pursue. Test the signature move both before and after the intended target moves. Essential navigation and keys must survive every non-player enemy being killed.
- **Account for body-bound keys.** A player who abandons a carrier also leaves its keys behind. Keep that body reachable, and ensure it can be killed to recover the key. Do not require holding multiple keys across several possessions. In Switchyard, opening a gate immediately after its wing is the simplest route; collecting both keys first is optional.
- **Preserve recovery and incoming-health viability.** Level 2 and 3 must work with either weapon and reduced entry health. Put an accessible non-carrier before the first mandatory carrier encounter. A full-health entry body must not be assumed.
- **Keep discovery legible.** Sealed barriers frame new reveals; ordinary cover frames local choices. Update the current scenery's hard-coded four-district painting to follow the new spaces. Keep the existing icon-only HUD and minimap behavior.
- **Avoid a dominant distant shooting solution.** Use cover to interrupt long uninterrupted firing lines to carriers. The player can still kill them for their keys; possession offers a shorter route, a better firing angle, or faster movement.

## Build and evaluate

Greybox level 1 first. Play one short run using the counter swap and one using the walking route. Check whether the new host has a readable recovery fight and whether the blue-carrier weapon trade is worth considering. Then build Switchyard and test both wing orders. Build The Borrowed Exit last, testing its return shortcut with a fragile melee host and a fragile gunner host.

For each map, verify spawn clearance, each carrier's reachability before its gate, both gate approaches, sealed-swap blocking, walkable fallbacks, and exit reachability after all gates open. Repeat the routes with carriers killed instead of possessed, and with a target moved by pursuit. Briefly exercise the affected encounters in Godot; static navigation checks establish solvability, not fun or difficulty.

Acceptance targets: each map has a different recognizable route structure; ordinary-wall possession produces a visible advantage; no required recovery sequence demands another positive-HP swap before nine seconds; pressure rises from 1–2 to 2–3 to brief 3–4 threats; no progression depends on killing every enemy. Cut uneventful travel before adding more guards.

This review loaded all four existing layouts in headless Godot and measured initial placement and navigation. The proposed maps are unbuilt, so their difficulty, timing, and combat feel remain playtest hypotheses.
