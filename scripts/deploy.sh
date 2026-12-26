#!/usr/bin/env bash
set -euo pipefail

if (( $# < 1 || $# > 2 )); then
    printf 'Usage: %s IMAGE [NAMESPACE]\n' "$0" >&2
    exit 2
fi

image=$1
namespace=${2:-webstarter}
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

kubectl -n "$namespace" get secret webstarter >/dev/null
kubectl -n "$namespace" apply -f "$root/k8s/service.yaml"
kubectl set image --local -f "$root/k8s/deployment.yaml" "webstarter=$image" -o yaml |
    kubectl -n "$namespace" apply -f -
kubectl -n "$namespace" rollout status deployment/webstarter --timeout=180s
