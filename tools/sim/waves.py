"""웨이브별 평균: python tools/sim/waves.py sim_out/폴더"""
import csv, sys
w = list(csv.DictReader(open(sys.argv[1] + "/waves.csv")))
print("wave n  lvl  hpmin  danger%  alive_end  kills  scrap  buys  dps")
for wave in range(1, 21):
    ws = [r for r in w if int(r["wave"]) == wave]
    if not ws:
        continue
    n = len(ws)
    a = lambda k: sum(float(r[k]) for r in ws) / n
    print(f"{wave:4d} {n:2d} {a('level'):5.1f} {a('hp_min_pct'):5.0f} {100*sum(float(r['hp_min_pct'])<70 for r in ws)/n:7.0f} {a('alive_end'):9.1f} {a('kills'):6.0f} {a('scrap'):6.0f} {a('buys'):5.1f} {a('dps_avg'):6.0f}")
