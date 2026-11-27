#!/usr/bin/env fish
# reconnect-soundbar.fish v1.6.0 (2026-11-26) - A2DP reconnect, Yamaha SR-C20A

set -l SELF reconnect-soundbar.fish

# Tunables
set -l MAC 00:19:01:C1:02:50
set -l TRIES 5
set -l DELAY 3
set -l POWER_TRIES 10
set -l POWER_DELAY 1
set -l BT_TIMEOUT 5
set -l CONNECT_TIMEOUT 15

argparse -n $SELF h/help V/version -- $argv
or exit 2

# before --help/--version so a stray argument is never ignored
if test (count $argv) -gt 0
    echo "$SELF: unexpected argument:" (string escape -- $argv[1]) >&2
    exit 2
end

if set -q _flag_help
    echo "Usage: $SELF [-h|--help] [-V|--version]"
    echo
    echo "Host-initiated Bluetooth A2DP reconnect for a Yamaha SR-C20A."
    echo "Tunables are the 'set -l' lines near the top of this script."
    echo
    echo "Exit codes:"
    echo "  0  connected (already connected, or connected within TRIES)"
    echo "  1  device not connected after TRIES attempts"
    echo "  2  usage error, or an invalid tunable"
    echo "  3  a required command is missing"
    echo "  4  controller never reported 'Powered: yes'"
    echo "  5  device not available on the default controller"
    exit 0
end

if set -q _flag_version
    echo "$SELF 1.6.0"
    exit 0
end

for dep in bluetoothctl timeout sleep
    if not command -q $dep
        echo "$SELF: $dep not found in PATH" >&2
        exit 3
    end
end

for name in TRIES POWER_TRIES BT_TIMEOUT CONNECT_TIMEOUT
    if not string match -qr '^[1-9][0-9]*$' -- "$$name"
        echo "$SELF: $name must be a positive integer, got '$$name'" >&2
        exit 2
    end
end

for name in DELAY POWER_DELAY
    if not string match -qr '^[0-9]+(\.[0-9]+)?$' -- "$$name"
        echo "$SELF: $name must be a non-negative number, got '$$name'" >&2
        exit 2
    end
end

if not string match -qr '^[0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){5}$' -- "$MAC"
    echo "$SELF: MAC is not a valid address: '$MAC'" >&2
    exit 2
end

# bounded: bluetoothctl blocks for good when bluetoothd is unreachable
set -l BTC timeout -k 2 $BT_TIMEOUT bluetoothctl
# connect gets a longer bound; the page timeout can outlast BT_TIMEOUT
set -l BTC_CONNECT timeout -k 2 $CONNECT_TIMEOUT bluetoothctl

# status ignored: fails before the adapter registers, mid-change or on rfkill
set -l power_out ($BTC power on 2>&1)

set -l powered 0
set -l show_rc 0
for poll in (seq $POWER_TRIES)
    set -l show_out ($BTC show 2>/dev/null)
    set show_rc $status
    if string match -q -- "*Powered: yes*" $show_out
        set powered 1
        break
    end
    test $poll -lt $POWER_TRIES
    and sleep $POWER_DELAY
end

if test $powered -eq 0
    echo "$SELF: controller not powered after $POWER_TRIES polls" >&2
    for line in $power_out
        echo "$SELF: power on output: $line" >&2
    end
    # timeout(1) reports 124 on expiry, 137 once -k 2 had to SIGKILL
    if contains -- $show_rc 124 137
        echo "$SELF: last show timed out; bluetoothd may be unreachable" >&2
    end
    exit 4
end

set -l last_out
set -l connect_rc 0
# TRIES + 1 iterations: the last one only checks
for attempt in (seq 0 $TRIES)
    set -l info_out ($BTC info $MAC 2>/dev/null)
    if string match -q -- "*Connected: yes*" $info_out
        exit 0
    end
    # BlueZ 5.87+ connect never returns for a device it does not know
    if contains -- "Device $MAC not available" $info_out
        echo "$SELF: $MAC not available on the default controller" >&2
        exit 5
    end
    test $attempt -lt $TRIES
    or break
    set last_out ($BTC_CONNECT connect $MAC 2>&1)
    set connect_rc $status
    sleep $DELAY
end

echo "$SELF: $MAC not connected after $TRIES attempts" >&2
for line in $last_out
    echo "$SELF: last connect output: $line" >&2
end
if contains -- $connect_rc 124 137
    echo "$SELF: last connect timed out after $CONNECT_TIMEOUT s" >&2
end
exit 1
