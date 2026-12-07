"""77.70: summarize run_bot.gd output: python3 tools/rt/v11/summarize_runs.py docs/rt/v11/run_<config>_<profile>.json ..."""
import json, statistics as S, sys, re, collections

ORDER = ["b1f", "b2f", "b3f", "b4f"]


def med(x):
    return round(S.median(x)) if x else None


def cause(why):
    if why.startswith("Albi ended"):
        return "Albi HP"
    m = re.search(r"the (.+?)( \((B\dF) garden\))? died", why)
    if not m:
        return why
    return ("garden plant (" + m.group(3) + ")") if m.group(2) else ("plant: " + m.group(1).lower())


def summarize(path):
    runs = json.load(open(path))
    cfg, prof = runs[0]["config"], runs[0]["profile"]
    out = {"config": cfg, "profile": prof, "runs": len(runs), "deaths": sum(1 for r in runs if r["dead_t"] >= 0), "floors": {}}
    for fid in ORDER:
        fr = [r["floors"][fid] for r in runs if fid in r["floors"]]
        clears = [q["clear_t"] for q in fr if q["clear_t"] >= 0]
        fails = collections.Counter(cause(w) for q in fr for w in q["fails"])
        seeds = [q for q in fr if q["seed_id"] >= 0]
        first_hit_before = [q for q in fr if q["first_check_t"] >= 0]
        contrib = sum(1 for q in first_hit_before if 0 <= q["first_plant_hit_t"] <= q["first_check_t"])
        heavy = [q for q in fr if q["first_heavy"]] if fid == "b4f" else []
        out["floors"][fid] = {
            "reached": len(fr), "cleared": len(clears), "clear_med_s": med(clears),
            "clear_range": [min(clears), max(clears)] if clears else None,
            "checks_med": med([q["checks"] for q in fr]),
            "fail_causes": dict(fails.most_common(6)),
            "gross3_med": med([q["gross3"] for q in fr if q["gross3"] is not None]),
            "upkeep3_med": med([q["upkeep3"] for q in fr if q.get("upkeep3") is not None]),
            "net3_med": med([q["net3"] for q in fr if q["net3"] is not None]),
            "pre_mature_losses": sum(q["pre_mature_losses"] for q in fr), "losses": sum(q["losses"] for q in fr),
            "seed_planted": len(seeds), "seed_matured": sum(1 for q in seeds if q["seed_matured"]),
            "seed_lost_young": sum(1 for q in seeds if q["seed_lost_young"]),
            "seed_alive_at_clear": sum(1 for q in seeds if q["seed_alive_at_clear"]),
            "first_plant_hits_before_check": "%d/%d" % (contrib, len(first_hit_before)),
            "first_plant_hit_med_s": med([q["first_plant_hit_t"] for q in fr if q["first_plant_hit_t"] >= 0]),
            "sluice_first": "%d/%d" % (sum(1 for q in heavy if q["first_heavy"] == "sluice_beetle"), len(heavy)) if fid == "b4f" else None,
            "sluice_before_120": "%d/%d" % (sum(1 for q in fr if q["sluice_before_120"]), len(fr)) if fid == "b4f" else None,
        }
    return out


if __name__ == "__main__":
    allr = [summarize(p) for p in sys.argv[1:]]
    json.dump(allr, open("docs/rt/v11/run_summary.json", "w"), indent=1)
    for r in allr:
        print("== %s / %s: %d runs, %d Albi deaths" % (r["config"], r["profile"], r["runs"], r["deaths"]))
        for fid, q in r["floors"].items():
            if q["reached"] == 0:
                continue
            print("  %s reached %d cleared %d med %ss %s checks %s | 3min gross %s upkeep %s net %s | losses %d (pre-mature %d) | seed planted %d, matured %d, lost before maturity %d, alive at clear %d | 1st plant hits before check %s (med %ss) %s %s | fails %s" % (
                fid, q["reached"], q["cleared"], q["clear_med_s"], q["clear_range"], q["checks_med"], q["gross3_med"], q["upkeep3_med"], q["net3_med"],
                q["losses"], q["pre_mature_losses"], q["seed_planted"], q["seed_matured"], q["seed_lost_young"], q["seed_alive_at_clear"],
                q["first_plant_hits_before_check"], q["first_plant_hit_med_s"], ("sluice first " + q["sluice_first"]) if q["sluice_first"] else "",
                ("sluice<120s " + q["sluice_before_120"]) if q["sluice_before_120"] else "", q["fail_causes"]))
