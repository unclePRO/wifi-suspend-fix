# wifi-suspend-fix

Fixes Wi-Fi (and Bluetooth on the same card) disappearing after suspend on Linux laptops, when the Wi-Fi card fails to wake from **D3cold**.

It can also fix a **black screen for a few minutes after opening the lid**, if Linux is stuck waiting for the Wi-Fi card.

> **Status:** tested on one laptop so far. See [Tested on](#tested-on). Reports from other laptops are welcome.

## Is this your bug?

After a failed wake-up, or after rebooting from one, run:

```bash
sudo journalctl _TRANSPORT=kernel --since "-7days" | grep -E 'after resume; giving up|Unable to change power state from D3cold'
```

If you see a line with your Wi-Fi card's driver, like this one, this tool is for you:

```
rtw89_8852be 0000:01:00.0: not ready 65535ms after resume; giving up
```

If you see nothing, your problem probably has another cause.

## Install

Needs a PCI Wi-Fi card, systemd, udev and bash.

```bash
git clone https://github.com/unclePRO/wifi-suspend-fix.git
cd wifi-suspend-fix
sudo ./install.sh
```

The installer checks your logs of the last 30 days first. If it doesn't find this bug, it changes nothing. To try anyway:

```bash
sudo ./install.sh --force
```

Check it, also after a reboot:

```bash
./install.sh status
```

## Uninstall

```bash
sudo ./install.sh uninstall
```

## How it works

During sleep, Linux can let the laptop cut all power to the Wi-Fi slot. This state is called D3cold. Some cards don't come back from it.

The installer finds your Wi-Fi card and the PCI port above it, and adds one file, `/etc/udev/rules.d/99-wifi-suspend-fix.rules`. It sets `d3cold_allowed` to `0` for those two devices at every boot. No driver is changed, and nothing runs in the background.

## Battery

On the test laptop, the battery dropped 7% in 11 hours 42 minutes of sleep.

If your battery drains fast during sleep, check for old rtw89 "fixes":

```bash
grep -r rtw89 /etc/modprobe.d
```

Options like `disable_aspm_l1=y`, `disable_aspm_l1ss=y` and `disable_clkreq=y` turn off power saving on the card's link. On the test laptop they didn't fix this bug. With them on, the laptop didn't reach deep sleep in the one sleep where this was checked (it was plugged in). With them off, it did (on battery).

## Tested on

| Laptop | Wi-Fi card | System | Sleep mode | Result |
|---|---|---|---|---|
| ASUS Vivobook S 16 (S3607CA) | Realtek RTL8852BE (`10ec:b852`) | Fedora 45, kernel 7.3.10 | s2idle | Works: 3 of 3 sleeps, the longest 11 h 42 min |

## What it doesn't fix

- USB Wi-Fi adapters
- Wi-Fi that also fails without sleeping
- Wake-up problems with another cause, such as the graphics driver

If the card's PCI address changes, for example after a BIOS update or a hardware change, run `sudo ./install.sh --force` again.

## Report your laptop

Open an issue with your laptop model, distro and whether it worked. To collect logs:

```bash
bash tools/collect-logs.sh before   # while Wi-Fi works
# sleep, then wake up, and don't reboot yet
bash tools/collect-logs.sh after
```

The reports are saved in `~/wifi-suspend-logs/`. MAC addresses, UUIDs, USB serial numbers and custom hostnames are hidden, but please look through the files before you post them.

## Earlier work

The D3cold workaround was not discovered here. These reports helped:

- [Ubuntu bug 2127051](https://bugs.launchpad.net/ubuntu/+source/linux-hwe-6.14/+bug/2127051): RTL8852BE on an HP laptop
- [omarchy PR 8090](https://github.com/omacom/omarchy/pull/8090): RTL8852BE on an ASUS TUF F16
- [rtl8852be-arch-fixes issue 2](https://github.com/Meoclavez/rtl8852be-arch-fixes/issues/2): RTL8852BE-VT on an ASUS Vivobook S14
- [mt76 issue 143](https://github.com/morrownr/mt76/issues/143): the same trigger on a MediaTek card, and the link between ASPM and deep sleep

## License

[MIT](LICENSE)
