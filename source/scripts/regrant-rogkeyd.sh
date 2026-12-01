#!/bin/bash
# Re-grant rogkeyd's Input Monitoring and Accessibility permissions after a rebuild.
# macOS ties the grant to the binary's cdhash, so every changed build loses it.
# Usage: scripts/regrant-rogkeyd.sh   (asks for the admin password once)
set -euo pipefail
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
SDB="/Library/Application Support/com.apple.TCC/TCC.db"

if [ "$(id -u)" -eq 0 ]; then
  HASH="${2:?missing cdhash}"
  CS="FADE0C0000000028000000010000000800000014$HASH"
  NOW="CAST(strftime('%s','now') AS INTEGER)"
  sqlite3 "$SDB" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,csreq,flags,last_modified) VALUES ('kTCCServiceListenEvent','com.itlmt7925.rogkeyd',0,2,4,1,X'$CS',0,$NOW);"
  sqlite3 "$SDB" "UPDATE access SET csreq=X'$CS', last_modified=$NOW WHERE service='kTCCServiceAccessibility' AND client='com.itlmt7925.rogkeyd';"
  killall tccd 2>/dev/null || true
  echo "updated TCC grants for rogkeyd cdhash $HASH"
  exit 0
fi

DEST="$HOME/Library/Application Support/RogControl/rogkeyd.app"
[ -d "$DEST" ] || { echo "rogkeyd is not installed at $DEST" >&2; exit 1; }
HASH=$(codesign -dr - "$DEST" 2>/dev/null | sed -n 's/.*cdhash H"\([0-9a-f]\{40\}\)".*/\1/p')
[ -n "$HASH" ] || { echo "cannot read rogkeyd cdhash" >&2; exit 1; }
osascript -e "do shell script \"'$SELF' --root $HASH\" with administrator privileges"
launchctl kickstart -k "gui/$(id -u)/com.itlmt7925.rogkeyd" 2>/dev/null || true
echo "done: rogkeyd re-granted and restarted"
