#!/usr/bin/env fish
# reconnect-soundbar.fish v1.3.0 (2026-08-09) - host-initiated A2DP reconnect for Yamaha SR-C20A

set -l VERSION 1.3.0

# Tunables
set -l MAC 00:19:01:C1:02:50
set -l TRIES 5
set -l DELAY 3
set -l POWER_TRIES 10
set -l POWER_DELAY 1
set -l BT_TIMEOUT 5

argparse -n reconnect-soundbar.fish h/help V/version -- $argv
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
    echo "  2  usage error, or an invalid tunable"
    echo "  3  a required command is missing"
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

# bluetoothctl blocks indefinitely when bluetoothd is unreachable, so every
# call below is bounded by timeout(1); bluetoothctl's own --timeout does not
# cover its wait-for-bluetoothd phase
for dep in bluetoothctl timeout
    if not command -q $dep
        echo "reconnect-soundbar.fish: $dep not found in PATH" >&2
        exit 3
    end
end

for name in TRIES POWER_TRIES BT_TIMEOUT
    if not string match -qr '^[1-9][0-9]*$' -- $$name
        echo "reconnect-soundbar.fish: $name must be a positive integer, got '$$name'" >&2
        exit 2
    end
end

for name in DELAY POWER_DELAY
    if not string match -qr '^[0-9]+(\.[0-9]+)?$' -- $$name
        echo "reconnect-soundbar.fish: $name must be a non-negative number, got '$$name'" >&2
        exit 2
    end
end

if not string match -qr '^[0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){5}$' -- $MAC
    echo "reconnect-soundbar.fish: MAC is not a valid address: '$MAC'" >&2
    exit 2
end

timeout $BT_TIMEOUT bluetoothctl power on >/dev/null 2>&1

set -l powered 0
for poll in (seq $POWER_TRIES)
    if timeout $BT_TIMEOUT bluetoothctl show 2>/dev/null | string match -q -- "*Powered: yes*"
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

set -l last_out
for _attempt in (seq $TRIES)
    if timeout $BT_TIMEOUT bluetoothctl info $MAC 2>/dev/null | string match -q -- "*Connected: yes*"
        exit 0
    end
    set last_out (timeout $BT_TIMEOUT bluetoothctl connect $MAC 2>&1)
    # settle time before the next check, including the final one below
    sleep $DELAY
end

if timeout $BT_TIMEOUT bluetoothctl info $MAC 2>/dev/null | string match -q -- "*Connected: yes*"
    exit 0
end

echo "reconnect-soundbar.fish: $MAC not connected after $TRIES attempts" >&2
if test (count $last_out) -gt 0
    echo "reconnect-soundbar.fish: last connect output: $last_out[-1]" >&2
end
exit 1
