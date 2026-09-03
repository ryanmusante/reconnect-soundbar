# Changelog

## 1.5.5 - 2026-09-02

- Script: exit `4` now also notes a final `show` that `-k 2` had to
  SIGKILL; `timeout` returns 137 there, not 124, and the note was skipped.
- Script: measured pre-fix with a `show` that ignores SIGTERM: exit `4`
  after `POWER_TRIES` polls, no "last show timed out" line on stderr.
- README: correction to 1.5.4. Exit `4` also covers an unreachable
  `bluetoothd`, which the new `AutoEnable` note left off its list.
- Unit: no behavior change; version marker only.
- Verified on fish 3.7.0 and 4.8.1: every other scenario keeps its exit
  code, call count and sleep total; only the SIGKILL arm gains a line.


## 1.5.4 - 2026-08-29

- README: note that BlueZ powers controllers by itself. `AutoEnable`
  defaults to true, so exit `4` means rfkill, an override, or no adapter.
- README: note the gap this unit fills. BlueZ retries only after a
  supervision timeout or a suspend, never after a clean disconnect.
- README: record why `bluetoothctl --timeout` stays unused; when set the
  tool exits on that timer instead of when the command completes.
- No script or unit behavior change; version markers only.


## 1.5.3 - 2026-08-29

- README: state the accepted delay grammar. `DELAY` and `POWER_DELAY` take
  `N` or `N.N`; the leading-dot form `.5` exits `2` though `sleep` takes it.
- No script or unit behavior change; version markers only.


## 1.5.2 - 2026-08-28

- Script: quote the tunable and `MAC` expansions in the validation, so a
  multi-element edit such as `set -l BT_TIMEOUT 5 5` now exits `2`.
- Script: unquoted, `string match` passes when any one element matches;
  the second word then reached `timeout` as the command to run.
- Script: measured pre-fix: `BT_TIMEOUT` as `5 5` made zero `bluetoothctl`
  calls and exited `4` blaming an unpowered controller.
- Script: measured pre-fix: `DELAY` as `3 3` passed both words to `sleep`,
  which sums its arguments, silently doubling the settle time.
- Single-token values are unchanged: identical exit codes, call counts and
  timing across the certified scenario set on fish 3.7.0 and 4.8.1.


## 1.5.1 - 2026-08-28

- README: correct the stream summary left stale by 1.5.0. The `power on`
  output is captured with stderr merged and echoed on exit `4`.
- No script or unit behavior change; version markers only.


## 1.5.0 - 2026-08-15

- Script: bound the `connect` call separately with new tunable
  `CONNECT_TIMEOUT` (default 15), validated like the other integers.
- Script: a controller page timeout can outlast `BT_TIMEOUT`; the failure
  line then arrived after the kill and the exit-`1` diagnostic lost it.
- Script: without any bound, `connect` rides bluetoothctl's 300-second
  D-Bus client timeout, so the wrapper is split rather than dropped.
- Script: wrap every `bluetoothctl` call with `timeout -k 2`, escalating
  to SIGKILL when SIGTERM is ignored instead of holding the unit open.
- Script: capture `power on` output and the final `show` status; exit `4`
  now reports rfkill text and a timed-out `show` instead of a bare line.
- Unit: raise `TimeoutStartSec=` from 240 to 300; the worst case at the
  defaults is now 228 seconds.
- README: add a `journalctl --user` line to Verify, and reword the
  multi-adapter note; the default-controller limit is the script's.
- Correction to 1.2.0: `Type=oneshot` disables the start timeout by default
  per systemd.service(5), so `TimeoutStartSec=` bounds an unbounded start.


## 1.4.2 - 2026-08-11

- Script: fold the post-loop connect check into the loop as a `TRIES + 1`
  iteration, leaving one check site instead of two identical ones.
- Script: the loop now runs `seq 0 $TRIES` and breaks before the extra
  iteration's connect, so call counts and timing are bit-for-bit unchanged.
- Script: drop the single-use `VERSION` constant; `--version` prints the
  literal. Both version sites in this file are unchanged in number.
- Unit: drop `RemainAfterExit=no`. It restated the systemd default, confirmed
  against systemd.service(5). Runtime behavior is identical.
- README: stop repeating the `Result=timeout` consequence in Behavior; the
  Tunables section already states it where it is actionable.
- README: drop `RemainAfterExit=` from the directives list and reword the
  `systemctl status` note to match the unit as shipped.
- The `# Tunables` marker is kept deliberately. Removing it would leave the
  README pointing at `set -l` lines that also include `SELF`.
- Verified identical to 1.4.1 across all six behavior scenarios: same exit
  code, same call counts, same stream sizes.


## 1.4.1 - 2026-08-09

- Script: preflight `sleep` alongside `bluetoothctl` and `timeout`, exiting
  `3` and naming it when absent.
- Script: a missing `sleep` was previously silent to the control flow but
  destroyed all pacing, and leaked one stderr line per iteration.
- Script: measured with `sleep` off `PATH` - 37 stderr lines and a 10-poll
  burst in under a second, ending in a misleading exit `4`.
- Script: a missing `seq` needs no equivalent check. fish supplies a fallback
  function, and call counts are identical with and without the binary.
- README: require `sleep(1)` alongside `timeout(1)` and name it in the
  behavior summary.
- README: generalize the exit-`3` row, which listed two of the three required
  commands. The `--help` text was already generic and is unchanged.
- README: drop the `fish` tag from the usage synopsis fence. The synopsis is
  bracket-and-pipe notation that parses as a four-stage pipeline, not fish.
- No change to the connect loop, the exit-code set, the tunables, or the
  worst-case budget.


## 1.4.0 - 2026-08-09

- Script: reject stray arguments before `--help` and `--version` are handled.
  `--help extra` now exits 2 instead of printing help and dropping the extra.
- Script: on the exit-1 path, echo every line of the last `connect` attempt's
  output. 1.3.0 echoed only the final line, losing multi-line BlueZ errors.
- Script: hoist the bounded invocation into `BTC` and the program name into
  `SELF`. Call pattern, exit codes and tunables are unchanged.
- Script: document that the `bluetoothctl power on` status is ignored on
  purpose; the power-on poll that follows is the authority on readiness.
- Script: no line exceeds 80 columns; the previous maximum was 101.
- README: correct the fish floor rationale. The newest feature used is
  `command -q` (fish 3.1), not `argparse` (2.7). The 3.6 floor is unchanged.
- README: add a Usage section documenting `-h`/`--help` and `-V`/`--version`,
  which the script has carried since 1.2.0 without any README entry.
- README: list `Description=` among the systemd directives used, and add the
  `--` separator to the `string match` example.
- README: make `loginctl disable-linger` conditional in Uninstall. Lingering
  is a per-user setting other units may rely on.
- CHANGELOG: normalize to ASCII punctuation, wrap at 78 columns, and use two
  blank lines between every version block.


## 1.3.0 - 2026-08-09

- Script: bound every `bluetoothctl` invocation with `timeout $BT_TIMEOUT`.
  `bluetoothctl` blocks indefinitely when `bluetoothd` is unreachable instead
  of failing, so the unpatched script hung at its first call, never reached
  the power-on guard, and rode to `TimeoutStartSec` before systemd killed it,
  reporting `Result=timeout` rather than any documented exit code. Measured
  against BlueZ 5.72 with a live system bus and no `bluetoothd`: 1.2.0 was
  still blocked when killed at 40s; 1.3.0 exits `4` in 64s, matching its
  published worst-case budget. `bluetoothctl --timeout` does not cover the
  wait-for-bluetoothd phase and is not used.
- Script: add tunable `BT_TIMEOUT` (default 5) and require `timeout(1)`, which
  the dependency preflight now checks alongside `bluetoothctl`.
- Script: validate all tunables before use. Counts and `BT_TIMEOUT` must be
  positive integers, delays may be decimals, and `MAC` must be six colon-
  separated hex pairs. An invalid value exits `2` naming the tunable, instead
  of leaking a raw `seq` error and then misreporting the cause as an unpowered
  controller. This also rejects `TRIES=0` and `POWER_TRIES=0`, which 1.2.0
  accepted with nonsensical messages.
- Script: on the exit-`1` path, echo the last `connect` attempt's output to
  stderr. 1.2.0 discarded it, losing the actual failure reason (page timeout,
  not available, authentication failure) on the most common failure.
- Script: discard `bluetoothctl` stderr on the probe calls. 1.2.0 leaked 11
  lines per run, and roughly 33 with real BlueZ D-Bus assertions.
- Script: `argparse -n reconnect-soundbar.fish`, so a bad flag is reported
  with the script's name rather than `argparse:`.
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

- Unit: drop `After=bluetooth.target`. systemd ships a `bluetooth.target` in
  the user namespace, but nothing in that namespace pulls it in: per
  systemd.special(7) a passive target is pulled in by its provider, and BlueZ
  is a system service that pulls in the separate system target. Ordering binds
  only within one job transaction, so the dependency never fired. The 1.1.0
  note that it was "retained for ordering only" was wrong.
- Unit: add `TimeoutStartSec=180`. The default `DefaultTimeoutStartSec=90s`
  could be exceeded once the tunables were raised, in which case systemd would
  SIGTERM the run and report `Result=timeout`, masking the script's exit code.
- Unit: add `NoNewPrivileges=yes` and a version marker comment, making the
  unit the fourth version-sync site.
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
- Script: `set -l` instead of `set -g` for the tunables, so sourcing the file
  no longer leaks them into the caller's shell.
- Script: `--` separator on all `string match` calls; drop the wasted trailing
  `POWER_DELAY` after the final power-on poll.
- No change to the `TRIES`/`DELAY` connect loop, to the already-connected and
  connected-within-`TRIES` paths, or to exit codes `0` and `1`.
- README: correct three claims. The power-on guard waits *up to*
  `POWER_TRIES x POWER_DELAY` rather than until `Powered: yes`; the unit runs
  at user-manager start, not graphical-session start; the systemd version
  floor was unsubstantiated and is removed. Add exit-code table, uninstall
  section, and the `systemctl --user show` verification that a
  `RemainAfterExit=no` oneshot actually needs.


## 1.1.0 - 2026-07-04

- Add controller power-on guard: script now issues `bluetoothctl power on` and
  polls `bluetoothctl show` for `Powered: yes` (POWER_TRIES x POWER_DELAY)
  before attempting to connect, closing the post-boot adapter-not-ready race.
- Add tunables POWER_TRIES (default 10) and POWER_DELAY (default 1).
- Unit: drop `Wants=bluetooth.target`; retain `After=bluetooth.target` for
  ordering only. bluetooth.target is a passive device target and must not be
  pulled in by a consumer per systemd.special(7).
- No change to the TRIES/DELAY connect loop or exit-code contract.


## 1.0.0 - 2026-06-21

- Initial release: host-initiated A2DP reconnect for Yamaha SR-C20A as a
  systemd user oneshot unit.
- fish retry loop (TRIES x DELAY) around `bluetoothctl connect`, matching on
  `Connected: yes`; exit 0 on success, exit 1 after exhausting attempts.
- Unit uses `Type=oneshot`, `ExecStart=%h/...`, `WantedBy=default.target`.
