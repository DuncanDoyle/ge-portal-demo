#!/usr/bin/env bash
# Opens the port-forwards, runs the Playwright smoke tests and closes the port-forwards again.
set -euo pipefail
: "${PORTAL_PW:?set PORTAL_PW, the portal password for dev1}"
DIR="$(cd "$(dirname "$0")" && pwd)"
CLUSTER="${CLUSTER:-portal-smoke}"
export KUBECONFIG="${KUBECONFIG_FILE:-$DIR/.kubeconfig}"
CTX="kind-$CLUSTER"

kubectl --context "$CTX" -n gloo-portal port-forward svc/gateway-proxy 18080:80 >/dev/null &
PF_GW=$!
kubectl --context "$CTX" -n gloo-portal port-forward svc/gloo-portal-admin-server 18081:8080 >/dev/null &
PF_ADMIN=$!
trap 'kill $PF_GW $PF_ADMIN 2>/dev/null' EXIT
for url in http://petstore.localhost:18080/ http://localhost:18081/; do
  for _ in $(seq 30); do curl -sf -o /dev/null "$url" && break; sleep 1; done
done

cd "$DIR"
[ -d node_modules ] || npm ci
npx playwright install chromium >/dev/null
npx playwright test "$@"
