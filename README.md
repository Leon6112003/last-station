# LAST STATION

![Main menu](docs/images/menu.jpg)

## At a glance

A first-person repair puzzle game in **Godot 4 (GDScript only)** that contains a small **offline RAG assistant**, ORACLE. It is a portfolio project about building an AI helper that is safe to put inside a system.

- **Retrieval-augmented answers with sources.** ORACLE searches the station manuals (`data/game_knowledge.json`) and shows the matching manual entries, with their ids, under every answer.
- **Exact rules are answered by code, not by the model.** The small local model got puzzle orders and numbers wrong when tested, so rules and calculations are computed in code and only general questions can go to a local model (Ollama, optional). Code guards check that output.
- **The AI can never change the game.** ORACLE output is only displayed; it cannot see room values or touch game state.
- **Fully offline, optional voice.** Whisper.cpp for speech in and the system voice for speech out, both optional.
- **Rule-based adaptive difficulty** (not machine learning, and the README says so).
- **Tested headless.** `./tests/run_all.sh` runs the test files and prints the number of checks; see [Tests](#tests).

| Rooms and puzzles | Hazards in the corridor | ORACLE answering with its source |
|---|---|---|
| ![Power room breakers](docs/images/power_room.jpg) | ![Gas in the corridor](docs/images/corridor_gas.jpg) | ![ORACLE exact answer from the manual](docs/images/oracle_answer.jpg) |

Screenshots were rendered with the project's own `tools/screenshot.gd`, `tools/menu_shot.gd` and `tools/oracle_shot.gd` (see Developer tools).

A short first-person repair puzzler for Godot 4 (GDScript only). The station is failing: you have 6 minutes of oxygen reserve (on the standard level; see Levels) to repair **Power**, **Oxygen**, **Comms** and **Cooling**, then reboot the station. An offline help assistant, **ORACLE**, answers questions from the station manuals.

Built as a two-day-scope prototype. Specification: `AGENTS.md` and `REQUIREMENTS.md`. Test evidence: `docs/TEST_REPORT.md`. Handoff report: `docs/HANDOFF.md`. Demo script: `docs/DEMO_SCRIPT.md`.

## Run

1. Install Godot 4 (Standard edition). Developed and tested with **4.7.2.stable** on macOS.
2. Open Godot, **Import** `project.godot`, press **F5**.
3. Windows build and export steps: `docs/WINDOWS_SETUP.md` (an `.exe` was exported on the Mac on 5 December 2026 but has not been run on Windows).

## Purpose

The Last Station has lost power, the crew are asleep in hibernation and the oxygen is running out. ORACLE, the station's old help system, remembers how every system works. You repair Power, Oxygen, Comms and Cooling before the reserve reaches zero.

As a project it is a demonstration of a **RAG assistant inside a game**: the rules live in written manuals, ORACLE finds the right manual by keyword and answers from it, and the game is built so the AI can never change the game.

## How to play

1. Press **Play**. You wake up in the crew quarters, facing the door and the **PROTOCOL** sign beside it. The oxygen reserve (6:00 on shift 1 on Engineer) starts when you first move. **Shift 1 is a guided shift:** it always uses Protocol A and a line at the bottom tells you what to do next.
2. The top-left checklist shows what is left and the current **PROTOCOL (A or B)**. Walk the corridor east to the four rooms and repair each system, then walk all the way back west and press **E** on the reboot terminal.
3. Aim the `+` at a terminal until `E — ...` appears, then press **E**.
4. **The game does not tell you the rules.** Read the panels in each room, then press **M** (manuals) or **H** (ORACLE) to look up what to do. The protocol changes the rules, so check it each shift.

**Score** = 300 + (reserve seconds left ÷ 2) − 50 per retry (retry penalty capped at 150). Maximum 480 on shift 1 on Engineer; the level multiplies it (see Levels). Your best shift score is kept while the game is open and forgotten when you quit, so the next start shows a clean menu (your settings are kept).

**Runs get harder.** Press **Next Shift** after a win to keep going: every shift has 45 seconds less reserve (on Engineer: 360, 315, 270, 225, then 180 at the lowest), and your **run total** adds up the score of each shift you clear. Your best run is saved.

**Hints.** In ORACLE (press H) the **Get a hint** button costs 20 seconds of reserve. It tells you the next system to repair and which protocol rules apply, but never the answer. (Typing "hint" to ORACLE does not use one.)

<details><summary>Spoiler: the full rules (the same text is in the in-game manuals)</summary>

| Room | Protocol A | Protocol B |
|---|---|---|
| **POWER** (left): flip the 4 breakers by voltage | `RESTORE` lowest first, `SHED` highest first | reversed: `RESTORE` highest first, `SHED` lowest first |
| **OXYGEN** (middle): station mode, then valves A/B/C | NIGHT 30/40/50, DAY 50/60/70, EMERGENCY 70/80/90 | NIGHT 40/50/60, DAY 60/70/80, EMERGENCY 80/90/100 |
| **COMMS** (third): count the lit beacons | 100 + 20 × lit MHz | 100 + 10 × lit MHz |
| **COOLING** (fourth): read the CORE TEMP and the REACTOR state, set the coolant flow | (CORE TEMP − 400) ÷ 20 L/s | (CORE TEMP − 400) ÷ 10 L/s |

In the Cooling room, add 5 L/s to the flow when the REACTOR state is SURGE. The coolant panel repeats the CORE TEMP and REACTOR state, because it covers the wall display.

A wrong breaker costs 15 s; wrong valves, a wrong frequency or a wrong coolant flow cost 10 s.
</details>

## Look and lighting (optional props)

The station is built from code. Each room is dressed with realistic equipment made from primitives in `scripts/room_dressing.gd`: switchgear cabinets, cable trays and conduit in Power; oxygen and nitrogen cylinder racks and a valve manifold in Oxygen; server racks and a radio desk in Comms; a caged reactor, coolant lines, a heat exchanger and a pump in Cooling; lockers, a desk and a bookshelf in the crew quarters. The puzzle objects look like real equipment (switchgear, control consoles, the reboot terminal, a gravity lever box) with a status screen that keeps the red/violet/cyan state colours. A few optional CC0 props from the **Kenney Space Station Kit** (a desk screen and two chairs, loaded by `scripts/model_kit.gd`) and optional CC0 textures (`assets/textures/`, see LICENSES.md) are used when present; without them the game draws its own. The windows look out on a procedural Earth (`scripts/earth_view.gd`). The mood comes from the shift colour theme, ACES tone mapping, glow and haze (constants at the top of `scripts/main.gd`), a neutral work light in each room and a cool spotlight on each room's panel.

## Controls

| Key | Action |
|---|---|
| W A S D / mouse | Move / look |
| E | Interact |
| M | Manuals (pauses the game) |
| H | ORACLE help chat (pauses the game) |
| V | Switch first / third person view |
| C | Swing the camera in front of the character to see its face (press again to go back) |
| B | Theme song on / off |
| N | All sound on / off |
| Esc | Pause, or close a panel |
| Hold R (1 s) | Retry this shift (same station, **new puzzle values**) |

## Adaptive difficulty (rule-based)

After every shift you clear, the game decides whether the **next shift is harder, easier or the same**, with a fixed rule (`scripts/adaptive_difficulty.gd`). It is **not machine learning**: there is no training, no model and no randomness; the same inputs always give the same decision. This is the classic game technique called dynamic difficulty adjustment.

The rule looks at the share of the shift's reserve that was used (averaged with the previous shift of the same run, so one lucky or unlucky shift does not swing the game), your mistakes and your retries. Strict priority:

| Result | Condition |
|---|---|
| **Easier** | used more than 80% of the reserve, **or** 3 or more retries, **or** 6 or more mistakes |
| **Harder** | used under 40% of the reserve **and** at most 1 retry **and** at most 2 mistakes |
| Same | anything else |

Each "step" moves the next shift one shift along the normal difficulty curve: a harder step is 45 s less reserve and one shift's worth of hazard growth (wider and longer gas, shorter gravity-on time, the second zero-gravity zone and the longer reboot code arriving earlier); an easier step undoes one. The adaptation is limited to 2 steps easier and 3 steps harder than the normal curve, an easier step can never make a shift easier than the level's starting shift, and the reserve never goes below the level's floor. A retry keeps the same adaptation; a new run and the main menu clear it.

The results screen starts with the decision and the numbers behind it, in plain words, and the next shift's notice says "ADAPTED: HARDER" or "ADAPTED: EASIER". It can be switched off in **Settings** (it is on by default). The thresholds are estimates chosen by reasoning and have not been tuned by play. This is on top of the player's chosen level; it adapts within it.

## Levels

Pick **Rookie**, **Engineer** or **Survivor** on the main menu (your choice is saved). Engineer is the standard game; every other number in this README and in the manuals is Engineer's. A shift score is multiplied by the level, so a harder level is worth more, and the level is shown at the top of the objectives and on the win screen.

| | Rookie | Engineer | Survivor |
|---|---|---|---|
| Starting reserve (shift 1) | 480 s | 360 s | 270 s |
| Less each later shift, to a floor of | 45 s, 240 s | 45 s, 180 s | 45 s, 150 s |
| Gas drain | 6 s per second | 12 s per second | 20 s per second |
| Zero gravity: reserve lost per second floating / gravity stays on after a switch | 1 s / 15 s | 2 s / 10 s | 4 s / 6 s |
| ORACLE question | 5 s | 10 s | 20 s |
| Hint | 10 s | 20 s | 40 s |
| Wrong breaker / wrong valves or frequency | 8 s / 5 s | 15 s / 10 s | 30 s / 20 s |
| Score multiplier | x0.6 | x1.0 | x1.4 |

All the numbers live in `scripts/rules.gd` (`LEVELS`); the manuals have a "Levels" entry that `tests/test_kb_sync.gd` keeps in sync with it. The numbers are estimates and have not been tuned by play.

## Settings and accessibility

Open **Settings** from the main menu (top right corner) or the pause menu. Everything is saved in the save file and applies at once.

- **Audio:** separate music and effects volume sliders (the effects slider plays a short click so you can judge it).
- **Controls:** a mouse speed slider (25% to 300% of normal) and a list of keys. Click a key, press the new one; Esc cancels, a key that another action already uses is refused with a message, and **Reset keys** restores the defaults. Escape (pause / close) is fixed. The movement keys keep their arrow keys as a second key unless another action has taken them. The help line at the bottom of the screen, the "E - ..." prompt and the guidance line follow your keys. The how-to-play text and the signs in the crew quarters still show the default keys.
- **Graphics, Low graphics (off by default):** for slower laptops. It switches off multisample anti-aliasing and glow and draws the 3D picture at 75% of the window size (stretched to fit). Purely visual; no rule, score or puzzle changes. Press **F3** to see the frame rate and compare. How much it helps on a real Windows laptop has not been measured.
- **Colour-blind cues (on by default):** every red / cyan signal has a second cue that does not rely on colour: a cross (faulted) or a tick (repaired) beside each room's name, the words `GAS: SAFE`, `GAS: SOON` and `GAS: DANGER` by each gas lamp, `LOW` after a low reserve, and the zone's own text (`ZERO GRAVITY` / `GRAVITY ON`). The objectives list already uses `[x]` and `[ ]`.
- **Sound captions (off by default):** a short line of text for the sounds that warn of something: the alarm, gas venting, sparks, doors, the fans, groans and bangs, your heartbeat. **Captions also appear automatically whenever sound is muted (N) or the effects volume is 0.**

## Modifiers

Three optional extras on the main menu, under the levels. They can be combined, they are remembered in the save file, and each one switched on raises the score multiplier.

| Modifier | What it does | Score |
|---|---|---|
| **Blackout** | The corridor lights flicker unevenly and one cuts out for a third of a second now and then (never below 35% except in those dips, so you can still walk). Each shift starts the gas vents at a different point of their cycle, so you cannot learn the timing. A retry of the same shift keeps its timing. | x1.15 |
| **Hardcore** | One failed shift ends the run: a **RUN OVER** screen shows the run score you lost, the score is cleared, and there are **no retries** (hold R shows "NO RETRIES IN HARDCORE" and the pause menu's Retry button is greyed out). Your saved best run is kept. | x1.25 |
| **Speedrun** | A **PAR** time is shown under the reserve: half the shift's starting reserve (3:00 on shift 1 of Engineer), with a count of the time left to beat it. Finishing within par adds 100 points plus 1 per second under it (before the multipliers); the win screen shows it. Time is the reserve you used, penalties included. | x1.0 |

Modifiers multiply with the level's score multiplier (for example Survivor with Hardcore is x1.4 x 1.25). The numbers live in `scripts/rules.gd` and the manuals have a "Modifiers" entry kept in sync by `tests/test_kb_sync.gd`. They are estimates and have not been tuned by play.

## Medals, per-level bests, stats and the F3 overlay

Three small read-only extras. None of them changes a score, a penalty or a puzzle.

- **Per-level best scores.** Rookie, Engineer and Survivor each keep their own best shift score and best run; the main menu shows the ones for the level you have selected. Like the overall bests, they are forgotten when you quit the game (see "How to play"). Older save files still load.
- **Medals.** The **Medals** button on the main menu (under Settings) lists ten medals: Flawless (no mistakes, retries or hints), Silent Shift (no ORACLE questions or hints), Swift Hands (used at most half the reserve), Archivist (every crew log read), Marathon (clear shift 5 of a run), Survivor Clear, Clean Air (no reserve lost to hazards), Close Call (under 15 s left), Hardcore Clear and Speedrun Clear (under par). They are checked when a shift is cleared, shown on the results screen when unlocked, and, unlike the bests, are kept between launches. Logic: `scripts/achievements.gd`.
- **F3 overlay.** Press **F3** on any screen to show frames per second, frame time, draw calls and node count in the bottom right corner (off at every launch; the key is fixed and not rebindable). Use it to measure frame rate on a weaker computer. Logic: `scripts/perf_overlay.gd`.

### Stats and keeping your scores

- **Stats** (main menu, under Medals): shifts cleared, mistakes (and per shift), retries, hints, average reserve left, and your last 10 cleared shifts, newest first. The totals are kept between launches; **Reset stats** clears them. Display only; nothing here changes a score. Logic: `scripts/run_stats.gd`.
- **Keep my best scores when I quit** (Settings, Gameplay, off by default): by default the best scores are forgotten on quit, as before. Switch this on and they are kept.

## The Cryo Bay (optional story)

West of the crew quarters, on the way to the reboot terminal at the far west end, an open door leads to the **Cryo Bay**: six pods with the sleeping crew (their name plates are on the pods) and four terminals, **CREW LOG 1 to 4**, that tell what happened to the station. The pods glow red while the station is broken and turn cyan as you repair it. Press **E** at a terminal to read a log; like the manuals it pauses the game, so reading costs no reserve. The logs are story only: no rule, score or puzzle answer, and nothing in the room changes the game. Which logs you have read is remembered in the save file. It is on the way to the reboot terminal, so you pass its door when you finish; stepping in to read a log costs only a few seconds of walking.

## Sound and feel

**Theme song:** a 29-second, 100 BPM loop in two layers that play in sync. The calm layer is always on: a slow heartbeat, a rasping string pad on clashing chords, thin bells and a metal impact with long echoes. The tense layer is already faintly there when a shift begins and swells in as the danger rises (the reserve draining, a gas vent open near you, an active zero-gravity zone close, or a hit you just took) and fades out again when you are safe: a stalking ostinato built on a flat second and a tritone, a second heartbeat, hi-hat ticks, a distant alarm and a rising hiss. It plays over the opening intro and the menu (calm only) and carries on into the shift without restarting. It is composed and synthesised in code when the game opens (about half a second, no audio file); every pitched note is A3 or higher and there is no sustained low tone, only short heartbeat thumps. It fades in and stops in pause and on the results screens. **B** turns it off, **N** mutes everything. It is verified by tests for length, loop seam, loudness and pitch range; how it sounds has not been judged by a person yet.

**Survival atmosphere:** on top of the music the station makes sounds now and then, never as a constant drone: metal groans and distant bangs every 9 to 21 seconds, a harsh two-beep alarm every 14 seconds until the first system is repaired, electric crackle when you are near an active zero-gravity zone, a frightened heartbeat in the last 45 seconds of reserve (on top of the clock tick), breathing inside the helmet (faster as the reserve runs low), ventilation fans that wind down while the station is broken and spin up and whoosh once you repair it, a heavy sliding sound when a door unlocks and a dull clunk if you walk up to a locked one, and a steady hiss while a gas vent is open near you. All are generated in code, quiet, and switched off by **N**. They have no effect on the rules.

**Quiet while you ask ORACLE:** with the ORACLE window open the station's noises and the clock tick stop (the reserve is paused anyway) and the music drops to a quiet background; while you hold **Hold to speak** all game sound stops, so the microphone hears only you. Everything comes back when you close ORACLE. The same pause of the station's noises applies to the puzzle panels and the manuals.

All sound is generated in code when the game starts (no audio files): no background hum or any continuous sound, only short effects: click on a correct breaker, hiss when a console opens, chime when a system is repaired, buzz on a mistake, rising notes on a win, a falling tone on a loss, footsteps, and a soft clock tick-tock once a second when the reserve is under a minute (twice as fast under 20 seconds). **N** mutes everything. Sound is feedback only; no rule depends on it.

Feel: a gentle head bob and footsteps while walking (each footstep sound plays when a foot lands: the head dips and the legs are at their widest), the view rises and fades in from black at the start of every shift or retry, the object you aim at glows and pulses smoothly, and consoles and breakers push in when pressed.

## The reboot code (a different kind of puzzle)

The four systems are "read a value, apply the rule". The last step is different: with all four repaired, the **reboot terminal** at the west end does not reboot at once, it asks for a **code**. Four pads, **A B C D**, each with its own colour and a letter (so colour is never the only cue), flash in a sequence. You repeat the sequence on the pads: **protocol A: in the same order; protocol B: in reverse order** (the panel does not say which; the manuals and ORACLE do, as with the other rules). The first showing is free and starts by itself; showing it again costs half a hint (10 s on Engineer). A wrong pad costs the usual wrong-answer penalty, starts the code again and shows the sequence again. The sequence is 4 pads on shifts 1 and 2 and one longer every second shift, up to 6. It is re-rolled on every retry. ORACLE explains the rule and never the sequence.

## The walk (corridor, doors and hazards)

The station is one long corridor (about 70 m) with the crew quarters, Power, Oxygen, Comms and Cooling rooms along it, 12 m apart (the optional Cryo Bay and the reboot terminal are at the far west end), so a shift is a real walk there and back.

- **Doors in order:** the Oxygen door stays locked until Power is repaired, the Comms door until Oxygen is repaired, and the Cooling door until Comms is repaired. Each shows what it needs and slides open when its system is repaired.
- **Two gas vents** (one between the quarters and Power, one between Power and Oxygen): a lamp above each is grey (quiet), amber (warning) or red (venting). Standing in venting gas costs 12 reserve seconds per second. Wait for grey. Each leak comes from a failed joint in a real pipe: two flanges pulled apart unevenly, some bolts missing and one hanging loose, torn metal in the gap, patchy frost and small icicles (the corridor's ceiling pipe; in the rooms, the Oxygen valve manifold and, in SURGE, a Cooling coolant line): during the warning it sputters in short hisses, while venting a white vapour jet sprays out (escaping gas cools as it expands, so moisture condenses, as in real station leaks) and a thin cold haze spreads through the zone and clears a moment after it stops. If you stand in it while it vents, the air around you turns white and misty, clearing again a second or so after you step out. A red warning light pulses while it vents, and the GAS word under the round beacon stays the same size on screen however close you are.
- **Hazards grow with the shift:** each later shift the gas vents are quiet 0.5 s less (to a floor of 1.5 s), vent 0.5 s longer (to 9 s) and spread 1 m further (to 10 m), and a wall switch keeps gravity on 1 s less (never under half its time). From shift 3 a **second zero-gravity zone** covers the corridor between Comms and Cooling, with its own two switches. Shift 1 is exactly as before. The notice at the start of a shift says "HAZARDS GROW", or "A SECOND ZERO-GRAVITY ZONE" on shift 3.
- **Repairs switch off hazards (hazards and puzzles affect each other):** repairing **Comms** restores gravity in the first zero-gravity zone for good, and **Cooling** in the second. Repairing **Oxygen** seals the corridor vent between Power and Oxygen. Two rooms also have **gas leaks right at their console**: the Oxygen room always, until Oxygen is repaired, and the Cooling room only while the reactor state is SURGE, until Cooling is repaired. A leak is kinder than a corridor vent (3 s longer quiet spell, 60% of the venting time) and has a warning sign and a lamp. So the walk back to the reboot terminal is safer than the walk out. One notice names the repair and everything it switched off.
- **Zero-gravity zone** (between Oxygen and Comms; the second one, from shift 3, is between Comms and Cooling): a violet haze with faint glowing specks drifting upward where the gravity generator has failed. You can walk in, but you float: a little slower than walking, with a short glide after you let go. **WASD** moves you level as usual, **Space** floats you up and **Shift** floats you down (both can be changed in Settings), and when the zone first catches you the astronaut lifts off the floor to a hover height (about 0.6 m up) and swims: the body lies flat, head forward, the legs kick and the arms take turns reaching forward. Nothing pulls you up or down after that, so you hover where you stop. Every second inside costs reserve (2 s on Engineer). The **wall switch** on the entry (west) side (press **E**) restores gravity for 10 seconds; the haze flickers before gravity fails again, and it waits while anyone is inside.
- **ORACLE costs time:** every question asked to ORACLE costs reserve time: 5 s on Rookie, 10 s on Engineer and 20 s on Survivor (never the last second). The manuals (**M**) and the hint button's own 20 s cost are separate; the manuals are free.
- Hazards use the shift's real reserve and are not counted as puzzle mistakes. They start in a fixed state each attempt, so a retry plays the same walk.
- **Waking up in bed:** a new run starts with you lying in the lower bunk, eyes shut, looking up at the bunk above. Your eyes open, you blink, sit up, turn toward the room and stand, facing the door, about 6 seconds in all, with a pulsing red alarm. Movement, looking and interacting are locked until you are up; a key press skips it after 2 seconds. Only the very first shift of a run does this: after a shift, or on a retry, you are already awake and simply fade in standing by the bunk.

Not tuned yet: made harder after a friend found it easy (shorter reserve, harsher gas, a zero-gravity zone that drains reserve, paid ORACLE questions). The new numbers were chosen by reasoning, not by playing; walking the corridor takes about 10 s one way.

## Look of the station

Everything is drawn in code (no image files):
- **Textures:** the walls are metal plating with dark seams and rivets, the floor is diamond tread plate and the ceiling is ribbed (`scripts/proc_textures.gd`). They are light grey and tint with each shift's colour theme, and they are mapped in world space, so every wall, long or short, has plates of the same size.
- **Lamps:** every corridor light has a lamp housing under it.
- **Props that say what a room is:** amber-lit cabinets in Power, banded gas tanks in Oxygen, server racks with rows of lights and a dish in Comms, and three glowing rings and two pipes round the reactor in Cooling (the rings turn cyan with the reactor when Cooling is repaired). Props stand along the side walls and never in front of a console or in a doorway.
- **Cost:** measured on this Mac (Apple M3, real window, `tools/perf_probe.gd`): 8.4 to 12.5 ms per frame in five views (5 December 2026), with up to about 1,530 draw calls in the busiest corridor view (1,715 meshes, 31 lights in the whole station). It has **not** been measured on a weaker laptop; if it is slow there, the first thing to do is merge the many plain boxes into fewer meshes.

## Window and full screen

The interface is designed at 1280x720 and scales with the window (Godot `canvas_items` stretch, aspect "expand"), so text, buttons and panels grow in full screen instead of staying small. The 3D view renders at the window's full resolution. Checked by rendering at 1280x720 and 2560x1440.

## Opening screen

A survival-style title screen drawn in code: drifting stars, a dark planet with a glowing rim, a satellite crossing the sky, a breathing red emergency glow, a flickering title, a blinking "LIFE SUPPORT FAILING" warning and a status panel with a draining oxygen gauge (decoration only). When the game window opens, a short typed intro plays first ("DAY 412 ... YOU ARE THE LAST ONE AWAKE."); any key or click skips it. It plays once per launch, not every time you return to the menu.

## Third person view and shift themes

**V** switches between first person (default) and an over-the-shoulder third person view with a friendly cartoon astronaut built from simple shapes (round white suit with orange trim, an oversized helmet with a teal mirrored visor, side lamps and a small antenna, chest straps and a control panel with buttons, a belt with pouches and a buckle, a small lilac backpack with two orange tanks, jointed arms and legs with shoulder, elbow, knee and ankle rings, flag, mission and name patches, big gloves and chunky boots). Only the camera changes: collision, reach and rules are identical. The camera is pulled in front of walls so it never clips, and the body is hidden when a wall squeezes the camera against it. **C** puts the camera in front of the character, looking back at its face (you can still walk, but nothing can be aimed at or used in that view). Your choice is kept across shifts and retries.

Each shift has its own colour theme (walls, floor, ceiling, haze and hub light): Midnight, Emerald, Ember, Orchid, Steel, then repeating. A retry keeps the shift's theme. Meaning colours never change: red is faulted, cyan is repaired. The theme name appears briefly at the start of the shift.

## ORACLE

Press **H** and ask, for example, "How do I fix the power breakers?". It shows the matching manual text (with ids) under every answer. It cannot see the values in your rooms and cannot change the game.

- **Rules and numbers are always answered exactly, in code, never by the AI** (header: *Exact answer from the manual*). Tell it what you read, e.g. "B1 is 277 V, B2 is 480 V, B3 is 208 V, B4 is 400 V, protocol B, restore mode, which first?" and it works out the flip order. Comms frequencies are calculated from the beacon count. If you name no protocol it shows both. This design is because the small AI model reversed orders and reused example numbers when tested.
- **Other questions** (scoring, what to do next, controls, retrying): *Basic Manual Mode* shows the matching manual answer (no setup needed). Say "hello" or "help" for topics, or "I am stuck" for first steps.
- **Optional:** with a local model through Ollama, those general questions can get a short written answer (header *Local AI*), checked by code guards. See `docs/OFFLINE_AI_SETUP.md`. Everything stays on your computer.
- **You can speak to ORACLE (optional).** Hold **Hold to speak** in the ORACLE window, ask, and let go: the question is turned into text offline by whisper.cpp and handled exactly like a typed one (same checks and cost). It needs a one-time install of whisper.cpp and a small model; see `docs/OFFLINE_AI_SETUP.md`. Without them the button is greyed out. This goes beyond the original scope, which left voice out.
- **ORACLE speaks.** Each answer and hint is also read aloud with your computer's own text-to-speech voice (offline, nothing to install on macOS or Windows; Linux needs speech-dispatcher). Only the answer is spoken, not the manual excerpts; units are said in words ("480 volts") and source ids are skipped. It follows the effects volume, stays silent when sound is muted (N), stops when you close ORACLE or ask again, and can be switched off in **Settings → Audio**. It is speech output only: you can type your questions, or speak them if whisper.cpp is set up (see above). The spoken text cannot change the game.

## How it is built

| Part | Files |
|---|---|
| Rules and constants (single source of truth) | `scripts/rules.gd` |
| Puzzles (seeded, pure data) and checks | `scripts/puzzle_generator.gd`, `scripts/puzzle_validators.gd` |
| Game state, reserve, win/fail | `scripts/game_manager.gd`, `scripts/score_manager.gd` |
| World, player, interaction | `scripts/station_builder.gd`, `scripts/player_controller.gd`, `scripts/interactable.gd`, `scripts/door_gate.gd`, `scripts/hazard_zone.gd`, `scripts/gravity_zone.gd`, `scripts/shift_theme.gd` |
| Sound and menu | `scripts/sound_bank.gd`, `scripts/theme_music.gd`, `scripts/menu_screen.gd` |
| UI and flow | `scripts/main.gd`, `scripts/ui_puzzle_panels.gd`, `scripts/ui_manuals_panel.gd` |
| Manuals and saving | `data/game_knowledge.json`, `scripts/knowledge_base.gd`, `scripts/save_manager.gd` |
| ORACLE | `scripts/assistant/` (retriever, logic, Ollama client, controller, panel) |

Everything is created in code from one tiny scene. Retrieval is plain keyword scoring (no embeddings, no server). The security boundary is in code: ORACLE output is only displayed.

## Tests

```
./tests/run_all.sh        # needs `godot` on PATH
```
39 headless test files, over 1,450 checks, all passing at the time of writing (see `docs/TEST_REPORT.md`). A few tests print an ERROR/WARNING on purpose.

## Changes since the original spec

- **Protocol A/B (added after playtesting):** the spec had one fixed rule set, so once learned the manuals and ORACLE had nothing left to teach. Every shift now runs under protocol A or B, which changes the Power order, the Oxygen table and the Comms formula. The protocol is shown in the checklist but is not given to ORACLE.
- **Mission briefing:** the intro card is now a short story and no longer lists the rules.
- **Escalating shifts and run total (added after playtesting):** reserve drops 45 s per shift (down to a floor that depends on the level), the run total adds the shift scores, and the best run is shown on the menu until the game quits. The spec had identical shifts.
- **Guided first shift and protocol board:** shift 1 is always Protocol A with a "what to do next" line; a big sign in the crew quarters shows the protocol.
- **The walk (added after playtesting feedback):** the compact hub became a bedroom start, a long corridor, far rooms, doors that unlock in order, and gas and spark hazards (see "The walk").
- **Redesigned look (after playtesting feedback):** every door has a header sign, a frame and a light that turn from red to cyan when its system is repaired; two matching boards flank the middle door (the protocol, and how to get help); each room has a tinted floor and a ceiling strip, and the room lights up (bright cyan strip and floor) when repaired; the hub light flickers, and under a minute of reserve the station pulses red with a red screen-edge vignette (visual only, rules unchanged); breaker ratings are printed on the breakers; each room has one tidy display panel; the reboot terminal is labelled and turns cyan when ready.
- **Visual polish (added later):** generated wall, floor and ceiling textures, lamp fixtures and room props (see "Look of the station").
- **The reboot code and hazard links (added later):** a memory-and-rule puzzle at the reboot terminal, and repairs that restore gravity and seal vents and leaks (see "The reboot code" and "The walk").
- **Adaptive difficulty (added later):** a fixed, rule-based adaptation of the next shift to how the last one went (see "Adaptive difficulty").
- **Settings and accessibility (added later):** volume sliders, mouse speed, key rebinding, colour-blind cues and sound captions (see "Settings and accessibility").
- **Modifiers (added later):** Blackout, Hardcore and Speedrun switches on the menu (see "Modifiers").
- **Cryo Bay (added later):** an optional room with the sleeping crew and four story logs (see "The Cryo Bay").
- **Hazards that grow (added later):** vents and gravity switches get harsher each shift, and a second zero-gravity zone appears from shift 3 (see "The walk").
- **Fourth system, Cooling (added later):** a reactor room past Comms with a CORE TEMP and a REACTOR state; the coolant flow is a formula that differs by protocol, and the core cools from orange to cyan when repaired. Reboot now needs 4/4.
- **Hints:** ORACLE's Get a hint button costs reserve time (20 s on Engineer). The hint is computed by the game, not the AI.
- **Harder walk (after a friend found it easy):** a zero-gravity zone drains reserve until a wall switch restores gravity, gas is harsher, and ORACLE questions cost reserve time.
- **Levels:** a Rookie / Engineer / Survivor selector on the menu (you pick a level before Play turns on) changes the reserve, hazards, help costs and score (see "Levels").
- **Sound:** a survival soundscape and a two-layer theme song that gets more tense with danger (see "Sound and feel").
- **Look:** a cartoon astronaut character (third person, **V**, and a front view, **C**), a proper bunk bed, and a station look with windows onto a planet, ceiling pipes, ribs and floor guide lights.
- **Waking up:** you wake in bed only on the first shift of a run; later shifts and retries start you already awake.
- **Smoother play:** anti-aliasing, a soft glow, and acceleration on movement.

## Developer launch option

`godot --path . -- --shift=3` starts a new game on shift 3 (any shift from 1 to 99), so the later, harder shifts can be tried without winning the earlier ones. It is not shown anywhere in the game.

## Developer tools

`tools/screenshot.gd` renders the station from several viewpoints to PNG files (needs a real window, not `--headless`):
```
godot --path . -s res://tools/screenshot.gd -- /path/to/output/folder            # as it starts
godot --path . -s res://tools/screenshot.gd -- /path/to/output/folder repaired   # all systems repaired
```
Others in `tools/` (all need a real window): `settings_shot.gd` (the Settings window, the gas word, the captions), `panel_shot.gd` (the reboot code panel mid-flash), `perf_probe.gd` (frame time and draw calls), `menu_shot.gd` (the main menu; add `plain` to skip the intro), `avatar_shot.gd` (the astronaut from the front, side and back), `float_shot.gd` (the hovering and swimming poses in zero gravity), `wake_shot.gd` (the wake-up in bed as numbered frames; add `third` for the third-person view or `intro` to keep the first-launch card), `gas_shot.gd` (each gas leak quiet, warning, venting and just after), `audio_probe.gd` (prints how loud the game is with and without danger), and `export_theme.gd` (saves the theme song as a WAV).

## Known limitations

- The local model (qwen2.5:1.5b) was tested headless with real questions, not by a person in the game window. It is used only for general questions, because it got puzzle rules wrong in testing (see `docs/TEST_REPORT.md` 2a). Its wording on general questions can still be off.
- A Windows build was exported on the Mac (5 December 2026) but has not been run on a Windows computer.
- Fog, wall display plates and the Main Menu / Manuals / ORACLE windows have not been checked by a person in a window.
- Frame rate was measured only on the development Mac (Apple M3, 8.4 to 12.5 ms per frame); it is not measured on a weaker laptop or on Windows. Sound effects are simple generated tones (see below), and how they sound has not been judged by a person yet. One fixed station layout; only the puzzle values change.
- Saved with Godot 4.7.2; older Godot 4 versions are untested.
- Windows: the engine search also finds `whisper-cli.exe` in a `Release` folder inside `whisper` (how the whisper.cpp Windows zip unpacks); this is tested with a fake file, not with the real engine on Windows.
- Voice questions were tested end to end only on the development Mac (with a recorded sample, see `docs/TEST_REPORT.md`); Windows is untested.
- ORACLE's voice was heard on the development Mac (the macOS voice "Samantha"); Windows and Linux voices are untested.

## Licenses

All code and text are original to this project. One optional third-party asset pack is included, the CC0 Kenney Space Station Kit (`assets/`); the game runs without it. Godot is MIT licensed. See `LICENSES.md`.
