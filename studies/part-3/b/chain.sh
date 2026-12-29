cd "$(dirname "$0")/.."
while pgrep -f "stage_b.py screen" > /dev/null; do sleep 20; done
.venv/bin/python b/stage_b.py screen >> b/screen.log 2>&1   # repeats sessions lost to faults, if any
python3 b/score.py screen > b/screen-result.txt 2>&1 || { cat b/screen-result.txt; exit 1; }
.venv/bin/python b/stage_b.py rest > b/rest.log 2>&1; .venv/bin/python b/stage_b.py rest >> b/rest.log 2>&1
python3 b/score.py final > b/final-result.txt 2>&1; cat b/screen-result.txt b/final-result.txt
