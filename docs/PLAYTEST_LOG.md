# Playtest log

One entry per test session. For outside players, record what they **did** (confusion, boredom, restarts), not just what they said.

---

## 2026-12-01: Claude tests the untested 11/30 build (week 1)
**Build:** `baseline-2026-12-01` (still the Magical Gardener prototype: Will as hero, Grove Heart).
**How:** Godot 4.7.2 editor, F5, embedded game window. One minor surge started with Ctrl+F10 (3 waves, 15 rats + 1 armored roach).

### Works
| Feature | Result |
|---|---|
| Planting from the hotbar (keys 1–6 and clicking slots) | ✅ Ghost + range ring, cost deducted, "(sprouting)" label, unaffordable slots grey out |
| Creep Bloom | ✅ Placed inside creep, creep spreads (message "A Creep Bloom spreads the garden.") |
| Plant menu | ✅ Upgrade (shows cost, greys out when unaffordable), **Move** works, **Uproot** refunds 50% (+13 for a 25-cost cactus) |
| Grove Heart menu | ✅ Mutate / Breed (disabled) / Graft |
| Auto Seed Shot | ✅ Will auto-targets and shoots vermin in range; killed an Armored Roach without input |
| Defenders | ✅ Needle Spitter killed rats ("absorbed flesh: +1 Biomass") |
| Pathfinding | ✅ Rats and roaches reached the garden from **both** sides; none seen stuck. Click-to-walk fine |
| Surge flow | ✅ 3 waves → Surge Report → Collect |
| Errors | ✅ No runtime errors. 13 GDScript **warnings** (shadowed variables, an unused parameter, an integer division) to clean up later |

### Problems found (ranked)
1. **The creep (Albie's territory) is invisible in normal play.** It only shows while placing a plant. This breaks pillar 2 ("your territory is your body"): it should always be visible, subtly.
2. **The visible creep is bigger than the plantable area.** Clicking just inside the visible edge is refused ("Plant inside the glowing garden zone"). The patch is drawn at about 2.3× the creep radius; art and rules must match.
3. **Root severing makes plants go "inactive" in confusing ways.** A vermin bit the Creep Bloom's root, and a Cactus Brute standing right next to the Heart went dark and stopped fighting. The fix lives in "Garden Edit, tool 3". This old network system should be cut or made obvious (scope freeze).
4. **Vermin are hard to see.** Rats are tiny at game scale (36 px at 1080p) and blend into the floor. They need a bigger size, an outline or a contrast boost (also an art-direction-B rule).
5. **The ghost of a ground plant is hard to see** over the vines (only the ring reads). It needs a stronger tint or an outline.
6. **Old systems still show up:** Nature currency, Nature in upgrade costs, F7–F9 spells, and a Surge Report listing graft parts, materials and "Garden Edit". These come out in the scope freeze / Biomass-only work.
7. Grove Heart menu panel has empty space under its buttons (layout).
8. Placement mode ends after each plant. Consider keeping the seed selected (TD convention) or Shift to repeat.

### Not checked yet
- Seams across the whole B1F and B2F (the section played looked clean).
- Heart pulse reduction (looks calm, not measured).
- Floor travel / boss after these changes (tested before 11/30).

---

## 2026-12-01 (later): Claude tests the scope freeze
**Change:** `data/scope.json` switches off six parked systems (`scripts/data/scope.gd` reads it).

| Check | Result |
|---|---|
| Game starts, no errors | ✅ 0 errors; F7–F9 slots are now empty (spells off) |
| E (Garden Edit Mode), L (Root Nursery) | ✅ Nothing opens |
| Grove Heart menu | ✅ Just "HP · the heart of the garden: keep it alive", no Mutate/Breed/Graft; the empty space is gone too |
| Root severing | ✅ A full surge with a Creep Bloom root: the root stayed green, no "Roots severed" in the report |
| Stairs to B2F (parked) | ⚠️ **Not verified:** Will couldn't walk into the stairwell at all (click-to-move does nothing there; WASD stops at the railing). Travel is parked anyway, but this looks like a **regression from the 11/30 pathfinding / walk-area clamp**; it may be the same thing that blocks vermin on the east side. Logged for the walk-area pass |

New problem to add to the list:
9. **The stairwell area on B1F isn't walkable for Will** (see above).
