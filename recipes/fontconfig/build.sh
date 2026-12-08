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

    # src/fccache.c line ~964 has `if (fd_stat->st_size > INTPTR_MAX || ...)`.
    # Our cross gcc 15.2's bundled <stdint.h> doesn't propagate INTPTR_MAX
    # into the cpp expression context for this Solaris 7 target, and prepending
    # `#define INTPTR_MAX ...` at the top of fccache.c didn't take effect
    # (some include in the chain seems to undefine it).  Source-replace the
    # token directly with a literal — bulletproof against any preprocessor
    # interference.
    local fccache_c="${WORK}/fontconfig-${VERSION}/src/fccache.c"
    if [ -f "${fccache_c}" ]; then
        sed -i 's|fd_stat->st_size > INTPTR_MAX|fd_stat->st_size > ((off_t)2147483647L)|' "${fccache_c}"
    fi

    # Solaris 7 has libintl with dcgettext (verified by libsolcompat's
    # linker search chain).  ac_cv_func_dcgettext=yes is preset in the
    # shared sst-config.cache — autoconf's run-test would fail when
    # cross-compiling, so we preseed the answer globally.  Link
    # against system libintl for NLS support.
    std_cross_build fontconfig "${WORK}/fontconfig-${VERSION}" "$staging_destination" \
        --disable-static \
        --disable-docs \
        --with-default-fonts=/usr/openwin/lib/X11/fonts \
        --with-cache-dir=/var/cache/fontconfig \
        --enable-libxml2=no \
        LIBS="${COMMON_LIBS} -lintl"

    # Stage for downstream (Qt needs fontconfig)
    cp -rP "${staging_destination}${PREFIX}/lib"/libfontconfig.* "${SYSROOT}${PREFIX}/lib/" 2>/dev/null || true
    cp -r  "${staging_destination}${PREFIX}/include"/* "${SYSROOT}${PREFIX}/include/" 2>/dev/null || true
    mkdir -p "${SYSROOT}${PREFIX}/lib/pkgconfig"
    cp "${staging_destination}${PREFIX}/lib/pkgconfig"/fontconfig.pc \
        "${SYSROOT}${PREFIX}/lib/pkgconfig/" 2>/dev/null || true

    pkg_staging "${PKG_CODE}" "${VERSION}" "${staging_destination}" "${PACKAGES_DIR}/fontconfig"
}
