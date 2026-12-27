#!/usr/bin/env bash
# Probes third-party Unity test tooling inside the unityci editor container.
# One container, one license activation: creates a base project once, then for each
# package makes a copy, adds the UPM dependency, and compiles the project.
set -uo pipefail

LOG=/ci/out/logs
RES=/ci/out/results
mkdir -p "$LOG" "$RES"
UNITY=${UNITY_BIN:-unity-editor}
BASE=/ci/probe-base

echo "### license activation"
LC=$(find /opt/unity -name Unity.Licensing.Client -type f 2>/dev/null | head -1)
echo "licensing client: ${LC:-NOT FOUND}"
if [ -n "${LC:-}" ]; then
  timeout 240 "$LC" --activate-all --include-personal \
    --username "$UNITY_EMAIL" --password "$UNITY_PASSWORD" > "$LOG/activate.log" 2>&1
  echo "activation exit=$?"
  grep -aiE 'success|activat|entitlement|error' "$LOG/activate.log" | head -8 || true
fi

echo "### base project"
"$UNITY" -batchmode -nographics -quit -createProject "$BASE" -logFile "$LOG/base-create.log"
echo "base create exit=$?"
mkdir -p "$BASE/Assets"
cp -a /ci/Assets/. "$BASE/Assets/"

probe() {
  local name="$1" dep="$2" ver="$3" P="/ci/probe-$1"
  echo "### probe $name ($dep)"
  rm -rf "$P"
  cp -a "$BASE" "$P"
  python3 - "$P" "$dep" "$ver" <<'PY'
import json, sys
proj, dep, ver = sys.argv[1], sys.argv[2], sys.argv[3]
p = proj + '/Packages/manifest.json'
m = json.load(open(p))
deps = m.setdefault('dependencies', {})
deps.setdefault('com.unity.test-framework', '1.4.6')
deps.setdefault('com.unity.ugui', '2.0.0')
deps[dep] = ver
json.dump(m, open(p, 'w'), indent=2)
print('manifest now lists', dep, '=', ver)
PY
  local start=$SECONDS
  "$UNITY" -batchmode -nographics -quit -projectPath "$P" -logFile "$LOG/$name.log"
  local code=$?
  local secs=$((SECONDS - start))
  local errs pkgfail
  errs=$(grep -c 'error CS' "$LOG/$name.log" || true)
  pkgfail=$(grep -ciE 'cannot be found|failed to resolve|no packages were found|Cannot perform upm operation|Package .* is not available' "$LOG/$name.log" || true)
  echo "$name exit=$code secs=$secs compile_errors=$errs package_errors=$pkgfail"
  grep -iE 'error CS|Cannot perform upm|not available|cannot be found' "$LOG/$name.log" | head -8 || true
  grep -iE 'error CS|Cannot perform upm|not available|cannot be found' "$LOG/$name.log" | head -6 > "$RES/probe-$name.errors.txt" || true
  python3 - "$name" "$dep" "$ver" "$code" "$secs" "$errs" "$pkgfail" <<'PY'
import json, sys
name, dep, ver, code, secs, errs, pkgfail = sys.argv[1:8]
out = {'name': name, 'dependency': dep, 'version': ver, 'exit': int(code),
       'seconds': int(secs), 'compile_errors': int(errs or 0), 'package_errors': int(pkgfail or 0)}
try:
    errs_txt = open(f'/ci/out/results/probe-{name}.errors.txt').read().splitlines()
except Exception:
    errs_txt = []
out['first_errors'] = [e.strip()[:220] for e in errs_txt]
json.dump(out, open(f'/ci/out/results/probe-{name}.json', 'w'), indent=2)
print(json.dumps(out))
PY
}

probe rut com.cysharp.runtimeunittesttoolkit \
  'https://github.com/Cysharp/RuntimeUnitTestToolkit.git?path=RuntimeUnitTestToolkit/Assets/RuntimeUnitTestToolkit#2.6.2'
probe gua com.link1345.gua \
  'https://github.com/gua-project/gua.git?path=bindings/unity'

echo "### done"
ls -l "$RES"
