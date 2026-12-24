<h1 align="center">wifi-suspend-fix</h1>

<p align="center">Keep Wi-Fi and Bluetooth working after your Linux laptop wakes up.</p>

<p align="center"><img src="docs/images/divider.svg" alt="" width="100%"></p>

<p align="center">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-2f6f8f"></a>
  <img alt="Works on: Linux with systemd" src="https://img.shields.io/badge/linux-systemd-2f6f8f">
  <a href="docs/tested-laptops.md"><img alt="Tested on: 1 laptop" src="https://img.shields.io/badge/tested_on-1_laptop-d9822b"></a>
</p>

Your laptop wakes from sleep, and Wi-Fi and Bluetooth are gone until you reboot. Sometimes the screen also stays black for a few minutes.

One cause is that Linux cuts all power to the Wi-Fi card during sleep, and the card can't start again. This tool **checks if that is your problem**, and fixes it with one small rule file.

> [!NOTE]
> This doesn't fix every Wi-Fi problem after sleep, so run the check first. It is [tested on one laptop](docs/tested-laptops.md) so far.

## 1. Check your laptop

**Download it first**, because you may be offline after waking up:

```bash
git clone https://github.com/unclePRO/wifi-suspend-fix.git
cd wifi-suspend-fix
```

**Then test it:**

1. Save your work.
2. Close the lid for about 3 minutes, then open it.
3. If the screen is black, wait 3 minutes before you press the power button.
4. **Before you reboot**, run:

```bash
./check.sh
```

The check only reads logs and settings. It changes nothing. You get a result like this:

```
  wifi-suspend-fix check

  ok  Wi-Fi card     Realtek RTL8852BE, driver rtw89_8852be
  ??  D3cold         allowed, so its power can be cut during sleep
  ok  Sleep          1 found in the last 30 days
  !!  Wake-up        card errors after 1 of 1 sleeps
      rtw89_8852be 0000:01:00.0: not ready 65535ms after resume; giving up

  LIKELY FIXABLE
  Your card failed to power up again. This is the bug that this fix is made for.
  Next:  sudo ./install.sh
```

| Result | What to do |
|---|---|
| **LIKELY FIXABLE** | Go to step 2 |
| **MAYBE FIXABLE** | Follow the "Next" line. It's easy to undo |
| **CAN'T TELL YET** | Follow the line below the result |
| **Anything else** | See [all check results](docs/check-results.md) |

## 2. Install the fix

```bash
sudo ./install.sh
```

This adds one file: `/etc/udev/rules.d/99-wifi-suspend-fix.rules`. It works right away and after every reboot.

## 3. Make sure it works

Sleep and wake the laptop again, then run:

```bash
./check.sh
```

You want **THE FIX IS ACTIVE**, and working Wi-Fi.

## Undo it

```bash
sudo ./install.sh uninstall
```

## Commands

| Command | What it does |
|---|---|
| `./check.sh` | Checks if this fix can help. Changes nothing |
| `sudo ./install.sh` | Installs the fix, if your logs show the bug |
| `sudo ./install.sh --force` | Installs it without that proof |
| `./install.sh status` | Shows if the fix is active |
| `sudo ./install.sh uninstall` | Removes the fix |

## Error messages it looks for

After sleep, `sudo dmesg` may show one or more of these:

```
not ready 65535ms after resume; giving up
Unable to change power state from D3cold to D0, device inaccessible
xtal si not ready
mac preinit fail, ret: -110
failed to write DBI register
driver own failed
```

## Read more

| Page | For |
|---|---|
| [Check results](docs/check-results.md) | What every result means |
| [Troubleshooting](docs/troubleshooting.md) | It didn't help, or something looks wrong |
| [Battery](docs/battery.md) | Battery use during sleep, and old rtw89 settings |
| [How it works](docs/how-it-works.md) | The bug, the fix and earlier work by others |
| [Tested laptops](docs/tested-laptops.md) | Where it works, and how to add yours |

**Did you try it?** Please [report your laptop](docs/tested-laptops.md#add-your-laptop), even if it didn't work.

## AI use

AI helped write the scripts and docs. The fix was tested on a real laptop, see [tested laptops](docs/tested-laptops.md).

## License

[MIT](LICENSE)
