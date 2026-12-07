#!/usr/bin/env bash
# Start the Smart Management demo stack (Postgres + API + UI).
# Usage: ./scripts/start.sh
#        ./scripts/start.sh -d          # detached
# Extra args are passed to docker compose up.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker is required. Install Docker Desktop (or the Docker engine) and try again." >&2
  exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
  echo "Docker Compose is required (docker compose)." >&2
  exit 1
fi

if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
elif [[ ! -f .env && -f .env.example ]]; then
  echo "No .env found. Copy .env.example to .env if you want to keep JWT_SECRET / OPENAI_API_KEY between runs."
fi

if [[ -z "${JWT_SECRET:-}" || "$JWT_SECRET" == "replace-with-at-least-32-bytes-of-random-text" ]]; then
  JWT_SECRET="$(openssl rand -base64 32)"
  export JWT_SECRET
  echo "Generated a temporary JWT_SECRET for this run."
fi

if [[ ${#JWT_SECRET} -lt 32 ]]; then
  echo "JWT_SECRET must be at least 32 characters." >&2
  exit 1
fi

export JWT_SECRET
export OPENAI_API_KEY="${OPENAI_API_KEY:-}"
export DEMO_SEED="${DEMO_SEED:-true}"
export API_HOST_PORT="${API_HOST_PORT:-18080}"
export UI_HOST_PORT="${UI_HOST_PORT:-18088}"
export DB_HOST_PORT="${DB_HOST_PORT:-5433}"

echo "Building and starting the demo profile..."
echo "  UI  http://localhost:${UI_HOST_PORT}"
echo "  API http://localhost:${API_HOST_PORT}"
echo "  DB  localhost:${DB_HOST_PORT}"
echo "  Sign in: manager@local / manager123"
echo "Override busy ports with API_HOST_PORT / UI_HOST_PORT / DB_HOST_PORT."
echo

exec docker compose --profile demo up --build "$@"
