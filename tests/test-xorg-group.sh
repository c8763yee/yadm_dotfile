#!/usr/bin/env bash
# The xorg install must not mix official and Chaotic AUR group members.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export TEST_LOG="$tmp/log" TEST_MISSING="" TEST_T_STATUS=0
mkdir "$tmp/bin"
cat >"$tmp/bin/pacman" <<'STUB'
#!/usr/bin/env bash
case "$1" in
    -Sgq) printf '%s\n' xorg-server xorg-xauth xorg-server-git ;;
    -Slq) [[ "$2" == extra ]] && printf '%s\n' bash xorg-server xorg-xauth ;;
    -T) shift; echo "T $*" >>"$TEST_LOG"
        [[ -z "$TEST_MISSING" ]] || printf '%s\n' $TEST_MISSING
        exit "$TEST_T_STATUS" ;;
    -S) echo "$*" >>"$TEST_LOG" ;;
    *) exit 1 ;;
esac
STUB
printf '#!/bin/sh\nexec "$@"\n' >"$tmp/bin/sudo"
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH"
DISTRO=arch
. "$root/.config/yadm/lib/packages.sh"

# Fresh host: every official member, never a -git one.
: >"$TEST_LOG"
TEST_MISSING='xorg-server xorg-xauth' TEST_T_STATUS=127 install_xorg_group
grep -qx 'T xorg-server xorg-xauth' "$TEST_LOG"
grep -q '^-S .* extra/xorg-server extra/xorg-xauth ' "$TEST_LOG"

# Everything satisfied, for example by -git builds: nothing to install.
: >"$TEST_LOG"
install_xorg_group
! grep -q '^-S ' "$TEST_LOG"

# A real pacman failure must not look like "nothing missing".
if TEST_T_STATUS=1 install_xorg_group; then
    echo 'pacman -T failure was ignored' >&2; exit 1
fi
if grep -qx xorg "$root/.config/yadm/packages/wm/"*.txt; then
    echo 'The xorg group must not be requested by name' >&2; exit 1
fi
echo 'PASS xorg group selection'
