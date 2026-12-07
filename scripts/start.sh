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
fi

if [[ -z "${JWT_SECRET:-}" || "$JWT_SECRET" == "replace-with-at-least-32-bytes-of-random-text" ]]; then
  JWT_SECRET="$(openssl rand -base64 32)"
  export JWT_SECRET
  echo "Generated a JWT_SECRET."
fi

if [[ ${#JWT_SECRET} -lt 32 ]]; then
  echo "JWT_SECRET must be at least 32 characters." >&2
  exit 1
fi

export JWT_SECRET
export OPENAI_API_KEY="${OPENAI_API_KEY:-}"
export DEMO_SEED="${DEMO_SEED:-true}"
export API_HOST_PORT="${API_HOST_PORT:-18080}"
export UI_HOST_PORT="${UI_HOST_PORT:-18188}"
export DB_HOST_PORT="${DB_HOST_PORT:-5433}"

# Persist values so `docker compose ps` / logs work in other terminals.
if [[ ! -f .env ]]; then
  cat > .env <<EOF
JWT_SECRET=${JWT_SECRET}
OPENAI_API_KEY=${OPENAI_API_KEY}
DEMO_SEED=${DEMO_SEED}
API_HOST_PORT=${API_HOST_PORT}
UI_HOST_PORT=${UI_HOST_PORT}
DB_HOST_PORT=${DB_HOST_PORT}
EOF
  echo "Wrote .env (gitignored) so Compose can read JWT_SECRET later."
fi

echo "Building and starting the demo profile..."
echo "  UI  http://127.0.0.1:${UI_HOST_PORT}"
echo "  API http://127.0.0.1:${API_HOST_PORT}"
echo "  DB  localhost:${DB_HOST_PORT}"
echo "  Sign in: manager@local / manager123"
echo "Use http://127.0.0.1 (not https). Override ports with API_HOST_PORT / UI_HOST_PORT."
echo

# Force a recreate so an old 8080 publish cannot stick around.
exec docker compose --profile demo up --build --force-recreate "$@"
