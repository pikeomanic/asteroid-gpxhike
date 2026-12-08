# gps-fixes — watch-side GPS fixes for the Polar M600 (pike, MT2601)

These files are installed on the watch (not part of the app IPK). The same
files are shipped from the `geoclue-provider-hybris-hal` workspace bbappend
(PR r7); keep both copies in sync.

| file | target on watch | purpose |
|---|---|---|
| `geoclue-hybris-gpsperms.service` | `/etc/systemd/system/` (enable) | The hybris Android init resets `/data` and `/data/gps_mnl` to `0770 root:root` on every boot (`/init.rc`), which locks the ceres user out of mnld's `hal2mnld` socket. The unit waits for that socket and re-applies `chmod o+x /data`, `chgrp 3003 /data/gps_mnl`, `chmod 770 /data/gps_mnl`. |
| `mtk-gps-epo` | `/usr/bin/` (0755) | Downloads MediaTek EPO (AGPS orbit predictions) from `https://epodownload.mediatek.com/EPO.DAT` to `/data/misc/gps/EPO.DAT` when the copy is older than 3 days. Adapted to BusyBox wget (no `-t`). Source: AsteroidOS/meta-smartwatch PR #382 (`mooneye-gps-epo`). |
| `mtk-gps-epo.service` / `.timer` | `/lib/systemd/system/` (enable the timer) | Runs `mtk-gps-epo update` every 6 h (does nothing while fresh). |

Install on a watch (adb, root):

```sh
adb push geoclue-hybris-gpsperms.service /etc/systemd/system/
adb push mtk-gps-epo /usr/bin/ && adb shell chmod 755 /usr/bin/mtk-gps-epo
adb push mtk-gps-epo.service mtk-gps-epo.timer /lib/systemd/system/
adb shell 'systemctl daemon-reload; systemctl enable --now geoclue-hybris-gpsperms.service mtk-gps-epo.timer; mtk-gps-epo status'
```

`/data/misc/gps/EPO.DAT` is read by mnld at every GPS session start
(`/data/misc/gps` must exist, `0755 root:root`; the file `0644`). Opt out of
the download with `mtk-gps-epo disable`.
