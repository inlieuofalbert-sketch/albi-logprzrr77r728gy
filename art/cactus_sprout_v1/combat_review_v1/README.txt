ALBI MUST EAT — SPROUT COMBAT SET REVIEW v1 — December 5, 2026
Zero new generation cost. Existing idle, rightward jab, hurt and combat death gathered into one isolated Godot review. This does not mark the set approved or integrate it into the game.
Four top panels repeat each action for comparison at native size and enlarged. Lower sequence: idle, attack, idle, hurt, idle, death, then held remains. Top-panel resets are review behavior only; production death never loops or returns to idle.
80x56 cells, local anchor (61,38), 8-column atlases. 480x270 native viewport, exact 2x output, nearest filtering. Static B1F v6 context. All sprite pixels are copied unchanged from their source packages; only resource paths renamed to remove legacy filename ambiguity.
idle.tres: idle, 16 frames at 10fps, loop.
attack.tres: melee_right, 16 frames at 30fps, one-shot.
hurt.tres: hurt, 17 frames at 40fps, one-shot.
death.tres: death, 17 frames at 20fps, one-shot, hold final.
Provenance: idle, hurt and death use PixelLab generation with documented cleanup. Attack is a manually authored arm-nub jab using the PixelLab ready reference; its attempted PixelLab animation was rejected. See source manifests for job IDs and prior costs.
ART DIRECTOR REVIEW
Idle is suitable as a first gameplay candidate. Preserve its restrained motion.
Attack needs a stronger readable contact silhouette before directional expansion: recommend a compact body compression, sharper arm extension and quick recovery, while retaining the short-range identity. Current right-facing jab is provisional.
Hurt is suitable for integration review, but repeatedly restarting it would look like a permanent blink. Simulation damage must remain independent; test visual throttling without granting invulnerability or adding stun.
Death is visibly distinct through its sideways collapse. Keep the held end pose; no automatic return to idle. It is combat death only, never triggered by darkness. Integer per-frame centering can still produce contour shifts, so judge at native size.
Transitions share the ready reference at clip starts. Idle can be interrupted on a non-neutral breathing pose, so not every transition is pixel-identical. Test immediate visual interruption in real combat; never delay damage or death to wait for a prettier animation boundary.
Do not call this a complete directional set. Growth transitions, sleep overlays, additional attack directions and specialist evolutions remain queued.
CLAUDE HANDOFF
Import into a versioned isolated test first. Keep main baselines and Albi feeding tracks intact. Use manifest timings, simulation-owned damage and death, and avoid awarding anything from playback. Test native-size readability during a wave, arbitrary idle interruptions, repeated hits, attack interruption and death priority. No main game files were changed here.
