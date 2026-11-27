# reconnect-soundbar

![version](https://img.shields.io/badge/version-1.6.0-informational)

Host-initiated Bluetooth A2DP reconnect for a Yamaha SR-C20A soundbar, run as
a systemd **user** unit. The soundbar does not reliably re-initiate its A2DP
link after power-on, and BlueZ's policy plugin retries only after a link loss
or a host suspend, never after a clean disconnect, so the host drives it.

## Requirements

- fish 3.6 or newer
- systemd with a user instance
- BlueZ with `bluetoothctl` (`bluez-utils` on Arch and CachyOS); `timeout(1)`
  and `sleep(1)` from coreutils
- Device already paired, bonded, and trusted

## Install

```fish
mkdir -p ~/.local/bin ~/.config/systemd/user
install -m0755 reconnect-soundbar.fish ~/.local/bin/reconnect-soundbar.fish
install -m0644 reconnect-soundbar.service \
    ~/.config/systemd/user/reconnect-soundbar.service
systemctl --user daemon-reload
systemctl --user enable reconnect-soundbar.service
```

The unit is `WantedBy=default.target`, so it runs once when the user manager
starts: at login, or at boot if lingering is on
(`loginctl enable-linger $USER`). WirePlumber registers its A2DP endpoints
with BlueZ only while you have an active seat session, unless its
`monitor.bluez.seat-monitoring` feature is `disabled`, so a run at boot can
end before A2DP is possible; with lingering on, the unit does not run again
at login.

## Uninstall

```fish
systemctl --user disable --now reconnect-soundbar.service
rm -f ~/.config/systemd/user/reconnect-soundbar.service \
    ~/.local/bin/reconnect-soundbar.fish
systemctl --user daemon-reload
```

`loginctl disable-linger $USER` only if this unit was the reason it was on;
other units may rely on it.

## Verify

```fish
fish --no-execute ~/.local/bin/reconnect-soundbar.fish
systemd-analyze --user verify ~/.config/systemd/user/reconnect-soundbar.service
systemctl --user start reconnect-soundbar.service
systemctl --user show -p Result -p ExecMainStatus reconnect-soundbar.service
journalctl --user -u reconnect-soundbar.service -b
bluetoothctl info 00:19:01:C1:02:50 | string match -- '*Connected: yes*'
pw-cli ls Node | string match -- '*bluez_output.00_19_01_C1_02_50.*'
```

`systemctl --user status` shows `inactive (dead)` after a successful run: the
unit is a `Type=oneshot` without `RemainAfterExit=`. Read `show` for the
result. The `pw-cli` line prints the soundbar's PipeWire sink, which exists
only while A2DP is up.

## Usage

```
reconnect-soundbar.fish [-h|--help] [-V|--version]
```

No positional arguments. An unknown flag or a stray argument exits `2`, also
alongside `--help`.

1. Checks that `bluetoothctl`, `timeout` and `sleep` are on `PATH`, and
   validates every tunable.
2. Issues `bluetoothctl power on` (status ignored), then polls `show` for
   `Powered: yes` up to `POWER_TRIES` times, `POWER_DELAY` seconds apart.
3. Up to `TRIES` times: checks `Connected: yes`, else `connect`, then waits
   `DELAY`. A final check follows the last attempt. A device that `info`
   reports not available on the default controller exits `5` at once.

Every `bluetoothctl` call is wrapped in `timeout -k 2`: `bluetoothctl` blocks
indefinitely when `bluetoothd` is unreachable. Its own `--timeout` bounds that
wait only since BlueZ 5.79, and only once the system bus connection is up;
`timeout(1)` bounds the whole call on every version. Probes get `BT_TIMEOUT`;
`connect` gets the longer `CONNECT_TIMEOUT`, since a page timeout can outlast a
probe bound and a cut there loses the failure line. All calls act on the
default controller. Diagnostics go to stderr; stdout stays silent.

| Code | Meaning |
|---|---|
| 0 | connected — already, or within `TRIES` attempts |
| 1 | not connected after `TRIES` attempts; last `connect` output echoed |
| 2 | usage error, or an invalid tunable |
| 3 | a required command not found on `PATH` |
| 4 | controller never reported `Powered: yes`; `power on` output echoed |
| 5 | device not available on the default controller; stops before `connect` |

Exit `4` in practice means rfkill, no adapter, an unreachable `bluetoothd`, or
an adapter that registered only after the `power on` call while
`/etc/bluetooth/main.conf` sets `AutoEnable=false`. Exit `1` also says when
the last `connect` timed out, and exit `4` when the last `show` did. Exit `5`
in practice means a wrong `MAC` or a device not paired with the default
controller; the check precedes `connect`, which on BlueZ 5.87 and later never
returns for a device the controller does not know.

## Tunables

Edit the `set -l` lines near the top of `reconnect-soundbar.fish`. Counts and
timeouts are positive integers; delays take `N` or `N.N` (not `.5`). An
invalid value exits `2` naming the tunable.

| Tunable | Default | Meaning |
|---|---|---|
| `MAC` | `00:19:01:C1:02:50` | target device address |
| `TRIES` | 5 | connect attempt count |
| `DELAY` | 3 | seconds between connect attempts |
| `POWER_TRIES` | 10 | controller power-on poll count |
| `POWER_DELAY` | 1 | seconds between power-on polls |
| `BT_TIMEOUT` | 5 | seconds before a probe `bluetoothctl` call is killed |
| `CONNECT_TIMEOUT` | 15 | seconds before a `connect` call is killed |

Worst case, every call hangs and ignores SIGTERM (`-k 2` adds 2 s per call):

```
(BT_TIMEOUT + 2) * (POWER_TRIES + TRIES + 2)
  + (CONNECT_TIMEOUT + 2) * TRIES
  + (POWER_TRIES - 1) * POWER_DELAY
  + TRIES * DELAY
```

228 seconds at the defaults, under `TimeoutStartSec=300` in the unit. Raise
the unit timeout with the tunables, or systemd reports `Result=timeout` instead
of the script's exit code.

## Notes

- No `After=bluetooth.target`: the user manager's own `bluetooth.target` only
  marks a controller as present, and a user unit cannot order itself after the
  system's `bluetooth.service`. Readiness is handled by the power-on poll.
- No `ConditionPathExists=`: a missing script fails visibly (203/EXEC) instead
  of skipping silently.
- No lock: running the script by hand while the unit runs races two connect
  loops against the same MAC.
- A `connect` that fails right after the soundbar powers on is its radio not
  connectable (page scanning) yet; toggle the soundbar input or discoverable
  mode.
- `Connected: yes` is the device link (`Device1.Connected`), not A2DP itself:
  BlueZ reports a `connect` as successful once any one profile connects, and
  A2DP connects only after the audio server (PipeWire, through WirePlumber)
  has registered its endpoints with BlueZ.

## Files

| Path | Mode |
|---|---|
| `~/.local/bin/reconnect-soundbar.fish` | 0755 |
| `~/.config/systemd/user/reconnect-soundbar.service` | 0644 |
