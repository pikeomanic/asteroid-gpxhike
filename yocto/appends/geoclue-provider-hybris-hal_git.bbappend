FILESEXTRAPATHS:prepend := "${THISDIR}/geoclue-provider-hybris-hal:"

SRC_URI += "file://0001-hal-tolerate-setgroups-failure-on-unprivileged-platforms.patch \
            file://0002-drop-privileges-after-hal-init.patch \
            file://0003-drop-euid-before-dbus.patch \
            file://0004-enable-debug-logging.patch \
            file://0005-fresh-process-after-stop-and-watchdog.patch \
            file://0006-implausible-fix-timestamps-take-system-clock.patch \
            file://99-geoclue-gps.rules \
            file://geoclue-providers-hybris.service \
            file://geoclue-hybris-gpsperms.service \
            file://mtk-gps-epo \
            file://mtk-gps-epo.service \
            file://mtk-gps-epo.timer"

# r7: boot-stable /data permissions (system unit) + EPO updater for MT2601.
# r8: provider debug logging (NMEA stream) only with GEOCLUE_HYBRIS_DEBUG=1
#     (saves CPU/flash/battery on the watch).
# r9: MTK HAL (pike): the stop could block the main thread forever -> the
#     provider stayed as a zombie after every session with a fix and all
#     later positioning requests timed out. Now: stop on a helper thread,
#     exit the process when no client is left (fresh process via D-Bus
#     activation next time), main loop watchdog (12 s), _exit instead of
#     running the HAL cleanup.
# r10 (25.12.2026, gpxhike 2.3.0): the HAL stamps fixes with mktime() on the
#     NMEA UTC fields in the provider's zone -> on the M600 every fix was
#     1 h (summer 2 h) ahead of the system clock ("age = -3608 s" in the
#     app's journal); west of UTC it would be hours behind. setLocation()
#     replaces a timestamp further than 60 s from the system clock by the
#     system clock (plausible ones stay).
# Deliberately NO RDEPENDS on "wget": on the watch wget is only a BusyBox
# symlink and no wget package exists, so the dependency would be unsolvable.
PR = "r10"

do_install:append() {
    # NOTE: deliberately NO suid bit: Qt/libdbus refuses the session bus
    # for processes started through a suid binary (AT_SECURE), which breaks
    # the provider startup. Access is granted via udev rule + groups instead.
    chmod 755 ${D}${libexecdir}/geoclue-hybris

    # The upstream user unit enables ProtectSystem/ProtectHome/PrivateTmp,
    # which implies NoNewPrivileges and would neutralize the suid bit; on
    # 3.10 kernels user namespaces are unavailable anyway. Install the unit
    # without these sandbox directives.
    install -m 644 ${UNPACKDIR}/geoclue-providers-hybris.service ${D}${systemd_user_unitdir}/geoclue-providers-hybris.service

    # GPS device access for the service user (ceres is in the gps group)
    install -d ${D}${sysconfdir}/udev/rules.d
    install -m 644 ${UNPACKDIR}/99-geoclue-gps.rules ${D}${sysconfdir}/udev/rules.d/99-geoclue-gps.rules

    # The hybris Android init (/init.rc: "mkdir /data 0770 root root",
    # "mkdir /data/gps_mnl 0770 root root") resets owner and mode of /data
    # and /data/gps_mnl on EVERY boot, which locks the service user out of
    # the mnld socket again. Re-apply the permissions after android-init
    # (portions of this are MediaTek MT2601 specific: mnld, /data/gps_mnl).
    # The recipe hardcodes /usr paths (no systemd/binir classes), so do the same.
    install -d ${D}/usr/lib/systemd/system
    install -m 644 ${UNPACKDIR}/geoclue-hybris-gpsperms.service ${D}/usr/lib/systemd/system/

    # EPO (AGPS orbit predictions) for MediaTek MT2601 (pike/mooneye): mnld
    # loads /data/misc/gps/EPO.DAT at every GPS session start. Same script
    # as AsteroidOS/meta-smartwatch PR #382 (mooneye-gps-epo), adapted to
    # BusyBox wget. Uses only BusyBox tools (wget, stat, md5sum).
    install -d ${D}/usr/bin
    install -m 755 ${UNPACKDIR}/mtk-gps-epo ${D}/usr/bin/mtk-gps-epo
    install -m 644 ${UNPACKDIR}/mtk-gps-epo.service ${UNPACKDIR}/mtk-gps-epo.timer ${D}/usr/lib/systemd/system/
}

FILES:${PN} += "/usr/lib/systemd/system/geoclue-hybris-gpsperms.service \
                /usr/lib/systemd/system/mtk-gps-epo.service \
                /usr/lib/systemd/system/mtk-gps-epo.timer \
                /usr/bin/mtk-gps-epo"

pkg_postinst_ontarget:${PN}() {
    # The MTK GPS HAL talks to mnld via /data/gps_mnl/hal2mnld, which mnld
    # creates with root:3003 (Android AID inet) 0640. Provide a group with
    # that gid and add the app user, so the provider can reach the socket.
    getent group android-inet >/dev/null 2>&1 || groupadd -g 3003 android-inet || true
    id -nG ceres 2>/dev/null | grep -qw android-inet || usermod -aG android-inet ceres 2>/dev/null || true

    # Directory traversal for the service user. NOTE: this alone is NOT
    # reboot-stable: the hybris Android init re-creates/resets /data and
    # /data/gps_mnl (0770 root:root) on every boot, hence the system unit
    # below that re-applies the permissions after android-init.service.
    [ -d /data ] && chmod o+x /data
    [ -d /data/gps_mnl ] && chgrp android-inet /data/gps_mnl && chmod 770 /data/gps_mnl

    # Boot-stable permissions + automatic EPO refresh (opt out on the
    # watch with "mtk-gps-epo disable").
    systemctl enable geoclue-hybris-gpsperms.service mtk-gps-epo.timer 2>/dev/null || true
    systemctl start geoclue-hybris-gpsperms.service 2>/dev/null || true
}

# Our patches are generated against the upstream tag. The distro patch
# series (0001-0005 in meta-asteroid) has already touched nearby lines,
# so quilt needs a little context fuzz for main.cpp. The hunks themselves
# apply cleanly and the resulting file is verified.
ERROR_QA:remove = "patch-fuzz"
