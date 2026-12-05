# Sunlight-specialist test v1 (isolated, experimental)

Branch `sunlight-specialist-test` (from `main`). Catalog 77.14 and 77.15; Will chose option A (sunlight
produces food) on December 5, 2026. Every number is experimental (`data/rt_sunlight_test_v1.json`).

**Scope label: this validates sunlight production only.** Defending B1F's supply cannot be validated until
the 10-HP rooted clone and connection-loss behaviour exist. Feed-runtime-v2 questions stay open.

## What exists
- `RtSim.enable_sun_test()` switches the test on; nothing runs without it. `rt_play_checks` produces a
  byte-identical report to `main`, and with the test switched on but no Sprout planted, 4 seeds x 2 policies
  x 240 s match the normal game exactly.
- B1F gets 3 placeholder sunlit patches; Albi is in shade; B2F has none. Two patches are inside Albi's own
  creep, one (376 from the heart) only connects through another plant's creep.
- Sprout (3 food, +1 per sunlight plant; grows 5 s; no attack) -> Evolve: Sunfan (3 food; regrows 6 s).
  Outside a lit patch the button stays visible and disabled: "Sunfan: Requires sunlight".
- A Sunfan makes 0.1 food/s only while grown, inside a lit patch and connected to the heart through the
  creep. Disconnected or shaded it idles; nothing withers in darkness. On a garden floor it keeps producing.
- Scene `scenes/rt/sun_test/SunTest.tscn` (subclass of the prototype; the prototype scene is unchanged).
  Placeholder art: the existing sprout sprite; the Sunfan is the same sprite tinted warm with a fixed fan.

## Checks
`tools/rt/sun_test/sun_checks.gd`: 20 ok, 0 failures (headless). Engine render: `tools/rt/sun_test/sun_screenshot.gd`.

## Hunting vs passive income (`tools/rt/sun_test/sun_measure.gd`, 5 seeds, 240 s, B1F, bots)
See `sun_measure_v1_summary.txt`. Three Sunfans make about 17-18 food per minute, close to all hunting
income (about 19-25 per minute). Mixed strategies (defence first, then Sunfans) earned the most and
survived every seed. Sunlight-only bots earned less but also survived, because an existing rule let a wave
stall: a roach chewing plants outside Albi's reach keeps the wave open, so no new prey arrives while the
Sunfans keep paying. That loop is the "waiting" risk, and it is a rules question, not fixed here.
