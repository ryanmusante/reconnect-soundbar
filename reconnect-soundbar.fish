#!/usr/bin/env fish
# reconnect-soundbar.fish v1.2.0 (2026-08-09) - host-initiated A2DP reconnect for Yamaha SR-C20A

set -l VERSION 1.2.0

# Tunables
set -l MAC 00:19:01:C1:02:50
set -l TRIES 5
set -l DELAY 3
set -l POWER_TRIES 10
set -l POWER_DELAY 1

argparse h/help V/version -- $argv
or exit 2

if set -q _flag_help
    echo "Usage: reconnect-soundbar.fish [-h|--help] [-V|--version]"
    echo
    echo "Host-initiated Bluetooth A2DP reconnect for a Yamaha SR-C20A soundbar."
    echo "Tunables are the 'set -l' lines near the top of this script."
    echo
    echo "Exit codes:"
    echo "  0  connected (already connected, or connected within TRIES)"
    echo "  1  device not connected after TRIES attempts"
    echo "  2  usage error"
    echo "  3  bluetoothctl not found"
    echo "  4  controller never reported 'Powered: yes'"
    exit 0
end

if set -q _flag_version
    echo "reconnect-soundbar.fish $VERSION"
    exit 0
end

if test (count $argv) -gt 0
    echo "reconnect-soundbar.fish: unexpected argument: $argv[1]" >&2
    exit 2
end

if not command -q bluetoothctl
    echo "reconnect-soundbar.fish: bluetoothctl not found in PATH" >&2
    exit 3
end

bluetoothctl power on >/dev/null

set -l powered 0
for poll in (seq $POWER_TRIES)
    if bluetoothctl show | string match -q -- "*Powered: yes*"
        set powered 1
        break
    end
    # no trailing sleep after the final poll
    test $poll -lt $POWER_TRIES
    and sleep $POWER_DELAY
end

if test $powered -eq 0
    echo "reconnect-soundbar.fish: controller not powered after $POWER_TRIES polls" >&2
    exit 4
end

for _attempt in (seq $TRIES)
    if bluetoothctl info $MAC | string match -q -- "*Connected: yes*"
        exit 0
    end
    bluetoothctl connect $MAC >/dev/null
    # settle time before the next check, including the final one below
    sleep $DELAY
end

if bluetoothctl info $MAC | string match -q -- "*Connected: yes*"
    exit 0
end

echo "reconnect-soundbar.fish: $MAC not connected after $TRIES attempts" >&2
exit 1
