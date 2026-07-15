#!/usr/bin/env bash
# Minimal repro: smolvm >=1.6 fails to boot an OCI image whose config.User is a
# NAME ("invalid USERSPEC specified"); the same account by numeric uid boots fine.
#
# Needs `docker` (to build + `docker save` the two tiny images) and `smolvm` on PATH.
set -uo pipefail
cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"

for t in docker smolvm; do
  command -v "$t" >/dev/null 2>&1 || { echo "repro: need '$t' on PATH" >&2; exit 127; }
done
echo "smolvm: $(smolvm --version 2>&1 | head -1)"
echo

run_case() {
  local label="$1" dockerfile="$2" tar="/tmp/smolvm-userspec-$1.tar"
  echo "===================================================================="
  echo "CASE: $label   ($dockerfile)"
  docker build -q -t "smolvm-userspec-$label" -f "$dockerfile" . >/dev/null
  docker save -o "$tar" "smolvm-userspec-$label"
  echo "  baked config.User = '$(docker image inspect -f '{{.Config.User}}' "smolvm-userspec-$label")'"
  echo "  --- smolvm machine run --image $tar -- echo BOOTED ---"
  if smolvm machine run --image "$tar" -- echo "  >>> $label BOOTED"; then
    echo "  RESULT: booted OK"
  else
    echo "  RESULT: FAILED to boot (see error above)"
  fi
  rm -f "$tar"
  echo
}

run_case named-user   Dockerfile.name    # EXPECTED: fails — "invalid USERSPEC specified"
run_case numeric-uid  Dockerfile.uid     # EXPECTED: boots

echo "Summary: 'named-user' should FAIL and 'numeric-uid' should BOOT — same account,"
echo "the only difference is that config.User is a name vs a number."
