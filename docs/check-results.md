# Check results

What each result of `./check.sh` means. [Back to the README](../README.md)

## The lines

| Mark | Meaning |
|---|---|
| `ok` | Fine |
| `??` | Not a problem by itself, but good to know |
| `!!` | A problem was found |

## The results

| Result | Meaning | What to do |
|---|---|---|
| **LIKELY FIXABLE** | The log says the card didn't power up again | `sudo ./install.sh` |
| **MAYBE FIXABLE**, with card errors | The card had errors after sleep. They fit this bug, but can have other causes | `sudo ./install.sh`, then sleep and check again |
| **MAYBE FIXABLE**, card vanished | The card was there at boot and was gone after sleep | Reboot, then `sudo ./install.sh --force` |
| **CAN'T TELL YET** | No sleep in the logs, or the logs can't be read | Sleep and wake the laptop, or run it with `sudo` |
| **INSTALLED, NOW TEST IT** | The fix is on, but the last sleep in the log had errors | Sleep once more and check again |
| **THE FIX IS ACTIVE** | The fix is on, and the last sleep had no card errors | Nothing |
| **D3COLD IS ALREADY BLOCKED** | Something else already does the same as this fix | Look for another cause |
| **NOT THIS BUG, AS FAR AS I CAN SEE** | No sign of this bug was found | See [troubleshooting](troubleshooting.md) |
| **THIS FIX WON'T HELP** | No PCI Wi-Fi card, or the card has no D3cold setting | This tool can't help here |

## How sure is it?

The check looks for known error messages. It can't prove the cause. The real proof is that Wi-Fi survives sleep after you install the fix.

It can also miss the bug if your card fails with a message that isn't on the list yet, or if your system doesn't keep logs after a reboot. That's why you should run it **before** you reboot.

## Exit codes, for scripts

| Code | Meaning |
|---|---|
| `0` | Likely or maybe fixable, or the fix is active |
| `1` | This fix won't help, or this bug was not found |
| `2` | Wrong option |
| `3` | Can't tell yet |
