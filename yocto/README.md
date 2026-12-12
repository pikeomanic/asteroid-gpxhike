# Yocto / OpenEmbedded files (snapshot)

The app is not built from the repository alone — two pieces live in the
AsteroidOS build workspace. They are copied here at every release so that a
tag contains the complete build input. **This directory is a snapshot, not
the live location**: edit the files in the workspace, then copy them back
here (`cp`, see below) before tagging.

| Snapshot | Live location in the build tree |
|---|---|
| `recipes/asteroid-gpxhike/asteroid-gpxhike_git.bb` | `~/asteroidos/asteroid-build/build/workspace/recipes/asteroid-gpxhike/` |
| `appends/geoclue-provider-hybris-hal_git.bbappend` | `~/asteroidos/asteroid-build/build/workspace/appends/` |
| `appends/geoclue-provider-hybris-hal/` (patches, units, `mtk-gps-epo`) | `~/asteroidos/asteroid-build/build/workspace/appends/geoclue-provider-hybris-hal/` |

The app recipe uses `externalsrc` with this repository as the source
(`EXTERNALSRC = "/home/heino/asteroidos/apps/asteroid-gpxhike"`): after
`git checkout v1.4.10` the build reproduces the release bit by bit (same
toolchain, same Qt 6.11.3 nightlies provided).

## Restoring the release build input

```bash
cd ~/asteroidos/apps/asteroid-gpxhike
git checkout v1.4.10
W=~/asteroidos/asteroid-build/build/workspace
cp yocto/recipes/asteroid-gpxhike/asteroid-gpxhike_git.bb $W/recipes/asteroid-gpxhike/
cp yocto/appends/geoclue-provider-hybris-hal_git.bbappend $W/appends/
cp yocto/appends/geoclue-provider-hybris-hal/* $W/appends/geoclue-provider-hybris-hal/
```

## Rebuilding

```bash
cd ~/asteroidos/asteroid-build
. src/oe-core/oe-init-build-env build          # with bash, not sh
bitbake asteroid-gpxhike geoclue-provider-hybris-hal
# -> build/tmp/deploy/ipk/armv7vehf-neon/asteroid-gpxhike_1.4.10-r1_armv7vehf-neon.ipk
#    build/tmp/deploy/ipk/armv7vehf-neon/geoclue-provider-hybris-hal_+git0+6d13f89535-r9_armv7vehf-neon.ipk
```

## Snapshotting after changes

```bash
W=~/asteroidos/asteroid-build/build/workspace
cp $W/recipes/asteroid-gpxhike/asteroid-gpxhike_git.bb yocto/recipes/asteroid-gpxhike/
cp $W/appends/geoclue-provider-hybris-hal_git.bbappend yocto/appends/
cp $W/appends/geoclue-provider-hybris-hal/* yocto/appends/geoclue-provider-hybris-hal/
```

Version pins in the recipe: `PV` (app version), `PR` (package revision).
The provider's revision is `PR` in the bbappend (r9 since 12.12.2026).
