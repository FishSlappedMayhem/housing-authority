#!/usr/bin/env bash
# Point DevPod's kubernetes provider at a cluster the chart is installed in.
# Usage: configure-devpod.sh <kube-context> [namespace] [release]
set -euo pipefail
context="${1:?usage: configure-devpod.sh <kube-context> [namespace] [release]}"
namespace="${2:-devpod}"
release="${3:-housing-authority}"

get() { kubectl --context "$context" -n "$namespace" get configmap "$release-launcher" -o "go-template=$1"; }

options=(-o "KUBERNETES_CONTEXT=$context")
for key in $(get '{{range $k, $v := .data}}{{$k}}{{"\n"}}{{end}}'); do
    options+=(-o "$key=$(get "{{index .data \"$key\"}}")")
done
devpod provider set-options kubernetes "${options[@]}"
