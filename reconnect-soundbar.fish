#!/usr/bin/env -S fish --no-config
# reconnect-soundbar.fish v1.7.0 (2026-12-06)
# SPDX-License-Identifier: MIT
# Reconnect a paired soundbar to the local A2DP source.

set -l SELF reconnect-soundbar.fish
set -l MAC 00:19:01:C1:02:50
set -l TRIES 5
set -l DELAY 3
set -l POWER_TRIES 10
set -l POWER_DELAY 1
set -l BT_TIMEOUT 5
set -l CONNECT_TIMEOUT 15
set -lx LC_ALL C

argparse -n $SELF h/help V/version -- $argv
or exit 2
if test (count $argv) -gt 0
    echo "$SELF: unexpected argument:" (string escape -- $argv[1]) >&2
    exit 2
end
if set -q _flag_help
    printf '%s\n' "Usage: $SELF [-h|--help] [-V|--version]" \
        'Reconnect the Yamaha SR-C20A using the default Bluetooth controller.' \
        'Settings use the RECONNECT_SOUNDBAR_ prefix. Available suffixes are' \
        'MAC, TRIES, DELAY, POWER_TRIES, POWER_DELAY, BT_TIMEOUT and CONNECT_TIMEOUT.' '' \
        '0  target connected with a BlueZ A2DP playback transport' \
        '1  target known, A2DP playback transport not confirmed' \
        '2  usage or configuration error' '3  missing command' \
        '4  controller unavailable or unpowered' '5  device unavailable' \
        '6  BlueZ state could not be read' '7  run lock busy or unavailable'
    exit 0
end
if set -q _flag_version
    echo "$SELF 1.7.0"
    exit 0
end

for name in MAC TRIES DELAY POWER_TRIES POWER_DELAY BT_TIMEOUT CONNECT_TIMEOUT
    set -l override RECONNECT_SOUNDBAR_$name
    if set -q $override
        set $name $$override
    end
    if test (count $$name) -ne 1
        echo "$SELF: $name requires one value" >&2
        exit 2
    end
end

set -l address_pattern '[0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){5}'
if not string match -qr -- "\\A$address_pattern\\z" "$MAC"
    echo "$SELF: MAC must be a six-octet Bluetooth address" >&2
    exit 2
end
set MAC (string upper -- $MAC)
for name in TRIES POWER_TRIES BT_TIMEOUT CONNECT_TIMEOUT
    if not string match -qr '\A[1-9][0-9]{0,4}\z' -- "$$name"; or test "$$name" -gt 86400
        echo "$SELF: $name must be an integer from 1 to 86400" >&2
        exit 2
    end
end
for name in DELAY POWER_DELAY
    if not string match -qr '\A[0-9]{1,5}(\.[0-9]{1,9})?\z' -- "$$name"; or test "$$name" -gt 86400
        echo "$SELF: $name must be 0 to 86400 seconds (up to 9 decimals)" >&2
        exit 2
    end
end

for dep in bluetoothctl busctl jq flock timeout sleep stat id seq
    if not command -q $dep
        echo "$SELF: $dep not found in PATH" >&2
        exit 3
    end
end

function bounded -a seconds
    set -e argv[1]
    command timeout -k 2 $seconds $argv </dev/null
    set -l rc $status
    if contains -- $rc 124 137
        echo "reconnect-soundbar.fish: $argv[1] timed out after $seconds s" >&2
    end
    return $rc
end

# Output one state and, for a permitted write, its exact D-Bus object path.
# Drain stdout directly into jq. A nonzero busctl status invalidates even a
# well-formed partial reply. Preserve both processes' diagnostics on stderr.
function read_state -a controller target seconds
    set -l observed (bounded $seconds busctl --system --timeout="$seconds"s --json=short call \
        org.bluez / org.freedesktop.DBus.ObjectManager GetManagedObjects |
        command jq -ers --arg controller $controller --arg target $target '
        def property($key; $sig; $kind):
            .value[$key]
            | if .type == $sig and (.data | type) == $kind then .data
              else error("invalid BlueZ property: " + $key) end;
        def objects($interface):
            .[] | select(.value | has($interface))
            | {key, value: .value[$interface]};
        def single_match:
            if length > 1 then error("ambiguous BlueZ address") else .[0] end;

        if length != 1 or .[0].type != "a{oa{sa{sv}}}"
           or (.[0].data | type) != "array" or (.[0].data | length) != 1
           or (.[0].data[0] | type) != "object"
        then error("invalid GetManagedObjects reply") else . end
        | .[0].data[0] | to_entries
        | ([objects("org.bluez.Adapter1")
            | select((property("Address"; "s"; "string") | ascii_upcase) == $controller)]
           | single_match) as $adapter
        | if $adapter == null then "no-controller"
          elif ($adapter | property("Powered"; "b"; "boolean") | not)
          then "off", $adapter.key
          else
            ([objects("org.bluez.Device1")
              | select(property("Adapter"; "o"; "string") == $adapter.key)
              | select((property("Address"; "s"; "string") | ascii_upcase) == $target)]
             | single_match) as $device
            | if $device == null then "missing"
              elif ($device | property("Connected"; "b"; "boolean"))
                   and any(objects("org.bluez.MediaTransport1");
                       property("Device"; "o"; "string") == $device.key and
                       (property("UUID"; "s"; "string") | ascii_downcase) ==
                       "0000110a-0000-1000-8000-00805f9b34fb")
              then "ready"
              else "connect", $device.key end
          end'
        set -l rc $pipestatus
        test $rc[1] -eq 0; and test $rc[2] -eq 0)
    if test $status -eq 0
        printf '%s\n' $observed
    else
        echo unreadable
    end
end

set -l runtime "$XDG_RUNTIME_DIR"
if not set -q XDG_RUNTIME_DIR
    set runtime /run/user/(command id -u)
end
if not string match -q '/*' -- "$runtime"; or not test -d "$runtime"; or not test -O "$runtime"
    echo "$SELF: a user-owned absolute runtime directory is required for locking" >&2
    exit 7
end
set -l runtime_mode (command stat -Lc '%a' -- "$runtime")
if test $status -ne 0; or test "$runtime_mode" != 700
    echo "$SELF: runtime directory must have mode 0700: $runtime" >&2
    exit 7
end
set -l lock "$runtime/reconnect-soundbar-$MAC.lock"
if test -L "$lock"; or test -e "$lock" -a ! -f "$lock"
    echo "$SELF: expected a regular lock file at $lock" >&2
    exit 7
end

# Holding the open file description keeps the lock across bounded child calls.
# Never unlink this file during a run: another opener must see the same inode.
begin
    command flock --nonblock --conflict-exit-code 7 0
    set -l lock_rc $status
    if test $lock_rc -ne 0
        if test $lock_rc -eq 7
            echo "$SELF: another reconnect is running for $MAC" >&2
        else
            echo "$SELF: could not lock $lock (flock status $lock_rc)" >&2
        end
        exit 7
    end

    set -l controller ''
    set -l discovery_error
    set -l state no-controller
    for poll in (command seq $POWER_TRIES)
        if test -z "$controller"
            set -l show (bounded $BT_TIMEOUT bluetoothctl show)
            set -l show_rc $status
            set state unreadable
            set discovery_error "$SELF: bluetoothctl show returned status $show_rc without a usable controller header"
            if set -q show[1]
                set discovery_error $discovery_error "$SELF: show output: "(string escape -- "$show[1]")
            end
            if contains -- 'No default controller available' $show
                set state no-controller
            end
            if test $show_rc -eq 0
                set -l header (string match -rg -- \
                    "\\AController ($address_pattern)(?: \\([A-Za-z0-9_-]+\\))?\\z" $show)
                if test (count $header) -eq 1
                    set controller (string upper -- $header)
                end
            end
        end
        if test -n "$controller"
            set state (read_state $controller $MAC $BT_TIMEOUT)
            switch $state[1]
                case ready connect missing
                    break
                case off
                    bounded $BT_TIMEOUT busctl --system --timeout="$BT_TIMEOUT"s \
                        set-property org.bluez $state[2] org.bluez.Adapter1 Powered b true >/dev/null
            end
        end
        if test $poll -lt $POWER_TRIES; or test "$state[1]" = off
            command sleep $POWER_DELAY
        end
    end
    # The last power write also gets a fresh observation before we decide.
    if test "$state[1]" = off
        set state (read_state $controller $MAC $BT_TIMEOUT)
    end

    if contains -- $state[1] ready connect missing
        for round in (command seq $TRIES)
            if test "$state[1]" = ready
                exit 0
            end
            if test "$state[1]" = connect
                bounded $CONNECT_TIMEOUT busctl --system --timeout="$CONNECT_TIMEOUT"s \
                    call org.bluez $state[2] org.bluez.Device1 ConnectProfile s \
                    0000110b-0000-1000-8000-00805f9b34fb >/dev/null
            end
            command sleep $DELAY
            set state (read_state $controller $MAC $BT_TIMEOUT)
        end
    end

    switch $state[1]
        case ready
            exit 0
        case connect
            echo "$SELF: no confirmed A2DP playback transport for $MAC after $TRIES retry rounds" >&2
            exit 1
        case no-controller off
            echo "$SELF: default controller unavailable or unpowered" >&2
            exit 4
        case missing
            echo "$SELF: $MAC unavailable on controller $controller after $TRIES retry rounds" >&2
            exit 5
        case '*'
            if test -z "$controller"
                printf '%s\n' $discovery_error >&2
            else
                echo "$SELF: could not read a valid BlueZ state for controller $controller" >&2
            end
            exit 6
    end
end 0>>"$lock"
# A failed redirection skips the whole block.
echo "$SELF: could not open $lock" >&2
exit 7
