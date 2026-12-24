# How it works

[Back to the README](../README.md)

## The bug

PCI devices have power states. **D0** is fully on. **D3cold** is fully off, with no power at all.

During sleep, Linux can put the Wi-Fi card into D3cold to save battery. Some cards don't come back from it on some laptops:

```mermaid
flowchart LR
    A[Laptop sleeps] --> B[Power to the Wi-Fi slot is cut]
    B --> C[Laptop wakes up]
    C --> D[Card doesn't answer]
    D --> E[Linux waits, then gives up]
    E --> F[No Wi-Fi until reboot]
```

- **Bluetooth** can fail too, because it's often on the same card.
- **The screen** can stay black while Linux waits for the card. On the test laptop, waking up got stuck for over a minute.

## The fix

Linux has a setting for this on every PCI device that supports it: `d3cold_allowed`. The installer sets it to `0` for two devices:

1. your Wi-Fi card
2. the PCI port above it, which controls the power of the slot

```mermaid
flowchart LR
    A[Laptop sleeps] --> B[Wi-Fi slot keeps its power]
    B --> C[Laptop wakes up]
    C --> D[Card answers]
    D --> E[Wi-Fi works]
```

The setting is lost on reboot, so the installer writes a udev rule that sets it again at every boot. It looks like this:

```
ACTION=="add", SUBSYSTEM=="pci", KERNEL=="0000:01:00.0", ATTR{vendor}=="0x10ec", ATTR{device}=="0xb852", ATTR{d3cold_allowed}="0"
```

No driver is changed, and nothing runs in the background. The fix doesn't depend on the driver, but it only helps if D3cold is the cause.

## Files

| File | What it is |
|---|---|
| `check.sh` | Checks if this fix can help |
| `install.sh` | Installs, shows and removes the fix |
| `lib/common.sh` | Code shared by both |
| `tools/collect-logs.sh` | Saves logs for a bug report |

## Earlier work

This workaround was not discovered here. These reports helped:

- [Ubuntu bug 2127051](https://bugs.launchpad.net/ubuntu/+source/linux-hwe-6.14/+bug/2127051): RTL8852BE on an HP laptop
- [omarchy PR 8090](https://github.com/omacom/omarchy/pull/8090): RTL8852BE on an ASUS TUF F16
- [rtl8852be-arch-fixes issue 2](https://github.com/Meoclavez/rtl8852be-arch-fixes/issues/2): RTL8852BE-VT on an ASUS Vivobook S14
- [mt76 issue 143](https://github.com/morrownr/mt76/issues/143): the same trigger on a MediaTek card, and the effect on deep sleep
