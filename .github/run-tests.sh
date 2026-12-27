#!/usr/bin/env bash
# Runs inside the unityci editor container: creates a project, drops in the tests,
# runs EditMode and PlayMode suites, writes NUnit XML, a summary json, and a
# human-readable report the workflow appends to the job summary.
set -uo pipefail

LOG=/ci/out/logs
RES=/ci/out/results
PROJ=/ci/project
REPORT=/ci/out/step-summary.md
mkdir -p "$LOG" "$RES"
UNITY=${UNITY_BIN:-/opt/unity/Editor/Unity}
[ -x "$UNITY" ] || UNITY=$(command -v unity-editor)
: > "$REPORT"

say() { echo "$@" | tee -a "$REPORT"; }

say "### Unity Test Framework run"
say ""
say "unity binary: $(command -v "$UNITY" || echo 'NOT FOUND')"
"$UNITY" -version 2>&1 | head -3 | tee -a "$REPORT" || true
say ""
say "license env: UNITY_EMAIL set=${UNITY_EMAIL:+yes} UNITY_PASSWORD set=${UNITY_PASSWORD:+yes}"
say ""

say "#### license activation (Unity Licensing Client, personal)"
LC=$(find /opt/unity -name Unity.Licensing.Client -type f 2>/dev/null | head -1)
say "licensing client: ${LC:-NOT FOUND}"
if [ -n "${LC:-}" ]; then
  timeout 240 "$LC" --activate-all --include-personal \
    --username "$UNITY_EMAIL" --password "$UNITY_PASSWORD" > "$LOG/activate.log" 2>&1
  say "activation exit=$?"
  say '```'
  grep -aiE 'success|activat|entitlement|error' "$LOG/activate.log" | head -10 >> "$REPORT" || say "(no match)"
  say '```'
fi

say "#### create project"
"$UNITY" -batchmode -nographics -quit -createProject "$PROJ" -logFile "$LOG/create.log"
CREATE=$?
say "createProject exit=$CREATE"
if [ -f "$LOG/create.log" ]; then
  say '```'
  tail -25 "$LOG/create.log" | tee -a "$REPORT" >/dev/null
  tail -25 "$LOG/create.log" >> "$REPORT"
  say '```'
fi
ls "$PROJ" 2>&1 | head -10 | tee -a "$REPORT" || true

mkdir -p "$PROJ/Assets"
cp -a /ci/Assets/. "$PROJ/Assets/" 2>&1 | tee -a "$REPORT" || true
say "assets copied: $(find "$PROJ/Assets" -name '*.cs' | wc -l) .cs files"

python3 - <<'PY' 2>&1 | tee -a "$REPORT"
import json
p = '/ci/project/Packages/manifest.json'
try:
    m = json.load(open(p))
except Exception as e:
    print('manifest missing/unreadable:', e); raise SystemExit
deps = m.setdefault('dependencies', {})
if 'com.unity.test-framework' not in deps:
    deps['com.unity.test-framework'] = '1.4.6'
    json.dump(m, open(p, 'w'), indent=2)
print('test framework:', deps.get('com.unity.test-framework'), '| packages:', len(deps))
PY

run_suite() {
  local platform="$1" out="$2"
  say ""
  say "#### $platform"
  local start=$SECONDS
  "$UNITY" -batchmode -nographics -projectPath "$PROJ" \
    -runTests -testPlatform "$platform" \
    -testResults "$RES/$out.xml" -logFile "$LOG/$out.log"
  local code=$?
  say "$platform exit=$code seconds=$((SECONDS - start))"
  say ""
  say "license/error lines:"
  say '```'
  grep -iE 'licens|error CS|No valid Unity Editor license|Aborting batchmode|Cannot perform' "$LOG/$out.log" 2>/dev/null | head -12 >> "$REPORT" || say "(none)"
  say '```'
  say ""
  say "log tail:"
  say '```'
  tail -30 "$LOG/$out.log" 2>/dev/null >> "$REPORT" || say "(no log)"
  say '```'
  return 0
}

run_suite EditMode editmode
run_suite PlayMode playmode

say ""
say "#### parsed results"
python3 - <<'PY' 2>&1 | tee -a "$REPORT"
import glob, json, xml.etree.ElementTree as ET
summary = {}
for f in sorted(glob.glob('/ci/out/results/*.xml')):
    name = f.rsplit('/', 1)[-1]
    try:
        r = ET.parse(f).getroot()
        summary[name] = {
            'total': r.get('total'), 'passed': r.get('passed'), 'failed': r.get('failed'),
            'skipped': r.get('skipped'), 'duration_s': r.get('duration'), 'result': r.get('result'),
            'testcases': [{'name': tc.get('fullname'), 'result': tc.get('result'),
                           'duration_s': tc.get('duration')} for tc in r.iter('test-case')],
        }
    except Exception as e:
        summary[name] = {'error': repr(e)}
if not summary:
    summary = {'error': 'no NUnit XML was produced'}
print(json.dumps(summary, indent=2))
open('/ci/out/results/summary.json', 'w').write(json.dumps(summary, indent=2))
PY

if ls "$RES"/*.xml >/dev/null 2>&1; then
  python3 - <<'PY'
import json, sys
s = json.load(open('/ci/out/results/summary.json'))
bad = [k for k, v in s.items() if v.get('failed') not in (None, '0')]
sys.exit(1 if bad else 0)
PY
  exit $?
fi
echo "no test results were produced" | tee -a "$REPORT"
exit 1
