# Tested laptops

[Back to the README](../README.md)

| Laptop | Wi-Fi card | System | Sleep mode | Result |
|---|---|---|---|---|
| ASUS Vivobook S 16 (S3607CA) | Realtek RTL8852BE (`10ec:b852`) | Fedora 45, kernel 7.3.10 | s2idle | Works. 3 of 3 sleeps without card errors, the longest 11 h 42 min |

## Add your laptop

[Open an issue](https://github.com/unclePRO/wifi-suspend-fix/issues/new) with:

- laptop model
- Linux distro
- whether Wi-Fi and Bluetooth survive sleep now, and how many times you tried
- the output of these commands:

```bash
./check.sh
uname -r
cat /sys/power/mem_sleep
```

Reports that it **didn't** work are just as useful.
