#!/usr/bin/env fish
# reconnect-soundbar.fish v1.5.5 (2026-09-02) - A2DP reconnect, Yamaha SR-C20A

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

# checked before --help and --version, so a stray argument is never ignored
if test (count $argv) -gt 0
    echo "$SELF: unexpected argument: $argv[1]" >&2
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
    exit 0
end

if set -q _flag_version
    echo "$SELF 1.5.5"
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

# bluetoothctl blocks indefinitely when bluetoothd is unreachable, so every
# call below is bounded by timeout(1); bluetoothctl's own --timeout does not
# cover its wait-for-bluetoothd phase. -k 2 escalates to SIGKILL if SIGTERM
# is ignored. connect gets its own longer bound: the controller page timeout
# can outlast BT_TIMEOUT, and a cut there loses the failure line that names
# the cause, while an unbounded call would ride a 300-second D-Bus timeout.
set -l BTC timeout -k 2 $BT_TIMEOUT bluetoothctl
set -l BTC_CONNECT timeout -k 2 $CONNECT_TIMEOUT bluetoothctl

# output kept for the exit-4 diagnostic; status ignored on purpose: an
# already-powered controller can fail here, and the poll below is the
# authority on readiness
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
    # no trailing sleep after the final poll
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
# TRIES + 1 iterations: the extra one is the check after the last attempt
for attempt in (seq 0 $TRIES)
    if $BTC info $MAC 2>/dev/null | string match -q -- "*Connected: yes*"
        exit 0
    end
    test $attempt -lt $TRIES
    or break
    set last_out ($BTC_CONNECT connect $MAC 2>&1)
    # settle time before the next check
    sleep $DELAY
end

echo "$SELF: $MAC not connected after $TRIES attempts" >&2
for line in $last_out
    echo "$SELF: last connect output: $line" >&2
end
exit 1
