# Changelog

## 1.1.0 - 2026-07-04

- Add controller power-on guard: script now issues `bluetoothctl power on` and
  polls `bluetoothctl show` for `Powered: yes` (POWER_TRIES x POWER_DELAY) before
  attempting to connect, closing the post-boot adapter-not-ready race.
- Add tunables POWER_TRIES (default 10) and POWER_DELAY (default 1).
- Unit: drop `Wants=bluetooth.target`; retain `After=bluetooth.target` for ordering
  only. bluetooth.target is a passive device target and must not be pulled in by a
  consumer per systemd.special(7).
- No change to the TRIES/DELAY connect loop or exit-code contract.

## 1.0.0 - 2026-06-21

- Initial release: host-initiated A2DP reconnect for Yamaha SR-C20A as a systemd
  user oneshot unit.
- fish retry loop (TRIES x DELAY) around `bluetoothctl connect`, matching on
  `Connected: yes`; exit 0 on success, exit 1 after exhausting attempts.
- Unit uses `Type=oneshot`, `ExecStart=%h/...`, `WantedBy=default.target`.
