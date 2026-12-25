# Yocto / OpenEmbedded files (snapshot)

The app is not built from the repository alone — a few pieces live in the
AsteroidOS build workspace. They are copied here at every release so that a
tag contains the complete build input. **This directory is a snapshot, not
the live location**: edit the files in the workspace, then copy them back
here (`cp`, see below) before tagging.

| Snapshot | Live location in the build tree |
|---|---|
| `recipes/asteroid-gpxhike/asteroid-gpxhike_git.bb` | `~/asteroidos/asteroid-build/build/workspace/recipes/asteroid-gpxhike/` |
| `appends/geoclue-provider-hybris-hal_git.bbappend` | `~/asteroidos/asteroid-build/build/workspace/appends/` |
| `appends/geoclue-provider-hybris-hal/` (patches, units, `mtk-gps-epo`) | `~/asteroidos/asteroid-build/build/workspace/appends/geoclue-provider-hybris-hal/` |
| `appends/asteroid-launcher/asteroid-launcher_git.bbappend` (since 1.4.12) | `~/asteroidos/asteroid-build/build/workspace/appends/` |
| `appends/asteroid-launcher/0001-compositor-do-not-close-gesture-overriding-apps.patch` (since 1.4.12) | `~/asteroidos/asteroid-build/build/workspace/appends/asteroid-launcher/` |
| `appends/qtpositioning-geoclue.bbappend` (since 1.5.1) | `~/asteroidos/asteroid-build/build/workspace/appends/` |
| `appends/qtpositioning-geoclue/0001-satellite-always-broadcast.patch` (since 1.5.1) | `~/asteroidos/asteroid-build/build/workspace/appends/qtpositioning-geoclue/` |

The app recipe uses `externalsrc` with this repository as the source
(`EXTERNALSRC = "/home/heino/asteroidos/apps/asteroid-gpxhike"`): after
`git checkout v1.4.10` the build reproduces the release bit by bit (same
toolchain, same Qt 6.11.3 nightlies provided).

**Keep-alive dependency (since app 1.4.12):** the app no longer ships its
own keep-alive helper. It stays resident across display-off only through the
patched lipstick compositor (`asteroid-launcher` r2,
`0001-compositor-do-not-close-gesture-overriding-apps.patch`: the 5 s
delayTimer does not close windows with `overridesSystemGestures`). The
patch and its bbappend are therefore part of the build input — restore
them together with the app recipe.

**Satellite source dependency (since app 1.5.1):** `qtpositioning-geoclue`
(package revision r2) is patched to always use the broadcast match for
`SatelliteChanged`. The stock plugin (r0) switched to a provider-specific
subscription once the geoclue master had a valid provider, and that
subscription stopped delivering after about a second on every stop/start
of the source (pause/resume of the app) — SAT grey, alarm paused after 15 s.
The patched plugin IPK is part of the dist (`qtpositioning-geoclue_1.0-r2`).

## Restoring the release build input

```bash
cd ~/asteroidos/apps/asteroid-gpxhike
git checkout v1.4.10                      # or a newer tag
W=~/asteroidos/asteroid-build/build/workspace
cp yocto/recipes/asteroid-gpxhike/asteroid-gpxhike_git.bb $W/recipes/asteroid-gpxhike/
cp yocto/appends/geoclue-provider-hybris-hal_git.bbappend $W/appends/
cp yocto/appends/geoclue-provider-hybris-hal/* $W/appends/geoclue-provider-hybris-hal/
# from 1.4.12 on (patched launcher):
mkdir -p $W/appends/asteroid-launcher
cp yocto/appends/asteroid-launcher/asteroid-launcher_git.bbappend $W/appends/
cp yocto/appends/asteroid-launcher/* $W/appends/asteroid-launcher/
# from 1.5.1 on (satellite source patch):
mkdir -p $W/appends/qtpositioning-geoclue
cp yocto/appends/qtpositioning-geoclue.bbappend $W/appends/
cp yocto/appends/qtpositioning-geoclue/* $W/appends/qtpositioning-geoclue/
```

## Rebuilding

```bash
cd ~/asteroidos/asteroid-build
. src/oe-core/oe-init-build-env build          # with bash, not sh
bitbake asteroid-gpxhike geoclue-provider-hybris-hal asteroid-launcher qtpositioning-geoclue
# -> build/tmp/deploy/ipk/armv7vehf-neon/asteroid-gpxhike_1.4.12-r1_armv7vehf-neon.ipk
#    build/tmp/deploy/ipk/armv7vehf-neon/geoclue-provider-hybris-hal_+git0+6d13f89535-r9_armv7vehf-neon.ipk
#    build/tmp/deploy/ipk/armv7vehf-neon/asteroid-launcher_2.1+179+git0+30c4f3b066-r2_armv7vehf-neon.ipk
#    build/tmp/deploy/ipk/armv7vehf-neon/qtpositioning-geoclue_1.0-r2_armv7vehf-neon.ipk
```

## Snapshotting after changes

```bash
W=~/asteroidos/asteroid-build/build/workspace
cp $W/recipes/asteroid-gpxhike/asteroid-gpxhike_git.bb yocto/recipes/asteroid-gpxhike/
cp $W/appends/geoclue-provider-hybris-hal_git.bbappend yocto/appends/
cp $W/appends/geoclue-provider-hybris-hal/* yocto/appends/geoclue-provider-hybris-hal/
cp $W/appends/asteroid-launcher_git.bbappend yocto/appends/asteroid-launcher/
cp $W/appends/asteroid-launcher/* yocto/appends/asteroid-launcher/
cp $W/appends/qtpositioning-geoclue.bbappend yocto/appends/
cp $W/appends/qtpositioning-geoclue/* yocto/appends/qtpositioning-geoclue/
```

Version pins in the recipe: `PV` (app version), `PR` (package revision).
The provider's revision is `PR` in its bbappend (r9 since 12.12.2026), the
launcher's `PR = "r2"` and the Qt geoclue plugin's `PR = "r2"` in their
bbappends (`appends/asteroid-launcher/asteroid-launcher_git.bbappend`,
`appends/qtpositioning-geoclue.bbappend`).

## Licenses

Every file in this directory carries the license of the project it belongs
to (see "Lizenz" in the top-level README). Copyright of the patches, units
and scripts: (C) 2026 Heino Schneider.

| Files | Target project | License |
|---|---|---|
| `appends/asteroid-launcher/0001-compositor-do-not-close-gesture-overriding-apps.patch` | [asteroid-launcher](https://github.com/AsteroidOS/asteroid-launcher) — `src/qml/compositor/compositor.qml`, Copyright (C) 2015 Florent Revest | BSD-3-Clause |
| `appends/geoclue-provider-hybris-hal/0001 … 0006*.patch`, `geoclue-providers-hybris.service`, `geoclue-hybris-gpsperms.service`, `99-geoclue-gps.rules` | [geoclue-providers-hybris](https://github.com/mer-hybris/geoclue-providers-hybris) | LGPL-2.1-or-later |
| `appends/geoclue-provider-hybris-hal/mtk-gps-epo`, `mtk-gps-epo.service`, `mtk-gps-epo.timer` | adapted from `mooneye-gps` in [AsteroidOS/meta-smartwatch PR #382](https://github.com/AsteroidOS/meta-smartwatch/pull/382) (ScanuNicco) | MIT |
| `appends/qtpositioning-geoclue/0001-satellite-always-broadcast.patch` | [qtpositioning-geoclue](https://github.com/beroset/qtpositioning-geoclue) — Copyright (C) 2016 Jolla Ltd, Aaron McCarthy | LGPL-3.0-only |
| `recipes/asteroid-gpxhike/asteroid-gpxhike_git.bb`, `*.bbappend` | this project | GPL-3.0-or-later |

## Building from the GitHub repository (without the local workspace)

The recipe above is the author's workspace variant: `externalsrc` builds
straight from the local checkout (`EXTERNALSRC`), so the build reproduces a
tag bit by bit. To build from a clone of
<https://github.com/Pikeomanic/asteroid-gpxhike> instead, replace the three
source-related lines of the recipe:

```bitbake
SRC_URI = "gitsm://github.com/Pikeomanic/asteroid-gpxhike.git;protocol=https;branch=master"
SRCREV = "<commit of the release tag>"
S = "${WORKDIR}/git"
inherit qt6-cmake            # drop "externalsrc", EXTERNALSRC and EXTERNALSRC_BUILD
```

Everything else (DEPENDS, RDEPENDS, FILES, the postinst) stays as is. The
bbappends and their patches go into a layer of your build whose `BBFILES`
pattern covers them (`build/workspace/appends/` in the AsteroidOS build tree,
as above). The patched `geoclue-provider-hybris-hal` (r10), `asteroid-launcher`
(r2) and `qtpositioning-geoclue` (r2) are runtime requirements of the app
(see the top-level README, "Wichtig: GPS-Voraussetzungen").
