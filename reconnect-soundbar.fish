#!/usr/bin/env fish
# reconnect-soundbar.fish v1.1.0 (2026-07-04) - host-initiated A2DP reconnect for Yamaha SR-C20A
set -g MAC 00:19:01:C1:02:50
set -g TRIES 5
set -g DELAY 3
set -g POWER_TRIES 10
set -g POWER_DELAY 1
bluetoothctl power on
for i in (seq $POWER_TRIES)
    if bluetoothctl show | string match -q "*Powered: yes*"
        break
    end
    sleep $POWER_DELAY
end
for i in (seq $TRIES)
    if bluetoothctl info $MAC | string match -q "*Connected: yes*"
        exit 0
    end
    bluetoothctl connect $MAC
    sleep $DELAY
end
bluetoothctl info $MAC | string match -q "*Connected: yes*"; or exit 1
