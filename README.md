# reconnect-soundbar

![shell](https://img.shields.io/badge/shell-fish%203.6%2B-blue)
![init](https://img.shields.io/badge/init-systemd%20%E2%89%A5250-green)
![version](https://img.shields.io/badge/version-1.1.0-informational)

Host-initiated Bluetooth A2DP reconnect for a Yamaha SR-C20A soundbar, run as a
systemd **user** unit at graphical-session start. The soundbar does not reliably
re-initiate its A2DP link after power-on, so the host drives the reconnect.

## Requirements

- fish 3.6 or newer
- systemd 250 or newer (user instance)
- BlueZ with `bluetoothctl`
- Device already paired, bonded, and trusted (`Paired: yes`, `Bonded: yes`, `Trusted: yes`)

## Behavior

- Powers the controller on and waits until `Powered: yes` before attempting to connect.
- Already connected: exits `0` with zero `connect` calls.
- Connects within `TRIES`: exits `0`, stopping on the first `Connected: yes`.
- Never connects: exits `1` after `TRIES` attempts.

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

## Verify

```fish
fish --no-execute ~/.local/bin/reconnect-soundbar.fish
systemd-analyze --user verify ~/.config/systemd/user/reconnect-soundbar.service
systemctl --user is-enabled reconnect-soundbar.service
systemctl --user start reconnect-soundbar.service
systemctl --user status reconnect-soundbar.service
bluetoothctl info 00:19:01:C1:02:50 | string match '*Connected: yes*'
```

## Tunables

Edit the `set -g` lines at the top of `reconnect-soundbar.fish`:

- `TRIES` (default 5) — connect attempt count.
- `DELAY` (default 3) — seconds between connect attempts.
- `POWER_TRIES` (default 10) — controller power-on poll count.
- `POWER_DELAY` (default 1) — seconds between power-on polls.

## Notes

- `bluetooth.target` is a passive device target, so the unit only orders **after** it
  (`After=`) and does not pull it in. Adapter readiness is handled in the script rather
  than through unit dependencies, which a user unit cannot reliably express against the
  system-level `bluetooth.service`.
- If a connect fails immediately after the soundbar powers on, its radio may not yet be
  advertising; toggle the soundbar input or its Bluetooth discoverable mode. No host-side
  change addresses that device behavior.

## Files

| Path | Mode |
|---|---|
| `~/.local/bin/reconnect-soundbar.fish` | 0755 |
| `~/.config/systemd/user/reconnect-soundbar.service` | 0644 |
