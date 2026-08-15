#!/usr/bin/env bash
set -Eeuo pipefail

export PATH="/Applications/Docker.app/Contents/Resources/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

echo "=== Cleaning resources from this CI run ==="

if ! command -v docker >/dev/null 2>&1 || ! docker info >/dev/null 2>&1; then
  echo "Docker is unavailable; there are no reachable resources to clean."
  exit 0
fi

if [[ -z "${LOCAL_CI_RUN_ID:-}" ]]; then
  echo "No CI run identifier is set; refusing broad cleanup."
  exit 0
fi

while IFS= read -r container_id; do
  [[ -z "${container_id}" ]] || docker rm -f "${container_id}" || true
done < <(docker ps -aq --filter "label=local-ci.run=${LOCAL_CI_RUN_ID}")

while IFS= read -r network_id; do
  [[ -z "${network_id}" ]] || docker network rm "${network_id}" || true
done < <(docker network ls -q --filter "label=local-ci.run=${LOCAL_CI_RUN_ID}")

while IFS= read -r volume_name; do
  [[ -z "${volume_name}" ]] || docker volume rm "${volume_name}" || true
done < <(docker volume ls -q --filter "label=local-ci.run=${LOCAL_CI_RUN_ID}")

echo "Cleanup completed. Docker images and build cache were retained."
