#!/bin/bash

echo "Creating [jub-lake] network..."
readonly ENV_FILE=${1:-".env.dev"}

docker network create --driver=bridge jub-lake || true

echo "Removing existing routers"
docker compose -p jub-lake --env-file $ENV_FILE -f jub-lake.yml down

echo "Starting a new jub-lake Cluster "
docker compose -p jub-lake --env-file $ENV_FILE -f jub-lake.yml up -d
# -------------------------------
# Healthcheck: wait for peers
# -------------------------------
API="http://localhost:60666/api/v4/peers/stats"
DEADLINE=$((SECONDS + 180))   # timeout after 180s; adjust as needed

echo "Waiting for peers to appear at $API ..."

while true; do
  # fetch JSON (fail on non-2xx; quiet errors to stderr)
  if json="$(curl -fsS "$API")"; then
    count="$(jq -r 'length' <<<"$json" 2>/dev/null || echo 0)"
    if [[ "$count" =~ ^[0-9]+$ ]] && [ "$count" -gt 0 ]; then
      echo "✅ jub-lake cluster is healthy (peers: $count)"
      break
    else
      echo "⏳ No peers yet (length=$count)"
    fi
  else
    echo "⏳ API not ready yet (curl failed)"
  fi

  # optional timeout
  if [ $SECONDS -ge $DEADLINE ]; then
    echo "❌ Timed out waiting for peers at $API"
    exit 1
  fi

  sleep 2
done