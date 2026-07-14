#!/bin/bash
# Load the region-spoof kext early at boot, then refresh region-cached daemons.
set -u
HASHES="/usr/local/share/jstar-apple-ai/installed.sha256"
if [ ! -f "$HASHES" ] || ! /usr/bin/shasum -a 256 -c "$HASHES" >/dev/null 2>&1; then
  echo "$(date) RegionSpoof integrity verification failed"
  exit 78
fi
/usr/bin/kmutil load -p /Library/Extensions/RegionSpoof.kext >/dev/null 2>&1 || {
  echo "$(date) RegionSpoof kmutil load failed"
  exit 69
}
for ((attempt=1; attempt<=5; attempt++)); do
  /usr/sbin/ioreg -ard1 -c IOPlatformExpertDevice 2>/dev/null | /usr/bin/grep -q '4c4c2f41' && break
  sleep 1
done
# region-info is now LL/A; restart daemons that may have cached CH
for svc in com.apple.eligibilityd com.apple.modelcatalogd com.apple.modelmanagerd; do
  /bin/launchctl kickstart -k system/$svc >/dev/null 2>&1
done
echo "$(date) region-kext-load done"
