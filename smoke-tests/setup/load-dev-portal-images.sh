#!/usr/bin/env bash
# Builds the four Gloo Portal images from a dev-portal checkout, loads them into kind and upgrades Portal to them.
# Usage: load-dev-portal-images.sh <dev-portal checkout> <image tag>
set -euo pipefail
SRC="$(cd "${1:?dev-portal checkout}" && pwd)"
TAG="${2:?image tag, for example v1421rc}"
DIR="$(cd "$(dirname "$0")" && pwd)"
CLUSTER="${CLUSTER:-portal-smoke}"
export KUBECONFIG="${KUBECONFIG_FILE:-$DIR/../.kubeconfig}"
CTX="kind-$CLUSTER"
ARCH="$(docker info --format '{{.Architecture}}' | sed 's/aarch64/arm64/; s/x86_64/amd64/')"
WORK="$DIR/../.work"

# The Dockerfiles expect *-linux-amd64 binaries; on arm64 we build arm64 under the same name.
export NODE_OPTIONS=--max-old-space-size=6144
yarn --cwd "$SRC/ui/portal-ui" install --frozen-lockfile
yarn --cwd "$SRC/ui/portal-ui" build
rm -rf "$SRC/build/controller/gloo-portal-ui" && mv "$SRC/ui/portal-ui/build" "$SRC/build/controller/gloo-portal-ui"
yarn --cwd "$SRC/ui/admin-ui" install --frozen-lockfile
rm -rf "$SRC/build/admin-ui/build" && yarn --cwd "$SRC/ui/admin-ui" build && cp -r "$SRC/ui/admin-ui/build" "$SRC/build/admin-ui/"
(cd "$SRC" && CGO_ENABLED=0 GOOS=linux GOARCH="$ARCH" go build -o build/controller/gloo-portal-controller-linux-amd64 cmd/controller/main.go)
(cd "$SRC" && CGO_ENABLED=0 GOOS=linux GOARCH="$ARCH" go build -o build/adminserver/adminserver-linux-amd64 cmd/adminserver/main.go)

docker build -t "local/gloo-portal-controller:$TAG" "$SRC/build/controller"
docker build -t "local/gloo-portal-admin-server:$TAG" -f "$SRC/build/adminserver/Dockerfile" "$SRC/build/adminserver"
docker build -t "local/gloo-portal-admin-ui:$TAG" -f "$SRC/build/admin-ui/Dockerfile" "$SRC/build/admin-ui"
docker build -t "local/gloo-portal-admin-envoy:$TAG" -f "$SRC/build/envoy/Dockerfile" "$SRC/build/envoy"
rm -rf "$SRC/build/controller/gloo-portal-controller-linux-amd64" "$SRC/build/controller/gloo-portal-ui" \
  "$SRC/build/adminserver/adminserver-linux-amd64" "$SRC/build/admin-ui/build"
for i in controller admin-server admin-ui admin-envoy; do
  kind load docker-image "local/gloo-portal-$i:$TAG" --name "$CLUSTER"
done

# Render the chart from the checkout, the same way the release build fills in the version.
rm -rf "$WORK/chart" && mkdir -p "$WORK" && cp -R "$SRC/install/helm/gloo-portal" "$WORK/chart"
sed "s/%version%/0.0.0-$TAG/" "$WORK/chart/Chart-template.yaml" > "$WORK/chart/Chart.yaml"
sed -e "s/%version%/$TAG/" -e 's|%registry%|local|' "$WORK/chart/values-template.yaml" > "$WORK/chart/values.yaml"
helm dependency build "$WORK/chart"

# --force-conflicts: a manual "kubectl set image" would otherwise block the upgrade.
helm --kube-context "$CTX" -n gloo-portal upgrade gloo-portal "$WORK/chart" -f "$DIR/portal-values.yaml" \
  --set global.image.registry=local --set glooPortal.image.tag="$TAG" \
  --set adminDashboard.components.server.image.tag="$TAG" \
  --set adminDashboard.components.ui.image.tag="$TAG" \
  --set adminDashboard.components.envoy.image.tag="$TAG" \
  --force-conflicts --wait --timeout 6m
kubectl --context "$CTX" -n gloo-portal get deploy -o jsonpath='{range .items[*]}{.spec.template.spec.containers[*].image}{"\n"}{end}' | grep gloo-portal
