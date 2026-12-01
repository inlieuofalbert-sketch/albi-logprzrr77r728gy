# CLAUDE.md — rules for working on Albie Must Eat

You are helping Will build **Albie Must Eat**, a roguelite tower defense in **Godot 4.7.2** (Forward+, GDScript) to sell on Steam. You play Albie, a carnivorous monster plant who eats his way up from the sewers to the city. Pitch: *You don't build an army. You grow one. And every soldier is you.*

## Sources of truth (in this order)
1. **Locked_Decisions_v1**: every design decision (31 items). It wins over everything else.
2. **Production_Plan_v1** (v2 content): the approved December plan and the process.
3. **Mutation_System_v1**: mutation paths, demo pool and rules.
4. In this repo: `docs/GAME_DESIGN.md` (one-page summary), `docs/CURRENT_MILESTONE.md`, `docs/PARKING_LOT.md`, `docs/ASSET_LICENSES.md`.

Items 1–3 live in the claude.ai Project "Godot 4 Game". `docs/README.md` and `docs/BUILD_STATUS.md` describe the pre-pivot "Magical Gardener" build: useful for how the code works, **not** for design.

## Standing rules
- Work **only on the approved task**. One task at a time.
- **Inspect before changing.** Modify rather than replace. No unrelated refactors. No new mechanics without Will's approval.
- New ideas go to `docs/PARKING_LOT.md`, not into code.
- **Balance numbers live in data** (Godot Resources / JSON), including mutation pools and offer odds. Not buried in code.
- **Nothing counts as done until it has been run in the game.** Claude tests every task in-game (computer use) before calling it done; Will plays and approves at weekly milestones.
- Every task ends with: **1. summary · 2. known limits / regression risks · 3. exact in-game test steps · 4. proposed commit message.**
- Flag unnecessary complexity and offer the simpler option.
- AI is a fast junior implementer, not the designer. Will owns design, taste and cuts.

## Git
- Commit small; one task = one commit (or a few). Tag milestones (`baseline-2026-12-01`, `week1-done`, …).
- Never commit `screenshots/`, Godot binaries, `.godot/` or exports (see `.gitignore`).
- `.gitattributes` stores files byte-for-byte (`* -text`): don't add line-ending conversion.
- Commit messages end with the attribution lines the session asks for.

## Art and assets
- Look B, "light from above": dark, grimy sewer; cold light shafts through ceiling grates (an **overlay layer**, not painted in); muted backgrounds; high-contrast characters with dark outlines. Reference: `assets/environment/concept/art_direction_B_light_from_above_v1.png`.
- Albie's master sheet: `assets/characters/albie/concept/albie_master_v1.png`. Keep the petal ruff, eye stalks, bloom vines and spotted head; **no pot, never coming out of a pipe**; never name inspirations in prompts.
- AI-made pieces (ChatGPT plates and sprites, PixelLab, AI audio): log **every** asset in `docs/ASSET_LICENSES.md` (source, tool, date, terms, edits). Originals go in a `source/` folder next to the game-ready file.
- Tunnel plates keep the current layout (wide walkway in front, water behind); sections must join cleanly in any order (`tools/seam_fit.py`).

## Working on Will's PC
- The project lives at `D:\MagicalGardener` on Windows.
- If a shell on the PC is available, use git there directly. Otherwise stage files into the container, edit, commit back, then **re-stage and check** (device commits can go stale: re-commit with `expectedMtimeMs`; PNGs get re-encoded, so compare pixels, not bytes).
- Run the game: open `project.godot` in Godot 4.7.2 and press F5 (main scene `scenes/main/Main.tscn`).
