# Give every BMC build a version that says when it was made:
#
#     <UTC date>-<UTC hour and minute>-<build of the day>, e.g. 20261226-2104-1
#
# The time is the build's start time (DATETIME), which is also in the image
# file names. The build counter starts at 1 on each UTC day and is kept per
# build directory. The commit the build came from stays in EXTENDED_VERSION,
# from meta-phosphor's "git describe --dirty".
#
# The version is set when the root filesystem is made, so a number is used only
# when the image is rebuilt, and the task hashes don't depend on the time.

ASROCK_BUILD_COUNTER = "${PERSISTENT_DIR}/bmc-build-counter"

def asrock_bmc_version(d):
    import os
    datetime = d.getVar('DATETIME')
    path = d.getVar('ASROCK_BUILD_COUNTER')
    bb.utils.mkdirhier(os.path.dirname(path))
    lock = bb.utils.lockfile(path + '.lock')
    try:
        try:
            with open(path) as f:
                last_datetime, last_number = f.read().split()
            last_number = int(last_number)
        except (OSError, ValueError):
            last_datetime, last_number = '', 0
        if last_datetime == datetime:
            # This build has already taken its number.
            number = last_number
        elif last_datetime[:8] == datetime[:8]:
            number = last_number + 1
        else:
            number = 1
        with open(path + '.new', 'w') as f:
            f.write('%s %d\n' % (datetime, number))
        os.replace(path + '.new', path)
    finally:
        bb.utils.unlockfile(lock)
    return '%s-%s-%d' % (datetime[:8], datetime[8:12], number)

def asrock_rewrite_os_release(path, new):
    import os
    with open(path) as f:
        lines = f.read().splitlines()
    fields = dict(l.split('=', 1) for l in lines if '=' in l)
    old = fields.get('VERSION_ID', '').strip('"')
    out = []
    for line in lines:
        key, sep, value = line.partition('=')
        if key == 'VERSION_ID':
            value = new
        elif key == 'VERSION':
            value = '"%s"' % new
        elif key in ('PRETTY_NAME', 'CPE_NAME') and old:
            value = value.replace(old, new)
            if key == 'PRETTY_NAME' and new not in value:
                value = '"%s %s"' % (value.strip('"').rsplit(' ', 1)[0], new)
        out.append(key + sep + value)
    with open(path + '.new', 'w') as f:
        f.write('\n'.join(out) + '\n')
    os.chmod(path + '.new', 0o644)
    # A new file, so that a hard link to the shared copy is left alone
    os.replace(path + '.new', path)

python asrock_set_bmc_version() {
    import os
    new = asrock_bmc_version(d)
    asrock_rewrite_os_release(
        os.path.realpath(d.expand('${IMAGE_ROOTFS}${sysconfdir}/os-release')), new)
    # The update manifest and image IDs read the version from this image's
    # copy of the sysroot.
    sysroot = os.path.realpath(d.expand('${STAGING_DIR_TARGET}${sysconfdir}/os-release'))
    if os.path.exists(sysroot):
        asrock_rewrite_os_release(sysroot, new)
    bb.note('BMC version %s' % new)
}
ROOTFS_POSTPROCESS_COMMAND += "asrock_set_bmc_version"
asrock_set_bmc_version[vardepsexclude] = "DATETIME"
asrock_bmc_version[vardepsexclude] = "DATETIME"
