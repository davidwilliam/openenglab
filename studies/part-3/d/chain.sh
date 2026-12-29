# The scored run of PLAN.md. The second pass repeats only sessions lost to a pod or harness error.
cd "$(dirname "$0")/.."
for pass in 1 2; do .venv/bin/python d/stage_d.py final >> d/run.log 2>&1; done
python3 d/score.py > d/final-result.txt 2>&1; cat d/final-result.txt
