Changes for reconnect-soundbar
==============================

Newest first. Versioning is MAJOR.MINOR.PATCH; an rN suffix marks a
revision that changes no code.


1.7.0 - 2026-12-06
------------------

  - script: request the remote Audio Sink profile and confirm that BlueZ
    exposes a playback transport for the connected device on the selected
    adapter. An idle transport qualifies before playback starts.
  - script: retry adapter discovery and power-on during startup. Allow the
    target device to appear during the retry window and check again after
    the last connection attempt.
  - script: serialize reconnects for the same user and address. Exit 6
    reports an unreadable device state. Exit 7 reports a lock problem.
  - configuration: accept RECONNECT_SOUNDBAR_ environment overrides for all
    seven settings. The shipped address and retry defaults are preserved.
  - unit: allow 360 seconds for the expanded checks.
  - docs: add upgrade instructions for locally edited 1.6 scripts, user-unit
    configuration, profile verification and an on-device playback check.
  - tests: exercise connection outcomes, controller startup, probe failures
    and conflicting runs without Bluetooth hardware.
  - release: restore the version and date in the script and service headers.
    Check both headers, the README and the installed script's version output
    against the current changelog entry.
  - license: add the MIT License and SPDX identifiers to the script, service
    and test suite.


1.6.0 - 2026-11-26
------------------

  - script: new exit `5` when `info` reports the device not available on
    the default controller; BlueZ 5.87+ `connect` never returns for it.
  - readme: exit `5`; WirePlumber's seat gate on A2DP endpoints lifts with
    its `monitor.bluez.seat-monitoring` feature set to `disabled`.


1.5.8 - 2026-11-21
------------------

  - release: 1.5.7 was never tagged; 1.5.8 publishes it unchanged but for
    the version strings.


1.5.7 - 2026-11-21
------------------

  - script: an unexpected argument prints escaped, so an empty one shows as
    `''`.
  - script: exit `1` also notes when the last `connect` timed out, as exit
    `4` does for `show`.
  - script: the `power on` comment names what fails it: no adapter yet, a
    pending power change, or rfkill; an already-powered controller succeeds.
  - readme: `bluetoothctl --timeout` bounds the wait for an unreachable
    `bluetoothd` only since BlueZ 5.79, once the system bus is up;
    `bluez-utils` ships `bluetoothctl` on Arch and CachyOS.
  - readme: the user manager has its own `bluetooth.target`, which only marks
    a controller as present; exit `4` from `AutoEnable=false` needs an
    adapter that registers after `power on`.
  - readme: under lingering, a run at boot can end before WirePlumber offers
    A2DP endpoints, and it does not repeat at login.
  - readme: `Connected: yes` is the device link, not A2DP, so Verify also
    checks the soundbar's PipeWire sink.
  - readme: the power-on note says connectable (page scanning), not
    advertising, which is LE wording.


1.5.6 r1 - 2026-10-29
---------------------

  - changelog: use the kernel.org layout, with lowercase tags and `docs:` on
    the one untagged bullet; text, versions and dates kept.


1.5.6 - 2026-09-03
------------------

  - docs: README trimmed to essentials; script and unit comments cut to single
    lines. No behavior change.
  - changelog: history condensed to shipped changes; versions and dates kept.


1.5.5 - 2026-09-02
------------------

  - script: the exit-`4` "last show timed out" note now also fires on rc 137
    (`-k 2` SIGKILL), not only on 124.
  - readme: exit `4` also covers an unreachable `bluetoothd`.


1.5.4 - 2026-08-29
------------------

  - readme: `AutoEnable` defaults to true, so exit `4` means rfkill, an
    override, or no adapter; why the unit exists; why `--timeout` is unused.


1.5.3 - 2026-08-29
------------------

  - readme: delays take `N` or `N.N`; `.5` exits `2`.


1.5.2 - 2026-08-28
------------------

  - script: quote the tunable and `MAC` expansions in validation, so a
    multi-element value such as `set -l BT_TIMEOUT 5 5` exits `2`.


1.5.1 - 2026-08-28
------------------

  - readme: `power on` output is captured with stderr merged and echoed on
    exit `4`.


1.5.0 - 2026-08-15
------------------

  - script: new tunable `CONNECT_TIMEOUT` (default 15) bounds `connect`
    separately; a page timeout can outlast `BT_TIMEOUT`.
  - script: every `bluetoothctl` call uses `timeout -k 2`; `power on` output
    and the final `show` status feed the exit-`4` diagnostic.
  - unit: `TimeoutStartSec=` 240 -> 300; worst case at the defaults is 228 s.


1.4.2 - 2026-08-11
------------------

  - script: fold the post-loop check into the loop (`seq 0 $TRIES`); drop the
    `VERSION` constant. Call counts and timing unchanged.
  - unit: drop `RemainAfterExit=no` (the systemd default).


1.4.1 - 2026-08-09
------------------

  - script: preflight `sleep`; when absent, exit `3` naming it. A missing
    `seq` needs no check; fish supplies a fallback function.
  - readme: require `sleep(1)`; exit-`3` row generalized.


1.4.0 - 2026-08-09
------------------

  - script: reject stray arguments before `--help`/`--version`; echo every
    line of the last `connect` output on exit `1`; no line over 80 columns.
  - readme: add Usage; correct the fish floor rationale (`command -q`, 3.1).


1.3.0 - 2026-08-09
------------------

  - script: bound every `bluetoothctl` call with `timeout $BT_TIMEOUT`; it
    blocks indefinitely without `bluetoothd` and rode to `TimeoutStartSec`.
  - script: new tunable `BT_TIMEOUT` (default 5); require `timeout(1)`.
  - script: validate all tunables (exit `2` naming the tunable); echo the last
    `connect` output on exit `1`; discard probe stderr.
  - unit: `TimeoutStartSec=` 180 -> 240.
  - readme: GFM tables; document `BT_TIMEOUT`, the worst-case formula and the
    default-controller assumption.


1.2.0 - 2026-08-09
------------------

  - unit: drop `After=bluetooth.target`, which nothing in the user namespace
    pulls in; add `TimeoutStartSec=180` and `NoNewPrivileges=yes`.
  - script: power-on poll is a hard gate (exit `4`); add `--help`,
    `--version`, stray-argument exit `2` and a `bluetoothctl` preflight (exit
    `3`).
  - script: `set -l` tunables, so sourcing leaks nothing; stdout silent.
  - readme: exit-code table, uninstall, `systemctl --user show` verification.


1.1.0 - 2026-07-04
------------------

  - script: `power on` guard, polling `show` for `Powered: yes` (`POWER_TRIES`
    x `POWER_DELAY`) before connecting.
  - unit: drop `Wants=bluetooth.target`; keep `After=` for ordering.


1.0.0 - 2026-06-21
------------------

  - initial release: fish retry loop (`TRIES` x `DELAY`) around `bluetoothctl
    connect`, as a systemd user oneshot unit.
