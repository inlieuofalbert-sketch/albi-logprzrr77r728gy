# Albi Must Eat: Sprout-first dock v4 (catalog 77.37)

- **Branch:** `sprout-dock-v1`, built from upgrade grid v3 (`upgrade-grid-v1` @ `242e5fc`). Feeding, the upgrade grid, continuous encounters and floors carry over unchanged.
- **Windows build:** `D:\MagicalGardener\builds\albi_sprout_dock_v4_windows\Play_SproutDock_v4.bat`.
- **Test save:** `%APPDATA%\AlbiMustEat_SproutDock_v4\rt_v4_test\`.

## What runs

| Piece | File |
|---|---|
| Rules | `scripts/rt/v4/rt_sim4.gd` (RtSim4 extends RtSim3) |
| Balance | `data/rt_balance_v4.json` (adds `bulb_evolve`) |
| Dock + Evolve tray | `scripts/rt/v4/redesign_hud4.gd` |
| Game | `scripts/rt/v4/redesign_game4.gd`, scene `scenes/rt/v4/RedesignGame_v4.tscn` |
| Bulb art | `art/bulb_v1/` (77.37 pack: 7 growth frames, atlas, mature sprite, manifest) |
| Pack + concept | `docs/art/reference/dock/` |

## Dock and trays

**Bottom dock** (native 480×270, exact 2×):

| Position | Contents |
|---|---|
| Left | Mage Mana bar, H NATURE HEAL |
| Centre | the selected plant's live sprite, name and growth state (SLEEPING x %, READY, GROWING x % / SLOT HELD, MATURE / +2 CAPACITY) |
| Right | 1 PLANT (live cost; disabled with the reason when full), E EVOLVE, U UPGRADES |

The old action strip, the separate Mage Mana island and the plant inspector are folded into the dock and tray.

**Evolve tray** (E): opens above the dock on the right, clear of Albi. It shows the selected plant and its relevant forms, each with its live cost or the real lock reason. Clicking a card evolves; G still grafts.
- **Grown Sprout:** Bulb, Cactus Tank and Suncabbage. Dew Cup once water is discovered or the Sprout sits by a source. Mana Wick on a floor with a deposit. Needle once earned.
- **Tank:** Padwall, Hookrib and Thornjaw with their energy mixes.
- **Seedling:** "Still a sleeping seedling."

**Upgrade grid** (U): the approved 77.34 grid, moved to native x 262 so Albi stays visible.

**Rules for both overlays:**
- Only one of the tray and the grid is open at a time; opening one closes the other.
- Neither pauses combat.
- Esc closes either.
- With nothing selected, E selects the newest grown plant.
- **Selection ring:** a pulsing gold ring on the floor under the selected plant.

## Plant and Bulb rules

- **Plant** makes only a common Sprout on legal creep. Direct Bulb planting is gone: key 2 is retired, and `plant("bulb")` is refused with a pointer to Evolve.
- **Bulb evolution** works on a grown Sprout that isn't mid-graft, and is legal at full capacity.
  - **Cost:** 6 Morsels, charged once.
  - **Unchanged:** unit id, position and root links (the plant record is mutated in place; the supply tree is identical before and after).
  - **HP:** scales from the Sprout's fraction to the Bulb's 12.
- **While growing** (`bulb_p` 0 → 1 over 6 s; Quick Nursery shortens it):
  - keeps the Sprout's slot, so 3/3 stays 3/3;
  - keeps its full creep and vine reach;
  - **does not attack** (my decision: it is busy growing);
  - can be targeted and killed.
- **At simulation maturity** (the `bulb_mature` event): it frees its slot and adds +2 capacity, so 3/3 becomes 2/5. It is granted once (stat `bulb_grants`).
- **When a Bulb dies:**
  - a mature Bulb removes its +2;
  - a growing Bulb removes nothing, because it never granted any;
  - other plants always stay;
  - fresh planting is blocked while over cap.
- **Mature support Bulb:** no melee attack.
- **Old saves:** Bulbs planted directly in v3 saves have no `bulb_p` field and keep their old rule: a mature one gives +2, a growing one grows on its seedling timer and gives +2 once. A v3 save loads with the same readout.

## Art

- **Bulb frames:** 80×56 at pivot (61,38). They play once at 0.08 s per frame (frames 0–6), hold the last pose while the simulation grows the Bulb, then switch to the mature sprite on the simulation's maturity. A pink progress ring shows growth.
- **Status:** integration candidate (77.37 says "not wired"), so the Bulb is captioned "Bulb (candidate art)" when selected.
- **Other forms:** the Tank, Needle, Dew Cup and Mana Wick tray previews reuse the tinted sprout frame (stand-ins). The dock and tray use the pack's reused frames and icons; the Mage Mana and Nature Heal treatment is still interim.

## Balance (provisional)

- **Bulb:** 6 Morsels and 6 s (sheet pilot values); +2 capacity.
- **Inherited:** everything from v3.

## Tests

- **`tools/rt/v4/v4_checks.gd`:** 44 ok, 0 failed. Results in `v4_checks_result.txt`. They cover:
  - Plant → grown Sprout → Bulb at 3/3 during active combat, through the dock keys and the tray card;
  - one charge, the same id, position and supply tree, 3/3 → 2/5 with one grant;
  - growing and mature Bulbs never attacking;
  - save and reload mid-growth: still one charge, one grant after reload, 2/5;
  - mature Bulb death 5/5 → 5/3 with planting blocked and nobody else lost; growing Bulb death changes nothing;
  - v3 legacy saves with mature and growing Bulbs;
  - tray and grid exclusivity, both fitting at native size, clearing Albi, and no text below the HUD minimum;
  - live costs and reasons in the tray;
  - Nature Heal with either overlay open;
  - grid purchases;
  - the frame sequence 0–6 then idle;
  - Quick Nursery.
- **Regressions:**
  - v3_checks: 54/54, covering feeding phases, payout and the upgrade grid.
  - v2_checks: 84/84, covering continuous arrivals.
  - feed_v2_checks: 27/27.
- **Capture:** `albi_sprout_dock_v4_flow.mp4` and `captures/`, from the normal scene driven by keys and clicks.
- **Packaged file:** the Windows pck self-test passes on Linux. It was **not launched on the Windows PC**; computer use can't operate File Explorer there.

## Polish pass v4.1 (same branch, Dec 5 2026)

- **Plant at capacity.** 1 PLANT stays visible, shown disabled. Hovering it or giving it keyboard focus (Tab) shows "At capacity. Evolve a Sprout into a Bulb." Pressing 1 shows the same hint. When something else blocks planting, the hint shows that reason instead (e.g. "Not enough Morsels (4 needed).").
  - The dock hint is a small panel above the dock. Native tooltips never appear on keyboard focus, so the dock doesn't use them.
  - Tab and Shift+Tab move focus across the dock buttons.
  - A mouse click no longer leaves focus behind, so Space still pauses.
- **Accepting a conversion closes the Evolve tray.** The transforming plant stays selected.
  - The dock reads "Bulb growing  NN%" while it grows, then "Mature · +2 capacity".
  - EVOLVE is disabled for a mature Bulb with no further branch. Its hint reads "No further evolution.", and E shows that hint instead of opening an empty tray.
  - A mid-growth reload (F9) keeps the selected plant.
- **Capacity readout.** The Sim's capacity reason now reads the same as the hint; the short-of-Morsels reason says Morsels.
- **The Sprout tray still has three cards** (Bulb, Tank, Suncabbage).
- **Checks.** v4_checks are now 66/66 (headless xvfb on Linux). The new ones cover:
  - hover, focus and key-press hints;
  - the other-reason case;
  - the tray closing on accept;
  - the dock texts;
  - EVOLVE disabled at maturity;
  - a growing Bulb's death freeing its slot with zero grants;
  - 3/3 → 2/5;
  - a mid-growth reload;
  - Nature Heal with the tray or grid open.
- **Captures.** `docs/rt/v4/polish_captures/`, rendered through the normal game scene. Hover is simulated by emitting the button's mouse_entered signal; there is no real pointer under xvfb.
