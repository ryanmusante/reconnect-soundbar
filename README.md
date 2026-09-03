# reconnect-soundbar

![version](https://img.shields.io/badge/version-1.5.5-informational)

Host-initiated Bluetooth A2DP reconnect for a Yamaha SR-C20A soundbar, run as
a systemd **user** unit. The soundbar does not reliably re-initiate its A2DP
link after power-on, so the host drives the reconnect.

## Requirements

- fish 3.6 or newer (project compatibility floor; the newest feature used is
  `command -q`, whose existence-query form was added in fish 3.1)
- systemd with a user instance. Directives used: `Description=`,
  `Type=oneshot`, `ExecStart=` with `%h`, `TimeoutStartSec=`,
  `NoNewPrivileges=`, `WantedBy=`
- BlueZ with `bluetoothctl`
- `timeout(1)` and `sleep(1)` from coreutils
- Device already paired, bonded, and trusted (`Paired: yes`, `Bonded: yes`,
  `Trusted: yes`)

## Usage

```
reconnect-soundbar.fish [-h|--help] [-V|--version]
```

| Flag | Effect |
|---|---|
| `-h`, `--help` | print usage and the exit-code list, exit `0` |
| `-V`, `--version` | print the version, exit `0` |

The script takes no positional arguments. An unknown flag or a stray argument
exits `2`, and the stray-argument check runs before `--help` and `--version`,
so `--help extra` is an error rather than a help screen.

## Behavior

The unit is `WantedBy=default.target`, so it runs when the **user manager**
starts — at login, or at boot if lingering is enabled. It is not tied to
graphical-session start.

1. Rejects unknown flags and stray arguments, checks that `bluetoothctl`,
   `timeout` and `sleep` are on `PATH`, and validates every tunable.
2. Issues `bluetoothctl power on`, then polls `bluetoothctl show` for
   `Powered: yes` up to `POWER_TRIES` times, `POWER_DELAY` seconds apart. The
   status of `power on` is ignored on purpose — an already-powered controller
   can fail it — and the poll is the authority on readiness. If the controller
   never reports powered, the script exits `4` without attempting to connect,
   echoing any `power on` output and noting a timed-out final `show`.
3. Loops up to `TRIES` times: check `Connected: yes` first, then `connect`,
   then wait `DELAY`. A final check follows the last attempt. On failure every
   line of the last `connect` attempt's output is echoed to stderr.

Every `bluetoothctl` invocation is wrapped in `timeout -k 2`, because
`bluetoothctl` blocks indefinitely when `bluetoothd` is unreachable rather than
failing — and its own `--timeout` option does not cover that wait. Probe calls
are bounded by `BT_TIMEOUT`; `connect` gets the longer `CONNECT_TIMEOUT`, since
a controller page timeout can outlast `BT_TIMEOUT` and a cut there loses the
failure line that names the cause. Without the wrapper the unit hangs until
`TimeoutStartSec` rather than exiting.

`bluetoothctl` output is consumed, not shown, except on two failure paths:
exit `1` echoes the last `connect` attempt's output and exit `4` the
`power on` output, both captured with stderr merged. `show` and `info`
stderr is discarded. The script's own diagnostics go to stderr only, and
stdout stays silent.

The script acts on the default controller. `bluetoothctl show` itself accepts
a controller argument, but the script's `power on`, `show`, `connect` and
`info` calls do not pass one, so a multi-adapter host uses the default.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | connected — already, or within `TRIES` attempts |
| 1 | not connected after `TRIES` attempts |
| 2 | usage error, or an invalid tunable |
| 3 | a required command not found on `PATH` |
| 4 | controller never reported `Powered: yes` |

## Install

```fish
mkdir -p ~/.local/bin ~/.config/systemd/user
install -m0755 reconnect-soundbar.fish ~/.local/bin/reconnect-soundbar.fish
install -m0644 reconnect-soundbar.service \
    ~/.config/systemd/user/reconnect-soundbar.service
systemctl --user daemon-reload
systemctl --user enable reconnect-soundbar.service
```

For the unit to fire before login (pre-login boot), additionally enable
lingering:

```fish
loginctl enable-linger $USER
```

## Uninstall

```fish
systemctl --user disable --now reconnect-soundbar.service
rm -f ~/.config/systemd/user/reconnect-soundbar.service \
    ~/.local/bin/reconnect-soundbar.fish
systemctl --user daemon-reload
```

Lingering is a per-user setting that other units may also rely on. Disable it
only if this unit was the reason it was enabled:

```fish
loginctl disable-linger $USER
```

## Verify

```fish
fish --no-execute ~/.local/bin/reconnect-soundbar.fish
~/.local/bin/reconnect-soundbar.fish --version
systemd-analyze --user verify ~/.config/systemd/user/reconnect-soundbar.service
systemctl --user is-enabled reconnect-soundbar.service
systemctl --user start reconnect-soundbar.service
systemctl --user show -p Result -p ExecMainStatus reconnect-soundbar.service
journalctl --user -u reconnect-soundbar.service -b
bluetoothctl info 00:19:01:C1:02:50 | string match -- '*Connected: yes*'
```

`systemctl --user status` reports `inactive (dead)` after a **successful** run,
because the unit is a `Type=oneshot` that does not set `RemainAfterExit=`. Use
the `show` line above to read the real result.

## Tunables

Edit the `set -l` lines near the top of `reconnect-soundbar.fish`. The counts
and both timeouts must be positive integers; the delays take `N` or `N.N`
(`0.5`, not `.5`). An invalid value exits `2` with a message naming the
tunable.

| Tunable | Default | Meaning |
|---|---|---|
| `MAC` | `00:19:01:C1:02:50` | target device address |
| `TRIES` | 5 | connect attempt count |
| `DELAY` | 3 | seconds between connect attempts |
| `POWER_TRIES` | 10 | controller power-on poll count |
| `POWER_DELAY` | 1 | seconds between power-on polls |
| `BT_TIMEOUT` | 5 | seconds before a probe `bluetoothctl` call is killed |
| `CONNECT_TIMEOUT` | 15 | seconds before a `connect` call is killed |

Worst case, every call hangs to its timeout and ignores SIGTERM (`-k 2` adds
two seconds per call before SIGKILL):

```
(BT_TIMEOUT + 2) * (POWER_TRIES + TRIES + 2)
  + (CONNECT_TIMEOUT + 2) * TRIES
  + (POWER_TRIES - 1) * POWER_DELAY
  + TRIES * DELAY
```

228 seconds at the defaults, against `TimeoutStartSec=300` in the unit. Raise
the unit's timeout if you raise the tunables, or systemd will SIGTERM the run
and report `Result=timeout` instead of the script's own exit code.

## Notes

- The unit carries no `After=bluetooth.target`. systemd does ship a
  `bluetooth.target` in the **user** namespace, but nothing in that namespace
  pulls it in — per systemd.special(7) a passive target is pulled in by the
  provider, and the provider here is BlueZ, a system service that pulls in the
  separate **system** target. Ordering only binds within a single job
  transaction, so the dependency could never fire. Adapter readiness is
  handled in the script instead.
- A missing or non-executable script produces a visible unit failure
  (status 203/EXEC) rather than a silent skip. This is deliberate; no
  `ConditionPathExists=` guard is set.
- There is no lock around the connect loop. systemd serialises repeated starts
  of the unit, but running the script by hand while the unit is running will
  race two connect loops against the same MAC.
- If a connect fails immediately after the soundbar powers on, its radio may
  not yet be advertising; toggle the soundbar input or its Bluetooth
  discoverable mode. No host-side change addresses that device behavior.
- BlueZ powers controllers on by itself: `AutoEnable` in the `[Policy]`
  section of `/etc/bluetooth/main.conf` defaults to true. The script's
  `power on` is a fallback, so exit `4` in practice means rfkill, an
  explicit `AutoEnable=false`, no adapter present, or an unreachable
  `bluetoothd` — the case the exit-`4` diagnostic flags with its
  timed-out-`show` note.
- BlueZ's policy plugin reconnects on its own only after a supervision
  timeout or a host suspend. A clean disconnect — the soundbar switched
  off at the device — is never retried, which is the gap this unit fills
  at user-manager start.
- `bluetoothctl --timeout` is not used. It does not bound the wait for
  `bluetoothd`, and when it is set the tool exits on that timer instead of
  when the command completes, so every fast call would burn the full
  timeout.

## Files

| Path | Mode |
|---|---|
| `~/.local/bin/reconnect-soundbar.fish` | 0755 |
| `~/.config/systemd/user/reconnect-soundbar.service` | 0644 |
