ALBI MUST EAT - DEFENSIVE BITE BODY CLIP v1 - INTEGRATION PREVIEW
24frames at60fps,400ms. Transparent80x56cells,8x3atlas. Reuses and retimes existing Albi feeding-body poses; no new PixelLab generation, zero credits. This is a provisional body-bite interpretation, not a new attack drawn by PixelLab. It retains some feeding recovery expressions; judge whether the snap reads as defensive before approval.

IMPORT
Place at res://art/albi_defensive_bite_v1/ for body_bite.tres. Replace the BODY track temporarily; do not draw a second Albi on top. Origin(179,128), native480x270, integer2x preview. The holding clip's rear/prey/front tracks keep their own advancing clock. Mouth-front is empty during this held-pose preview. Do not replay or reset the holding animation when the bite starts or ends.
Holding kit dependency: https://drive.google.com/file/d/1EcmNIvjogqFOhVM8Ti26_QMN2arxwgtP/view
Preview bites occur at400ms and1400ms while the hold advances continuously. Rat and roach remain separate and never disappear. No attacker is depicted; this demonstrates independent body motion only, not combat hit detection.
No damage, swallow or food callback is included. Simulation owns all combat/food decisions. Do not infer attack balance or timing from this art clip. Existing captured enemy must not be consumed by a defensive bite.

BOUNDARY
Only the completed-grip holding pose is demonstrated. Arbitrary mid-pull interruption and phase-aware resume into feeding remain unfinished. No gameplay project files changed. This package does not implement Godot interruption logic. Not tested in Godot; previews composed locally. First and last body frames checked against held idle in manifest.json.
Body artwork and map reused unchanged in appearance; timing and compositing authored locally. Original assets preserved.
