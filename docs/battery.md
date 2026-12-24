# Battery

[Back to the README](../README.md)

The fix keeps the Wi-Fi slot powered during sleep. So does it drain the battery?

On the test laptop, hardly: it lost **7% in 11 hours 42 minutes** of sleep. Your laptop may be different.

## Check yours

1. Unplug the charger and note your battery %.
2. Sleep the laptop for a few hours.
3. Wake it, look at the battery % again, and run `./install.sh status`.

You want `Deep sleep reached in the last sleep: yes`. If it says `no`, the processor stayed partly awake and the battery drains faster. Not every laptop reports this.

## Old rtw89 settings can block deep sleep

Many guides for Realtek cards tell you to turn off the card's power saving. See if you have such settings:

```bash
grep -r rtw89 /etc/modprobe.d
```

Look for `disable_aspm_l1=y`, `disable_aspm_l1ss=y` or `disable_clkreq=y`. On the test laptop they didn't fix the sleep bug, and deep sleep was only reached after they were removed:

| Old settings | Power | Deep sleep |
|---|---|---|
| On | Plugged in | No |
| Off | On battery | Yes |

This is one laptop, and the charger was different too, so it's a strong hint and not proof.

To turn them off, rename the file and reboot. Use the file name that `grep` showed you:

```bash
sudo mv /etc/modprobe.d/rtw89.conf /etc/modprobe.d/rtw89.conf.off
```

To undo it, rename it back and reboot. Do that if your Wi-Fi gets less stable.
