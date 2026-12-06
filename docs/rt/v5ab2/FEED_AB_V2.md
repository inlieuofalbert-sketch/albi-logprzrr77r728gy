# Feed A/B v2: Polite Little Diner as the provisional rat-left default, plus a readable defensive hold

This is an isolated build. Branch `feed-ab-pld-v2`, from `feed-ab-pld-v1` (9f38ea2).
- Windows launch: `D:\MagicalGardener\builds\albi_feed_ab_v2_windows\Play_FeedAB_v2.bat`.
- Test save: `%APPDATA%\AlbiMustEat_FeedAB_v2` (repo test paths: `user://rt_v5ab2_test/`).

## Changes
- **Default feed is AUTO.** Polite Little Diner on the authored rat-left route; v5 as the fallback for roach and the other sockets. This is set by `rootvine.default_feed` and `rootvine.pld_routes` in `data/rt_balance_v5ab.json`.
  - F7 cycles AUTO → A v5 (all routes) → B PLD (all routes, review) → AUTO, for the next grab.
  - A meal keeps its style through holds, releases, regrabs and save/load.
- **Readable defensive bite during a held close-up** (from the Defensive Hold pack). If Albi bites while the close-up is held before his mouth opens on the prey (body frame < 40):
  - The 24-frame defensive bite (`art/rootvine_v1/shared/defensive_bite.png`) plays once on his body. The mouth track is hidden, and the roots and prey stay on the held frame.
  - The simulation keeps the meal on that frame until the bite finishes (`bite_recover_ticks` 24), even if the attacker dies to it. The close-up then resumes from the same frame on the next tick.
  - A tough attacker gets a readable bite on every hit, and the close-up never leaves the held frame.
  - The corpse stays where it is, and the single payout at prey clear is unchanged.
- Captures: `busy_rat_left_defensive_bite.png` and `busy_rat_left_defensive_hold.mp4` (x1, three Sprouts attacking, extra traffic), and `roach_comparison_gameplay_size.png` (v5 fallback vs PLD retimed, at the mid-pull and mouth-entry beats). All are at the build's 960×540 window size.

## Checks (Linux, xvfb/llvmpipe; nothing was launched on Windows)
- `v5ab2_checks`: 35/35. Each item ran under AUTO (PLD rat-left) and forced v5.
  - Defaults per route.
  - Defensive bite mid-pull: 24 frames over the held frame, the hold survives the attacker's death, the close-up resumes from the held tick, same style, same corpse position, one payout at prey clear. Checked with normal and Quick Chew.
  - A tough attacker.
  - Release during the hold: zero payout, the corpse stays on the staging grip, a regrab keeps the same style and pays once.
  - Save/reload during the hold: bite frame, held tick, style and corpse position all restored; pays once.
  - Roach under the v5 fallback.
  - A bite after the mouth opens: logged as an open issue.
- `v5ab_checks`: 33/33 (F7 test updated for the 3-way cycle).
- `v5_checks`: 43/43.

## Open
- **After the mouth opens** (PLD from about tick 51, v5 from frame 40), a bite still holds the meal but isn't drawn. Albi freezes with his mouth on the prey. The Defensive Hold pack locks the bite out at that point; adopting that rule is a gameplay change for Will to decide. In the first busy take, an attacker arrived at PLD tick 71, inside that window.
- **The defensive bite ignores species:** roach and rat use the same art.
- **Roach under PLD is retimed reuse, not authored.**
