# Steps 6 and 7 of RULES.md: ten screening tasks, then the other 30 only with 8 or more resolved. Each phase runs twice to repeat lost pods.
cd "$(dirname "$0")/.."
for pass in 1 2; do .venv/bin/python b4/stage_b.py screen >> b4/run.log 2>&1; done
python3 b4/score.py screen > b4/screen-result.txt 2>&1 || { cat b4/screen-result.txt; exit 1; }
cat b4/screen-result.txt
n=$(sed -nE 's/^muse-glimmer-1.5-30b +resolved ([0-9]+) of 10.*/\1/p' b4/screen-result.txt)
[ -n "$n" ] || { echo 'no count'; exit 1; }
if [ "$n" -lt 8 ]; then echo "screen $n of 10, stop"; exit 0; fi
echo "screen $n of 10, go on"
for pass in 1 2; do .venv/bin/python b4/stage_b.py rest >> b4/run.log 2>&1; done
python3 b4/score.py final > b4/final-result.txt 2>&1; cat b4/final-result.txt
