#!/bin/sh
# Offline regression for the actual Makefile recipe; never invoke real Forge.
set -eu
repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
make_bin=$(command -v make)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
cp "$repo/Makefile" "$tmp/Makefile"
cat > "$tmp/forge-fixture" <<'MOCK'
#!/bin/sh
reason='Error: script failed: DeployQuipToken: DEPLOYER_PK does not derive Constants.DEPLOYER'
case "$SCENARIO" in
  accepted) exit 0 ;;
  rejected) printf '%s\n' "$reason" >&2; exit 1 ;;
  rpc-error) echo 'Error: RPC unavailable' >&2; exit 1 ;;
  compiler-excerpt) printf '42 | %s\n' "$reason" >&2; exit 1 ;;
  success-with-message) printf '%s\n' "$reason" >&2; exit 0 ;;
  wrong-exit-status) printf '%s\n' "$reason" >&2; exit 2 ;;
  *) exit 99 ;;
esac
MOCK
chmod +x "$tmp/forge-fixture"

check() {
  scenario=$1
  expected=$2
  fixture="$tmp/forge-fixture"
  if [ "$scenario" = missing-tool ]; then fixture="$tmp/does-not-exist"; fi
  status=0
  output=$(env -i PATH=/usr/bin:/bin HOME="$tmp" LC_ALL=C SCENARIO="$scenario" \
    "$make_bin" -s -C "$tmp" deploy-dry-wrong-signer \
    "FORGE=$fixture" RPC=SYNTHETIC_RPC SYNTHETIC_RPC=https://example.invalid \
    WRONG_PK=synthetic 2>&1) || status=$?
  case "$expected" in
    pass)
      [ "$status" -eq 0 ] && printf '%s\n' "$output" | grep -Fxq 'OK: the deploy script rejected a non-ops signer' || {
        printf '%s\n' "$output" >&2; exit 1;
      }
      ;;
    fail)
      [ "$status" -ne 0 ] && ! printf '%s\n' "$output" | grep -Fq 'OK:' || {
        printf '%s\n' "$output" >&2; exit 1;
      }
      ;;
  esac
  printf 'PASS: %s\n' "$scenario"
}
check accepted fail
check rejected pass
check rpc-error fail
check compiler-excerpt fail
check success-with-message fail
check wrong-exit-status fail
check missing-tool fail
