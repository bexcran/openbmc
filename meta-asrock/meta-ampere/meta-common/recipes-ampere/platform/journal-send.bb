SUMMARY = "Send a journal entry with custom fields from a shell script"
LICENSE = "Apache-2.0"
LIC_FILES_CHKSUM = "file://${COREBASE}/meta/files/common-licenses/Apache-2.0;md5=89aea4e17d99a7cacdbeed46a0096b10"

DEPENDS = "systemd"

SRC_URI = "file://journal-send.c"
S = "${UNPACKDIR}"

inherit pkgconfig

do_compile() {
    ${CC} ${CFLAGS} -Wall -Wextra ${LDFLAGS} -o journal-send journal-send.c $(pkg-config --cflags --libs libsystemd)
}

do_install() {
    install -D -m 0755 journal-send ${D}${bindir}/journal-send
}
