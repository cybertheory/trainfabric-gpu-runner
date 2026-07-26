#!/usr/bin/env bash
# Register a self-hosted GPU runner with Trainfabric.
#
# Usage:
#   export TF_API_URL=https://trainfabric-router.rishabhspro.workers.dev
#   export TF_TOKEN=<Clerk JWT or API token>
#   ./register.sh [name] [capacity]
#
# Prints runnerId + token, and the exact docker run command.

set -euo pipefail

API="${TF_API_URL:-https://trainfabric-router.rishabhspro.workers.dev}"
TOKEN="${TF_TOKEN:-${CLERK_JWT:-}}"
NAME="${1:-gpu-runner}"
CAPACITY="${2:-gpu:1}"

if [[ -z "$TOKEN" ]]; then
  echo "Set TF_TOKEN (or CLERK_JWT) to a signed-in Trainfabric Bearer token." >&2
  echo "Dashboard users: copy the session JWT, or use MCP register_gpu_runner." >&2
  exit 1
fi

RESP=$(curl -fsS -X POST "$API/runners/register" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"name\":\"$NAME\",\"capacity\":\"$CAPACITY\"}")

echo "$RESP" | python3 -c '
import json, sys
d = json.load(sys.stdin)
rid = d["runnerId"]
tok = d["token"]
print(f"runnerId: {rid}")
print(f"token:    {tok}")
print()
print("Save the token — it is shown once.")
print()
print("Paste the runnerId into the agent wizard (Compute → Self-hosted HTTP runner),")
print("or pass compute.runnerId / compute.provider=\"runner\" via MCP start_auto.")
print()
print("Start the runner on your GPU machine:")
print()
print(f"  git clone https://github.com/cybertheory/trainfabric-gpu-runner.git")
print(f"  cd trainfabric-gpu-runner && docker build -t trainfabric/gpu-runner .")
print(f"  docker run --rm \\")
print(f"    -e TF_API_URL=${TF_API_URL:-https://trainfabric-router.rishabhspro.workers.dev} \\")
print(f"    -e RUNNER_TOKEN={tok} \\")
print(f"    trainfabric/gpu-runner")
'
