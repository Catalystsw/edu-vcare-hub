#!/usr/bin/env bash
# Sync the cross-cutting doc subset from a spoke repo into this hub.
# Runs in the SPOKE's CI on merge to main (or here, manually, for the demo).
#
# Usage: scripts/sync-from-spoke.sh <service-name> <path-to-spoke-repo>
# Example: scripts/sync-from-spoke.sh notification-service ../playground-notifications
set -euo pipefail

SERVICE="${1:?service name required}"
SPOKE="${2:?path to spoke repo required}"
HUB="$(cd "$(dirname "$0")/.." && pwd)"
TODAY="$(date +%Y-%m-%d)"

echo "Syncing '$SERVICE' from $SPOKE → $HUB"

# 1. Service card → catalog/<service>.card.md
#    Relative links in the card are valid in the SPOKE but dead in the hub, so rewrite them to
#    resolve against the spoke repo on disk. From hub/catalog/ the spoke is one level further up
#    than $SPOKE (which is relative to the hub root): "../$SPOKE".
card_src="$SPOKE/docs/service-card.md"
card_dst="$HUB/catalog/$SERVICE.card.md"
spokerel="../$SPOKE"                       # path to spoke as seen from hub/catalog/
if [[ -f "$card_src" ]]; then
  {
    echo "<!-- SYNCED FILE — do not edit here. Source: $SERVICE/docs/service-card.md. synced_at: $TODAY -->"
    # ](../X) -> ](<spoke>/X)   (repo-root-relative);  ](./X) -> ](<spoke>/docs/X)  (card is in docs/)
    sed -E "s#\]\(\.\./#](${spokerel}/#g; s#\]\(\./#](${spokerel}/docs/#g" "$card_src"
  } > "$card_dst"
  echo "  ✓ card → $card_dst (links rewritten to spoke)"
fi

# 2. Contracts → contracts/<service>.<kind>.yaml
for kind in openapi asyncapi; do
  src="$SPOKE/contracts/$kind.yaml"
  [[ -f "$src" ]] && cp "$src" "$HUB/contracts/$SERVICE.$kind.yaml" && echo "  ✓ $kind → contracts/$SERVICE.$kind.yaml"
done

echo "Done. Review the diff and open a PR on the hub."
