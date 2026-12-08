# Plant forms v1: concept check (Will, 2026-12-07)

Concept sheet: `plant_forms_concept_v1.png` (Will, ChatGPT). Test sprites (concept downscaled to gameplay size, NOT
game art): `art/plant_concepts_v1/*_gameplay_test.png`. Check: `MAP_CONCEPTS=1` in `scenes/rt/v12/SewerMap.tscn`.

## Roles (Will's direction; mechanics not built yet, need approval + balance data before code)
| Form | Role | Test size (game px) |
|---|---|---|
| Ant nursery | produces ants that haul meals back to Albi | 30 x 28 |
| Ant nursery, evolved (visual direction to test) | bigger colony mound, two tunnels | 48 x 41 |
| Ice branch | slows prey, preserves bodies | 28 x 26 |
| Ice branch, evolved (visual direction to test) | crystal bowl | 46 x 44 |
| Wide Maw | feeds isolated branches at half Albi's yield | 40 x 37 |
| Compost plant | processes poor meals | 38 x 38 |

## Silhouette read at gameplay size (Albi's body is ~27 x 30)
- Shared leaf skirt + round body = strong family read with Albi. In pure silhouette the four round forms
  (nursery evolved, ice evolved, wide maw, compost) are close; their tops carry the identity (bulb cluster,
  crystals, petal crown, curled lid). Keep those tops big and high-contrast in the animation sets.
- Ant nursery: antennae + legs + mouth read clearly; the most distinct small silhouette.
- Ant nursery evolved: two tunnel mouths and the bulb crown read; it lost the antennae, so base -> evolved don't
  obviously relate. Direction to test: keep the antennae (or the shingled cap) on the evolved mound.
- Ice branch: weakest silhouette (a bumpy blob); crystals are only 3-4 px. Direction: crystals 1.5x taller.
- Ice branch evolved: brightest value on the screen (white crystals + frost rim); reads instantly, even at night.
  Good if "preserved bodies" should be findable; risk: it out-shines Albi. Consider a slightly darker frost rim.
- Wide Maw: fangs + open mouth read at size; petal crown separates it from the others.
- Compost: the curled lid gives the most unique silhouette of the set; mouth reads as a pitcher.
- Night: all six still read under moonlight; the ice forms stay brightest, the nursery evolved goes darkest.

## Next (needs Will's OK)
- Pick sizes, then animation sets per form (idle, act, hurt, die; 8-dir only if they move: ants yes, plants no).
- Ants: a separate hauler unit (small, 8-dir walk + carry).
