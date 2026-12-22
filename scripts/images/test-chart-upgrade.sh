#!/usr/bin/env bash
# Offline render checks for image changes that also need chart configuration.
# Run after helm dependency build. No kubeconfig, running cluster or registry needed.
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

render() {
  helm template rb . --namespace test --kube-version 1.35.0 --is-upgrade \
    --set global.domain=example.com --set global.email=ops@example.com \
    --set global.smtp.user=fixture --set global.smtp.pass=fixture \
    --set global.supabase.jwtSecret=fixture-jwt-secret-with-at-least-32-characters \
    --set global.supabase.anonKey=fixture --set supabase.secret.db.password=fixture \
    --set supabase.secret.realtime.secretKeyBase=fixture-realtime-secret-with-at-least-32-characters \
    --set-string supabase.secret.realtime.dbEncKey=0123456789abcdef \
    "$@" > "$tmp/chart.yaml"
  scripts/images/verify-versions.sh "$tmp/chart.yaml"
  yq -N 'select(.kind == "Deployment" or .kind == "StatefulSet" or .kind == "Secret" or .kind == "Job" or .kind == "Role")' \
    -o=json -I=0 "$tmp/chart.yaml" > "$tmp/objects"
}

check() {
  python3 -I - "$tmp/objects" "$@" <<'PY'
import json, sys
objects = {(o["kind"], o["metadata"]["name"]): o for o in map(json.loads, open(sys.argv[1]))}
def container(name, init=False):
    for obj in objects.values():
        pod = obj.get("spec", {}).get("template", {}).get("spec", {})
        for c in pod.get("initContainers" if init else "containers", []):
            if c["name"] == name:
                return c
    raise AssertionError("Missing container " + name)
def env(name, key):
    return [v for v in container(name)["env"] if v["name"] == key]
case = sys.argv[2]
if case == "default":
    session, = env("hyperdx", "EXPRESS_SESSION_SECRET")
    ref = session["valueFrom"]["secretKeyRef"]
    assert len(objects["Secret", ref["name"]]["stringData"][ref["key"]]) == 64
    rule, = objects["Role", "rb-clickstack-ferretdb-sts-fix"]["rules"]
    assert rule["resourceNames"] == ["rb-clickstack-ferretdb"]
    assert set(rule["verbs"]) == {"get", "list", "watch", "delete"}
    assert "--cascade=orphan" in container("recreate-statefulset")["args"]
    repair = container("postgres-documentdb")["lifecycle"]["postStart"]["exec"]["command"][-1]
    assert "CREATE EXTENSION IF NOT EXISTS documentdb" in repair
    assert container("seed-ui", True)["command"][0] == "node"
    origin, = env("valkey-admin", "VALKEY_ADMIN_ALLOWED_WS_ORIGINS")
    assert origin["value"] == "https://valkey.example.com"
    realtime = container("supabase-realtime")
    assert "PORT=0 " in realtime["args"][1]
    assert realtime["readinessProbe"]["tcpSocket"]["port"] == "http"
elif case == "overrides":
    key, = env("hyperdx", "EXPRESS_SESSION_SECRET")
    assert key["value"] == "fixture"
    probe = container("supabase-realtime")["readinessProbe"]
    assert "tcpSocket" not in probe and probe["httpGet"]["path"] == "/health"
elif case == "managed":
    assert not env("hyperdx", "EXPRESS_SESSION_SECRET")
    script = container("supabase-setup")["args"][0]
    # Keep the 0.3.99 Node image and stock Node usable if the image pin changes.
    assert "apk add" in script and "apt-get install" in script
    assert "npm install --prefix" in script and "supabase@3." in script
    # CLI v3 rejects the old app's [inbucket] header even for db push.
    assert r"s/^\[inbucket\]/[local_smtp]/" in script
    assert 'supabase config push --remote="$PROJECT_REF" --yes' in script
    assert 'supabase db push --remote="$PROJECT_REF" --include-all --yes' in script
    assert "--experimental" in script.split("supabase ssl-enforcement update", 1)[1]
print("PASS", case)
PY
}

render --set global.tlsEnabled=true --set rulebricks.cache.valkeyAdmin.enabled=true \
  --set rulebricks.cache.valkeyAdmin.exposure=ingress --set rulebricks.cache.valkeyAdmin.ingress.enabled=true \
  --set rulebricks.cache.valkeyAdmin.ingress.basicAuth.existingSecret=fixture
check default
render --set 'clickstack.hyperdx.env[0].name=EXPRESS_SESSION_SECRET' --set 'clickstack.hyperdx.env[0].value=fixture' \
  --set supabase.realtime.readinessProbe.httpGet.path=/health --set supabase.realtime.readinessProbe.httpGet.port=http
check overrides
render --set clickstack.ferretdb.auth.existingSecret=fixture --set supabase.enabled=false \
  --set global.supabase.accessToken=fixture --set global.supabase.projectRef=fixture \
  --set global.supabase.url=https://fixture.supabase.co --set global.smtp.host=smtp.example.com \
  --set global.smtp.port=587 --set global.smtp.from=no-reply@example.com
check managed
