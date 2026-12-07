# reconnect-soundbar

**Version 1.7.0** · Yamaha SR-C20A · Linux with BlueZ and systemd

Licensed under the [MIT License](LICENSE).

A fish script and systemd user service reconnect a paired Yamaha SR-C20A for Bluetooth playback. A run succeeds when BlueZ reports both a connected device and a configured A2DP playback transport for that soundbar. A configured transport can be idle. To check what you can hear, use the [playback check](#verify-on-the-host).

The enabled service runs once when the user manager starts its `default.target`. To reconnect after turning the bar on later, run `systemctl --user start reconnect-soundbar.service`. If lingering is enabled, the first run may happen at boot, before the desktop audio session is available. Starting the service from that session runs the check again.

## Before installation

- Use fish 3.6 or later, systemd 240 or later with a user manager and JSON-capable `busctl`, BlueZ with `bluetoothctl`, `jq`, GNU coreutils and util-linux `flock`. [busctl manual](https://www.freedesktop.org/software/systemd/man/255/busctl.html)
- Use a login session with its own private runtime directory. On CachyOS, PipeWire and WirePlumber normally supply the local Bluetooth audio endpoint.
- Pair and trust the soundbar on the default Bluetooth controller first. The distributed address is **00:19:01:C1:02:50**. Each soundbar has its own address.
- Press **BLUETOOTH** on the Yamaha remote. The indicator flashes while the soundbar waits for a connection. Switching to Bluetooth can reconnect the last device it used. [Yamaha SR-C20A User Guide](https://manual.yamaha.com/av/20/src20a/en-US/9033300619.html)

Run the following in fish. In the paired-device list, find your Yamaha and use its address for the remaining checks.

```fish
pacman -Q fish systemd bluez bluez-utils jq coreutils util-linux
timeout -k 2 5 bluetoothctl show
timeout -k 2 5 bluetoothctl devices Paired
```

## Install or upgrade

Run the commands from the extracted project directory, as your desktop user.

**Upgrading from 1.6.x or earlier?** Check your installed script for changes to the seven settings before overwriting it. Transfer any custom values to the [service drop-in](#configuration) while the previous unit is still installed. For example, a customized `set -l MAC …` becomes `Environment="RECONNECT_SOUNDBAR_MAC=…"`. Existing systemd drop-ins can be reviewed with `systemctl --user cat reconnect-soundbar.service`.

```fish
set -l config_home "$HOME/.config"
if set -q XDG_CONFIG_HOME; and string match -q "/*" -- "$XDG_CONFIG_HOME"
    set config_home "$XDG_CONFIG_HOME"
end
set -l unit_dir "$config_home/systemd/user"
fish --no-execute reconnect-soundbar.fish
and install -D -m 0755 reconnect-soundbar.fish "$HOME/.local/bin/reconnect-soundbar.fish"
and install -D -m 0644 reconnect-soundbar.service "$unit_dir/reconnect-soundbar.service"
and systemctl --user daemon-reload
and systemd-analyze --user verify "$unit_dir/reconnect-soundbar.service"
and systemctl --user enable reconnect-soundbar.service
```

On a fresh installation, configure your address if it differs from the default. Then run the service with the soundbar ready.

```fish
systemctl --user start reconnect-soundbar.service
```

## Configuration

Use a systemd drop-in to keep custom values across upgrades.

```fish
systemctl --user edit reconnect-soundbar.service
```

Put the following in the editable section. Replace the example with the address shown for your Yamaha.

```ini
[Service]
Environment="RECONNECT_SOUNDBAR_MAC=00:19:01:C1:02:50"
```

After saving or restoring a drop-in, check the effective settings and start the installed unit. When upgrading from an earlier script, first finish the install block above.

```fish
systemctl --user daemon-reload
and systemctl --user show --property=Environment reconnect-soundbar.service
and systemctl --user start reconnect-soundbar.service
```

Each variable has the prefix `RECONNECT_SOUNDBAR_`.

| Suffix | Default | Meaning |
|---|---|---|
| `MAC` | `00:19:01:C1:02:50` | Bluetooth address on the default adapter, six colon-separated hex octets |
| `TRIES` | `5` | Device-check rounds, each allowing one profile request when the device is present |
| `DELAY` | `3` | Seconds before the next device or transport check |
| `POWER_TRIES` | `10` | Controller readiness attempts |
| `POWER_DELAY` | `1` | Seconds between controller polls and before the last power-state readback |
| `BT_TIMEOUT` | `5` | Deadline in seconds for a probe or controller operation |
| `CONNECT_TIMEOUT` | `15` | Deadline in seconds for a profile connection request |

Counts and timeouts accept whole numbers from 1 through 86400. Delays accept 0 through 86400 seconds, with up to nine decimal places and a leading digit (for example, `0.5`).

At the defaults, the conservative allowance for external calls and sleeps is 299 seconds, before local processing. The supplied unit allows 360 seconds. The following formula includes the two-second termination grace for each call. If you increase the settings, allow additional time for scheduling and JSON processing when setting `TimeoutStartSec=` in the same `[Service]` drop-in. Inspect the effective limit with `systemctl --user show --property=TimeoutStartUSec reconnect-soundbar.service`.

```text
(2 × POWER_TRIES + 2 + TRIES) × (BT_TIMEOUT + 2)
  + TRIES × (CONNECT_TIMEOUT + 2)
  + POWER_TRIES × POWER_DELAY
  + TRIES × DELAY
```

For a single direct invocation, set overrides on that command. A service drop-in applies only to runs through the unit. The script accepts `-h` or `--help` and `-V` or `--version`. An unexpected positional argument exits with status 2.

```fish
env RECONNECT_SOUNDBAR_MAC=00:19:01:C1:02:50 ~/.local/bin/reconnect-soundbar.fish
```

## Connection and exit status

The script pins the controller address reported by a fresh `bluetoothctl show`, powers on that adapter if needed and waits for BlueZ to expose the target on it. The power change applies to every user of that adapter. It requests `org.bluez.Device1.ConnectProfile` with the remote Audio Sink UUID (`0000110b-0000-1000-8000-00805f9b34fb`).

For success, one BlueZ object snapshot must contain the connected device and an `org.bluez.MediaTransport1` whose `Device` points to that device and whose `UUID` is the local Audio Source (`0000110a-0000-1000-8000-00805f9b34fb`). This also covers a transport that was ready before invocation. [BlueZ Device API](https://bluez.readthedocs.io/en/latest/device-api/) · [BlueZ A2DP transport test](https://kernel.googlesource.com/pub/scm/bluetooth/bluez.git/+/a888c89ead5aa21522f1ba22eea5ef15aa3bffd0/doc/functional-a2dp.rst)

| Code | Result | What to check |
|---|---|---|
| `0` | Target connected with a configured A2DP playback transport | Check the desktop output and play audio. Help and version also return 0. |
| `1` | Target found, playback transport unavailable after the retries | Select Bluetooth input, check the audio session, then start the service again. |
| `2` | Invalid argument or setting | Read the named value in the diagnostic or run the script with `--help`. |
| `3` | Required command missing | Check the named command against the packages above. |
| `4` | BlueZ reported no default controller, or the selected adapter was missing or unpowered | Check `bluetoothctl list`, `rfkill list bluetooth` and the Bluetooth service journal. |
| `5` | Target unavailable on this controller at the final check | Compare the configured MAC against `bluetoothctl devices Paired` on the selected adapter. |
| `6` | Controller probe failed or returned malformed output, or the BlueZ object state was unreadable | Read the reported probe error and check `systemctl status bluetooth.service`. |
| `7` | Another run holds the lock, or the runtime lock is unavailable | Allow an active run to finish or check that your runtime directory is owned by your user and has mode 0700. |

A reconnect run leaves stdout empty. Diagnostics go to stderr and appear in the unit journal, including errors from retries that later succeeded. The same user cannot run two cooperating instances for one target at the same time. The lock releases when its holder exits. Its file can remain in the runtime directory between runs.

## Verify on the host

Run these commands after installation in the active desktop session.

```fish
~/.local/bin/reconnect-soundbar.fish --version
systemctl --user is-enabled reconnect-soundbar.service
systemctl --user start reconnect-soundbar.service
systemctl --user show --property=Result,ExecMainStatus,ExecMainExitTimestamp reconnect-soundbar.service
journalctl --user --unit=reconnect-soundbar.service --boot --no-pager -n 30
```

Expect version `1.7.0`, an enabled unit, a successful start, `Result=success` and `ExecMainStatus=0` for this invocation. A successful oneshot returns to `inactive (dead)`. Check the timestamp or boot journal to identify the run.

On PipeWire and WirePlumber, inspect the local audio session.

```fish
wpctl status
```

In **Audio → Sinks**, find the Yamaha output and its current numeric ID. The asterisk identifies the default sink. To inspect that specific output, substitute its ID for the example `75`.

```fish
wpctl inspect 75
```

Look for `media.class = "Audio/Sink"`, the matching `api.bluez5.address`, and `api.bluez5.profile = "a2dp-sink"`. If necessary, use desktop sound settings to route the playing application to the Yamaha. Play a short track at a comfortable volume and confirm you hear it through the bar. The Bluetooth indicator should be steady. If another multipoint source is playing, pause it and resume playback on the host.

WirePlumber normally creates Bluetooth audio devices and nodes for the active logind session. A successful transport check and the desktop output selection answer different questions. [WirePlumber Bluetooth configuration](https://pipewire.pages.freedesktop.org/wireplumber/daemon/configuration/bluetooth.html) · [wpctl manual](https://pipewire.pages.freedesktop.org/wireplumber/man/wpctl.html)

### Hardware-free regression tests

From the extracted directory, run the suite with Python 3, fish, jq, GNU coreutils and util-linux flock. The tests run the actual fish script against simulated Bluetooth states. They can run on a machine without the soundbar.

```fish
python3 tests/test_reconnect.py
```

## Uninstall

Disable the unit first. You can stop here to retain the installed files and custom settings for later.

```fish
systemctl --user disable --now reconnect-soundbar.service
```

To remove the installed script and unit, run the following as the same user. The final command reloads the user manager. If you created the configuration drop-in above, review it and remove it separately when you no longer need its settings.

```fish
set -l config_home "$HOME/.config"
if set -q XDG_CONFIG_HOME; and string match -q "/*" -- "$XDG_CONFIG_HOME"
    set config_home "$XDG_CONFIG_HOME"
end
set -l unit_dir "$config_home/systemd/user"
# DANGER: removes the two installed project files.
rm -f -- "$unit_dir/reconnect-soundbar.service" "$HOME/.local/bin/reconnect-soundbar.fish"
and systemctl --user daemon-reload
```

To verify removal, run `systemctl --user cat reconnect-soundbar.service` and check that the manager can no longer find its main unit file.
