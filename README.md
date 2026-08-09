# reconnect-soundbar

![version](https://img.shields.io/badge/version-1.2.0-informational)

Host-initiated Bluetooth A2DP reconnect for a Yamaha SR-C20A soundbar, run as a
systemd **user** unit. The soundbar does not reliably re-initiate its A2DP link
after power-on, so the host drives the reconnect.

## Requirements

- fish 3.6 or newer (project compatibility floor; nothing in the script requires
  a release newer than fish 2.7, which introduced `argparse`)
- systemd with a user instance — no directive used is version-pinned
- BlueZ with `bluetoothctl`
- Device already paired, bonded, and trusted (`Paired: yes`, `Bonded: yes`, `Trusted: yes`)

## Behavior

The unit is `WantedBy=default.target`, so it runs when the **user manager**
starts — at login, or at boot if lingering is enabled. It is not tied to
graphical-session start.

1. Rejects unknown flags or stray arguments, and checks that `bluetoothctl` is
   on `PATH`.
2. Issues `bluetoothctl power on`, then polls `bluetoothctl show` for
   `Powered: yes` up to `POWER_TRIES` times, `POWER_DELAY` seconds apart. If the
   controller never reports powered, it stops without attempting to connect.
3. Loops up to `TRIES` times: check `Connected: yes` first, then `connect`, then
   wait `DELAY`. A final check follows the last attempt.

All `bluetoothctl` output is discarded; the script writes only diagnostics, and
only to stderr.

## Exit codes

```
┌──────┬────────────────────────────────────────────────┐
│ CODE │ MEANING                                        │
├──────┼────────────────────────────────────────────────┤
│    0 │ connected — already, or within TRIES attempts  │
│    1 │ not connected after TRIES attempts             │
│    2 │ usage error (unknown flag or stray argument)   │
│    3 │ bluetoothctl not found on PATH                 │
│    4 │ controller never reported 'Powered: yes'       │
└──────┴────────────────────────────────────────────────┘
```

## Install

```fish
mkdir -p ~/.local/bin ~/.config/systemd/user
install -m0755 reconnect-soundbar.fish ~/.local/bin/reconnect-soundbar.fish
install -m0644 reconnect-soundbar.service ~/.config/systemd/user/reconnect-soundbar.service
systemctl --user daemon-reload
systemctl --user enable reconnect-soundbar.service
```

For the unit to fire before login (pre-login boot), additionally enable lingering:

```fish
loginctl enable-linger $USER
```

## Uninstall

```fish
systemctl --user disable --now reconnect-soundbar.service
rm -f ~/.config/systemd/user/reconnect-soundbar.service ~/.local/bin/reconnect-soundbar.fish
systemctl --user daemon-reload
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
bluetoothctl info 00:19:01:C1:02:50 | string match '*Connected: yes*'
```

`systemctl --user status` reports `inactive (dead)` after a **successful** run,
because the unit is `Type=oneshot` with `RemainAfterExit=no`. Use the `show`
line above to read the real result.

## Tunables

Edit the `set -l` lines near the top of `reconnect-soundbar.fish`:

- `TRIES` (default 5) — connect attempt count.
- `DELAY` (default 3) — seconds between connect attempts.
- `POWER_TRIES` (default 10) — controller power-on poll count.
- `POWER_DELAY` (default 1) — seconds between power-on polls.

Worst-case sleep budget is `(POWER_TRIES - 1) * POWER_DELAY + TRIES * DELAY`,
24 seconds at the defaults, plus however long the blocking `bluetoothctl
connect` calls take. The unit sets `TimeoutStartSec=180`; raise it if you raise
the tunables, or systemd will SIGTERM the run and report `Result=timeout`
instead of the script's own exit code.

## Notes

- The unit carries no `After=bluetooth.target`. systemd does ship a
  `bluetooth.target` in the **user** namespace, but nothing in that namespace
  pulls it in — per systemd.special(7) a passive target is pulled in by the
  provider, and the provider here is BlueZ, a system service that pulls in the
  separate **system** target. Ordering only binds within a single job
  transaction, so the dependency could never fire. Adapter readiness is handled
  in the script instead.
- A missing or non-executable script produces a visible unit failure
  (status 203/EXEC) rather than a silent skip. This is deliberate; no
  `ConditionPathExists=` guard is set.
- There is no lock around the connect loop. systemd serialises repeated starts
  of the unit, but running the script by hand while the unit is running will
  race two connect loops against the same MAC.
- If a connect fails immediately after the soundbar powers on, its radio may not
  yet be advertising; toggle the soundbar input or its Bluetooth discoverable
  mode. No host-side change addresses that device behavior.

## Files

| Path | Mode |
|---|---|
| `~/.local/bin/reconnect-soundbar.fish` | 0755 |
| `~/.config/systemd/user/reconnect-soundbar.service` | 0644 |
