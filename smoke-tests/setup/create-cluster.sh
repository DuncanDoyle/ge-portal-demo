#!/usr/bin/env bash
# Creates a kind cluster with Gloo Edge Enterprise and a released Gloo Portal, then applies the demo data.
# Needs GLOO_LICENSE_KEY and PORTAL_PW (the password for dev1 and dev2). ~/.kube/config is left untouched.
set -euo pipefail
: "${GLOO_LICENSE_KEY:?set GLOO_LICENSE_KEY}"
: "${PORTAL_PW:?set PORTAL_PW, the portal password for dev1 and dev2}"

DIR="$(cd "$(dirname "$0")" && pwd)"
CLUSTER="${CLUSTER:-portal-smoke}"
GLOO_EDGE_VERSION="${GLOO_EDGE_VERSION:-1.19.28}"
PORTAL_VERSION="${PORTAL_VERSION:-1.4.20}"
export KUBECONFIG="${KUBECONFIG_FILE:-$DIR/../.kubeconfig}"
CTX="kind-$CLUSTER"

kind create cluster --name "$CLUSTER" --kubeconfig "$KUBECONFIG" --image kindest/node:v1.28.15

kubectl --context "$CTX" create namespace gloo-portal
# Secrets go in through stdin, so they never appear in the command line or the shell history.
printf '%s' "$GLOO_LICENSE_KEY" | kubectl --context "$CTX" -n gloo-portal create secret generic license --from-file=license-key=/dev/stdin

helm repo add glooe https://storage.googleapis.com/gloo-ee-helm --force-update >/dev/null
helm repo add gloo-portal https://storage.googleapis.com/dev-portal-helm --force-update >/dev/null
helm --kube-context "$CTX" -n gloo-portal install glooe glooe/gloo-ee --version "$GLOO_EDGE_VERSION" \
  -f "$DIR/gloo-edge-values.yaml" --wait --timeout 10m
helm --kube-context "$CTX" -n gloo-portal install gloo-portal gloo-portal/gloo-portal --version "$PORTAL_VERSION" \
  -f "$DIR/portal-values.yaml" --wait --timeout 10m

for u in dev1 dev2; do
  htpasswd -nbBC 10 "" "$PORTAL_PW" | tr -d ':\n' |
    kubectl --context "$CTX" -n gloo-portal create secret generic "$u-password" --from-file=password=/dev/stdin
done
kubectl --context "$CTX" apply -f "$DIR/demo.yaml"
kubectl --context "$CTX" -n default rollout status deploy/petstore deploy/apidocs --timeout 5m

echo "Cluster $CLUSTER is ready. Kubeconfig: $KUBECONFIG"
