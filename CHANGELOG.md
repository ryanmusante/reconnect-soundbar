# Changelog

## 1.5.6 - 2026-09-03

- README trimmed to essentials; script and unit comments cut to single
  lines. No behavior change.
- CHANGELOG: history condensed to shipped changes; versions and dates kept.


## 1.5.5 - 2026-09-02

- Script: the exit-`4` "last show timed out" note now also fires on rc 137
  (`-k 2` SIGKILL), not only on 124.
- README: exit `4` also covers an unreachable `bluetoothd`.


## 1.5.4 - 2026-08-29

- README: `AutoEnable` defaults to true, so exit `4` means rfkill, an
  override, or no adapter; why the unit exists; why `--timeout` is unused.


## 1.5.3 - 2026-08-29

- README: delays take `N` or `N.N`; `.5` exits `2`.


## 1.5.2 - 2026-08-28

- Script: quote the tunable and `MAC` expansions in validation, so a
  multi-element value such as `set -l BT_TIMEOUT 5 5` exits `2`.


## 1.5.1 - 2026-08-28

- README: `power on` output is captured with stderr merged and echoed on
  exit `4`.


## 1.5.0 - 2026-08-15

- Script: new tunable `CONNECT_TIMEOUT` (default 15) bounds `connect`
  separately; a page timeout can outlast `BT_TIMEOUT`.
- Script: every `bluetoothctl` call uses `timeout -k 2`; `power on` output
  and the final `show` status feed the exit-`4` diagnostic.
- Unit: `TimeoutStartSec=` 240 -> 300; worst case at the defaults is 228 s.


## 1.4.2 - 2026-08-11

- Script: fold the post-loop check into the loop (`seq 0 $TRIES`); drop the
  `VERSION` constant. Call counts and timing unchanged.
- Unit: drop `RemainAfterExit=no` (the systemd default).


## 1.4.1 - 2026-08-09

- Script: preflight `sleep`; when absent, exit `3` naming it. A missing
  `seq` needs no check; fish supplies a fallback function.
- README: require `sleep(1)`; exit-`3` row generalized.


## 1.4.0 - 2026-08-09

- Script: reject stray arguments before `--help`/`--version`; echo every
  line of the last `connect` output on exit `1`; no line over 80 columns.
- README: add Usage; correct the fish floor rationale (`command -q`, 3.1).


## 1.3.0 - 2026-08-09

- Script: bound every `bluetoothctl` call with `timeout $BT_TIMEOUT`; it
  blocks indefinitely without `bluetoothd` and rode to `TimeoutStartSec`.
- Script: new tunable `BT_TIMEOUT` (default 5); require `timeout(1)`.
- Script: validate all tunables (exit `2` naming the tunable); echo the last
  `connect` output on exit `1`; discard probe stderr.
- Unit: `TimeoutStartSec=` 180 -> 240.
- README: GFM tables; document `BT_TIMEOUT`, the worst-case formula and the
  default-controller assumption.


## 1.2.0 - 2026-08-09

- Unit: drop `After=bluetooth.target`, which nothing in the user namespace
  pulls in; add `TimeoutStartSec=180` and `NoNewPrivileges=yes`.
- Script: power-on poll is a hard gate (exit `4`); add `--help`, `--version`,
  stray-argument exit `2` and a `bluetoothctl` preflight (exit `3`).
- Script: `set -l` tunables, so sourcing leaks nothing; stdout silent.
- README: exit-code table, uninstall, `systemctl --user show` verification.


## 1.1.0 - 2026-07-04

- Script: `power on` guard, polling `show` for `Powered: yes`
  (`POWER_TRIES` x `POWER_DELAY`) before connecting.
- Unit: drop `Wants=bluetooth.target`; keep `After=` for ordering.


## 1.0.0 - 2026-06-21

- Initial release: fish retry loop (`TRIES` x `DELAY`) around `bluetoothctl
  connect`, as a systemd user oneshot unit.
