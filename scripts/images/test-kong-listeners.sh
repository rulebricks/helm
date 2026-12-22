#!/usr/bin/env bash
# Offline upgrade render checks. Requires vendored dependencies, Helm, yq v4 and jq.
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# Helm may choose a stale local chart archive over an edited source directory.
tar --exclude='charts/supabase-*.tgz' --exclude='charts/clickstack-*.tgz' \
  --exclude='charts/rulebricks-*.tgz' -cf - Chart.yaml Chart.lock values.yaml \
  values.schema.json templates charts | tar -C "$tmp" -xf -

render() {
  helm template rb "$tmp" --namespace test --kube-version 1.35.0 --is-upgrade \
    --set global.domain=example.com --set global.email=ops@example.com \
    --set global.smtp.user=fixture --set global.smtp.pass=fixture \
    --set global.supabase.jwtSecret=fixture-jwt-secret-with-at-least-32-characters \
    --set global.supabase.anonKey=fixture --set supabase.secret.db.password=fixture \
    --set supabase.secret.realtime.secretKeyBase=fixture-realtime-secret-with-at-least-32-characters \
    --set-string supabase.secret.realtime.dbEncKey=0123456789abcdef \
    --set global.tlsEnabled=true \
    --show-only charts/supabase/templates/kong/deployment.yaml \
    --show-only charts/supabase/templates/kong/ingress.yaml \
    --show-only charts/supabase/templates/kong/service.yaml \
    --show-only charts/supabase/templates/kong/alias-service.yaml \
    "$@" > "$tmp/render.yaml"
}

listeners() {
  yq -N -o=json -I=0 "$tmp/render.yaml" | jq -es '
    (map(select(.kind=="Deployment"))[0].spec.template.spec.containers[0].env) as $env |
    (map(select(.kind=="Ingress"))[0].spec) as $ingress |
    select($ingress.tls[0].hosts[0]=="supabase.example.com" and
      $ingress.rules[0].http.paths[0].backend.service.port.number==8000 and
      [ .[] | select(.kind=="Service").spec.ports[0].targetPort ]==[8000,8000] and
      ($env|length)==($env|unique_by(.name)|length)) |
    $env | map(select(.name|endswith("_LISTEN"))) | from_entries'
}

# Enabling ingress TLS alone must not disable direct HTTPS clients.
render
listeners | jq -e '. == {KONG_ADMIN_LISTEN:"off", KONG_ADMIN_GUI_LISTEN:"off"}'
render --set supabase.kong.proxyHttpOnly=true
listeners | jq -e '. == {KONG_ADMIN_LISTEN:"off", KONG_ADMIN_GUI_LISTEN:"off",
  KONG_PROXY_LISTEN:"0.0.0.0:8000 reuseport backlog=16384"}'

render --set supabase.kong.proxyHttpOnly=true \
  --set-string 'supabase.kong.environment.KONG_PROXY_LISTEN=0.0.0.0:8000\, 0.0.0.0:8443 ssl' \
  --set-string supabase.kong.environment.KONG_ADMIN_LISTEN=127.0.0.1:8001 \
  --set-string supabase.kong.environment.KONG_ADMIN_GUI_LISTEN=127.0.0.1:8002
listeners | jq -e '. == {KONG_ADMIN_LISTEN:"127.0.0.1:8001", KONG_ADMIN_GUI_LISTEN:"127.0.0.1:8002",
  KONG_PROXY_LISTEN:"0.0.0.0:8000, 0.0.0.0:8443 ssl"}'
render --set supabase.kong.environment.KONG_ADMIN_SSL_CERT=/tls/admin.crt \
  --set supabase.kong.environment.KONG_ADMIN_GUI_SSL_CERT=/tls/gui.crt
listeners | jq -e '. == {}'

if render --set-string supabase.kong.proxyHttpOnly=false 2>"$tmp/error"; then exit 1; fi
grep -q 'proxyHttpOnly must be a boolean' "$tmp/error"
if render --set supabase.kong.proxyHttpOnly=true \
  --set supabase.kong.environment.KONG_SSL_CERT=/tls/proxy.crt 2>"$tmp/error"; then exit 1; fi
grep -q 'proxyHttpOnly conflicts' "$tmp/error"
echo "PASS Kong listener and ingress checks"
