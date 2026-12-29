# Steps 6 and 7 of RULES.md. The control runs in b2c/ (same frozen code, Qwen3.8-27B only).
cd "$(dirname "$0")/.."
C="django__django-12741 astropy__astropy-14508 django__django-13809 sympy__sympy-24066"
for pass in 1 2; do for t in $C; do .venv/bin/python b2c/stage_b.py screen "$t" >> b2c/control.log 2>&1; done; done
python3 - $C <<'P' > b2c/control-result.txt || { cat b2c/control-result.txt; exit 1; }
import json, sys
n = 0
for t in sys.argv[1:]:
    r = json.load(open(f'b2c/runs/{t}/qwen3.8-27b/result.json')); o = json.load(open(f'b/runs/{t}/qwen3.8-27b/result.json')); n += r['resolved']
    print(t, 'resolved', r['resolved'], f"{r['agent_s']}s, under 0.40.14 {o['agent_s']}s", 'timeout', r['timed_out'])
print('control', n, 'of 4,', 'go on' if n >= 3 else 'STOP: Qwen3.8-27B must repeat all 40 tasks')
sys.exit(0 if n >= 3 else 1)
P
cat b2c/control-result.txt
for pass in 1 2; do .venv/bin/python b2/stage_b.py screen >> b2/run.log 2>&1; .venv/bin/python b2/stage_b.py rest >> b2/run.log 2>&1; done
python3 b2/score.py final > b2/final-result.txt 2>&1; cat b2/final-result.txt
