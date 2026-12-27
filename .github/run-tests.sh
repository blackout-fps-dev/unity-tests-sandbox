#!/usr/bin/env bash
# Runs inside the unityci editor container: creates a project, drops in the tests,
# runs EditMode and PlayMode suites, writes NUnit XML + a summary json.
set -uo pipefail

LOG=/ci/out/logs
RES=/ci/out/results
PROJ=/ci/project
mkdir -p "$LOG" "$RES"
UNITY=${UNITY_BIN:-unity-editor}

echo "### unity"
"$UNITY" -version || true

echo "### create project"
"$UNITY" -batchmode -nographics -quit -createProject "$PROJ" -logFile "$LOG/create.log"
echo "create exit=$?"
ls "$PROJ" || true

echo "### copy assets in"
mkdir -p "$PROJ/Assets"
cp -a /ci/Assets/. "$PROJ/Assets/"
find "$PROJ/Assets" -name '*.cs' | sort

echo "### manifest"
python3 - <<'PY'
import json, os
p = '/ci/project/Packages/manifest.json'
m = json.load(open(p))
deps = m.setdefault('dependencies', {})
added = None
if 'com.unity.test-framework' not in deps:
    deps['com.unity.test-framework'] = '1.4.5'
    added = '1.4.5'
json.dump(m, open(p, 'w'), indent=2)
print('test framework:', deps.get('com.unity.test-framework'), 'added' if added else 'already present')
print('package count:', len(deps))
PY

run_suite() {
  local platform="$1" out="$2"
  echo "### $platform suite"
  local start=$SECONDS
  "$UNITY" -batchmode -nographics -projectPath "$PROJ" \
    -runTests -testPlatform "$platform" \
    -testResults "$RES/$out.xml" -logFile "$LOG/$out.log"
  local code=$?
  echo "$platform exit=$code seconds=$((SECONDS-start))"
  grep -iE 'test run|passed|failed|error CS|Exception' "$LOG/$out.log" | tail -15 || true
  return 0
}

run_suite EditMode editmode
run_suite PlayMode playmode

echo "### summary"
python3 - <<'PY'
import glob, json, xml.etree.ElementTree as ET
summary = {}
for f in sorted(glob.glob('/ci/out/results/*.xml')):
    name = f.rsplit('/', 1)[-1]
    try:
        r = ET.parse(f).getroot()
        summary[name] = {
            'total': r.get('total'), 'passed': r.get('passed'),
            'failed': r.get('failed'), 'skipped': r.get('skipped'),
            'duration_s': r.get('duration'), 'result': r.get('result'),
            'testcases': [
                {'name': tc.get('fullname'), 'result': tc.get('result'),
                 'duration_s': tc.get('duration')}
                for tc in r.iter('test-case')
            ],
        }
    except Exception as e:
        summary[name] = {'error': repr(e)}
print(json.dumps(summary, indent=2))
open('/ci/out/results/summary.json', 'w').write(json.dumps(summary, indent=2))
bad = [k for k, v in summary.items() if v.get('failed') not in (None, '0')]
print('FAILED_SUITES:', bad)
PY

python3 - <<'PY'
import json, sys
try:
    s = json.load(open('/ci/out/results/summary.json'))
except Exception:
    sys.exit(1)
bad = [k for k, v in s.items() if v.get('failed') not in (None, '0')]
sys.exit(1 if bad else 0)
PY
