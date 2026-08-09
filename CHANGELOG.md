# Changelog

## 1.3.0 - 2026-08-09

- Script: bound every `bluetoothctl` invocation with `timeout $BT_TIMEOUT`.
  `bluetoothctl` blocks indefinitely when `bluetoothd` is unreachable instead of
  failing, so the unpatched script hung at its first call, never reached the
  power-on guard, and rode to `TimeoutStartSec` before systemd killed it —
  reporting `Result=timeout` rather than any documented exit code. Measured
  against BlueZ 5.72 with a live system bus and no `bluetoothd`: 1.2.0 was still
  blocked when killed at 40s; 1.3.0 exits `4` in 64s, matching its published
  worst-case budget. `bluetoothctl --timeout` does not cover the
  wait-for-bluetoothd phase and is not used.
- Script: add tunable `BT_TIMEOUT` (default 5) and require `timeout(1)`, which
  the dependency preflight now checks alongside `bluetoothctl`.
- Script: validate all tunables before use. Counts and `BT_TIMEOUT` must be
  positive integers, delays may be decimals, and `MAC` must be six colon-
  separated hex pairs. An invalid value exits `2` naming the tunable, instead of
  leaking a raw `seq` error and then misreporting the cause as an unpowered
  controller. This also rejects `TRIES=0` and `POWER_TRIES=0`, which 1.2.0
  accepted with nonsensical messages.
- Script: on the exit-`1` path, echo the last `connect` attempt's output to
  stderr. 1.2.0 discarded it, losing the actual failure reason — page timeout,
  not available, authentication failure — on the most common failure.
- Script: discard `bluetoothctl` stderr on the probe calls. 1.2.0 leaked 11
  lines per run, and roughly 33 with real BlueZ D-Bus assertions.
- Script: `argparse -n reconnect-soundbar.fish`, so a bad flag is reported with
  the script's name rather than `argparse:`.
- Unit: `TimeoutStartSec=` raised from 180 to 240, covering the new 134s
  worst case.
- No change to the connect-loop call pattern. Already-connected still issues
  zero `connect` calls, success within `TRIES` still stops at the first
  `Connected: yes`, and exit codes `0`, `1`, `3`, and `4` keep their meanings.
  Exit `2` now also covers an invalid tunable.
- README: exit-code and tunable tables converted from box drawing to GFM pipes
  so they render on GitHub; requirements now list the systemd directives used
  instead of claiming none are version-pinned; document `BT_TIMEOUT`, the
  revised worst-case formula, and the single-default-controller assumption.


## 1.2.0 - 2026-08-09

- Unit: drop `After=bluetooth.target`. systemd ships a `bluetooth.target` in the
  user namespace, but nothing in that namespace pulls it in — per
  systemd.special(7) a passive target is pulled in by its provider, and BlueZ is
  a system service that pulls in the separate system target. Ordering binds only
  within one job transaction, so the dependency never fired. The 1.1.0 note that
  it was "retained for ordering only" was wrong.
- Unit: add `TimeoutStartSec=180`. The default `DefaultTimeoutStartSec=90s`
  could be exceeded once the tunables were raised, in which case systemd would
  SIGTERM the run and report `Result=timeout`, masking the script's exit code.
- Unit: add `NoNewPrivileges=yes` and a version marker comment, making the unit
  the fourth version-sync site.
- Script: the power-on poll is now a hard gate. On exhaustion it writes to
  stderr and exits `4` instead of falling through and issuing connect attempts
  against an unpowered controller.
- Script: add `--help` and `--version`, reject stray arguments (exit `2`), and
  preflight `bluetoothctl` on `PATH` (exit `3`). A missing BlueZ previously
  produced 22 `Unknown command` errors before exiting `1`.
- Script: every failure path now writes a distinct diagnostic to stderr.
  Previously "controller never powered" and "device unreachable" produced
  byte-identical output.
- Script: discard `bluetoothctl` stdout chatter; stdout is now silent.
- Script: `set -l` instead of `set -g` for the tunables, so sourcing the file no
  longer leaks them into the caller's shell.
- Script: `--` separator on all `string match` calls; drop the wasted trailing
  `POWER_DELAY` after the final power-on poll.
- No change to the `TRIES`/`DELAY` connect loop, to the already-connected and
  connected-within-`TRIES` paths, or to exit codes `0` and `1`.
- README: correct three claims — the power-on guard waits *up to*
  `POWER_TRIES x POWER_DELAY` rather than until `Powered: yes`; the unit runs at
  user-manager start, not graphical-session start; the systemd version floor was
  unsubstantiated and is removed. Add exit-code table, uninstall section, and
  the `systemctl --user show` verification that a `RemainAfterExit=no` oneshot
  actually needs.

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
