"""시뮬 결과 요약: python tools/sim/summary.py sim_out/폴더 [...]"""
import csv, sys, collections
for d in sys.argv[1:]:
    rows = list(csv.DictReader(open(d + "/runs.csv")))
    n = len(rows)
    c = collections.Counter(int(r["wave_reached"]) for r in rows)
    avg = lambda k: sum(float(r[k]) for r in rows) / n
    print(f"{d}: wins {sum(int(r['won']) for r in rows)}/{n} buy {avg('avg_buy_s'):.1f}s evo {avg('evo_min'):.2f}m "
          f"alive_max {max(int(r['max_alive']) for r in rows)} (avg {avg('max_alive'):.0f}) step {avg('ms_per_step'):.3f}ms deaths {sorted(c.items())}")
    causes = collections.Counter()
    for r in rows:
        if r["won"] == "0":
            for part in r["death_cause"].split(" x")[0:1]:
                causes[part.split()[0] if part else "?"] += 1
    if causes:
        print("   causes", causes.most_common(5))
