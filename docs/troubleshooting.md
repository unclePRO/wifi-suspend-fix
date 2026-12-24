# Troubleshooting

[Back to the README](../README.md)

## The check says "NOT THIS BUG", but my Wi-Fi is gone

Your problem may have another cause, or your card fails with a message that the check doesn't know yet.

You can still try the fix, and remove it if it doesn't help:

```bash
sudo ./install.sh --force
```

If the installer can't find your card, reboot first. A vanished card only comes back after a reboot.

## I installed it, but Wi-Fi still disappears

1. Run `./install.sh status`. It must say `Status: active`.
2. If it says `installed but NOT active` or `device missing`, your card may have a new PCI address, for example after a BIOS update. Run `sudo ./install.sh --force` again.
3. If it's active and Wi-Fi still disappears, the cause is something else. Remove the fix with `sudo ./install.sh uninstall`.

## The screen stays black after waking up

Wait about 3 minutes. Linux may be waiting for the Wi-Fi card. If you press the power button during that time, the laptop may shut down as soon as it wakes up.

If the screen never comes back, hold the power button for about 10 seconds. You lose unsaved work. After the reboot, run `./check.sh`. If it finds no card errors, the cause may be something else, such as the graphics driver.

## The check can't read the logs

Run it with sudo:

```bash
sudo ./check.sh
```

## Collect logs for a bug report

```bash
bash tools/collect-logs.sh before   # while Wi-Fi works
# sleep and wake the laptop, and don't reboot yet
bash tools/collect-logs.sh after
```

The reports are saved in `~/wifi-suspend-logs/`. MAC addresses, UUIDs, USB serial numbers and custom hostnames are hidden. Please still look through the files before you post them.
