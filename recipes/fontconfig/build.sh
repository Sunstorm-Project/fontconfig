PKG_CODE="SSTfcfg"
VERSION="2.17.1"
URL="https://gitlab.freedesktop.org/api/v4/projects/890/packages/generic/fontconfig/${VERSION}/fontconfig-${VERSION}.tar.xz"
SHA256="9f5cae93f4fffc1fbc05ae99cdfc708cd60dfd6612ffc0512827025c026fa541"

build_fontconfig() {
    banner "Building: fontconfig ${VERSION}"
    local staging_destination="${STAGING}/fontconfig"
    rm -rf "$staging_destination" "${WORK}/fontconfig-${VERSION}"

    ensure_deps fontconfig

    download "${URL}" "${SOURCES}/fontconfig-${VERSION}.tar.gz"
    verify_sha256 "${SOURCES}/fontconfig-${VERSION}.tar.gz" "${SHA256}"
    cd "$WORK" && tar xf "${SOURCES}/fontconfig-${VERSION}.tar.gz"

    # Match the GNU gettext ABI used by GLib and Cairo on Solaris 7.
    local intl="${SYSROOT}${PREFIX}/lib/libintl.so"
    # Older Sunstorm gettext lacks an RPATH for its iconv dependency.
    # Solaris 7 searches the immediate caller's path, so load iconv directly.
    local iconv="${SYSROOT}${PREFIX}/lib/libiconv.so"
    test -f "$iconv" || die "Missing staged GNU iconv library"
    test -f "$intl" || die "Missing staged GNU gettext library"
    std_cross_build fontconfig "${WORK}/fontconfig-${VERSION}" "$staging_destination" \
        --disable-static \
        --disable-rpath \
        --disable-docs \
        --with-default-fonts=/usr/openwin/lib/X11/fonts \
        --with-cache-dir=/var/cache/fontconfig \
        --enable-libxml2=no \
        LIBS="${COMMON_LIBS} -Wl,--no-as-needed,-l:libiconv.so.2,-l:libintl.so.8"

    local needed
    needed=$("${TARGET}-readelf" -d "${staging_destination}${PREFIX}/lib/libfontconfig.so") || return 1
    [[ "$needed" != *"$SYSROOT"* ]] || die "Fontconfig embeds the build sysroot"
    [[ "$needed" == *"[libiconv.so.2]"* ]] || die "Fontconfig needs GNU iconv at runtime"
    if [[ "$needed" != *"[libintl.so.8]"* || "$needed" == *"[libintl.so.1]"* ]]; then
        die "Fontconfig requires the staged GNU gettext ABI"
    fi

    # Stage for downstream (Qt needs fontconfig)
    cp -rP "${staging_destination}${PREFIX}/lib"/libfontconfig.* "${SYSROOT}${PREFIX}/lib/" 2>/dev/null || true
    cp -r  "${staging_destination}${PREFIX}/include"/* "${SYSROOT}${PREFIX}/include/" 2>/dev/null || true
    mkdir -p "${SYSROOT}${PREFIX}/lib/pkgconfig"
    cp "${staging_destination}${PREFIX}/lib/pkgconfig"/fontconfig.pc \
        "${SYSROOT}${PREFIX}/lib/pkgconfig/" 2>/dev/null || true

    pkg_staging "${PKG_CODE}" "${VERSION}" "${staging_destination}" "${PACKAGES_DIR}/fontconfig"
}
