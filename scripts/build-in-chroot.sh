#!/bin/bash
set -e
cd /ci
curl -fL https://codeload.github.com/rustdesk/rustdesk/tar.gz/refs/tags/1.5.5 -o /tmp/rd.tgz
mkdir -p src && tar -xzf /tmp/rd.tgz -C src --strip-components=1
curl -fL https://codeload.github.com/rustdesk/hbb_common/tar.gz/4aa4ed26519b15ede45ca3fa5b955c687b4cd3ae -o /tmp/hb.tgz
rm -rf src/libs/hbb_common && mkdir -p src/libs/hbb_common
tar -xzf /tmp/hb.tgz -C src/libs/hbb_common --strip-components=1
python3 - <<'PY'
p = 'src/src/lang.rs'
s = open(p).read()
old = """pub(crate) fn cjk_ui_unavailable() -> bool {
    cfg!(all(
        target_os = "linux",
        target_arch = "aarch64",
        feature = "flutter"
    ))
}"""
new = """pub(crate) fn cjk_ui_unavailable() -> bool {
    false
}"""
assert old in s, 'cjk gate text not found'
open(p, 'w').write(s.replace(old, new, 1))
PY
mkdir -p /tmp/pc
printf 'prefix=/usr\nexec_prefix=${prefix}\nlibdir=${prefix}/lib\nincludedir=${prefix}/include\nName: libyuv\nDescription: libyuv\nVersion: 0\nLibs: -lyuv\nCflags: -I${includedir}\n' > /tmp/pc/libyuv.pc
export PKG_CONFIG_PATH=/tmp/pc:${PKG_CONFIG_PATH:-}
mkdir -p /tmp/vcpkg/installed/arm64-linux/lib
ln -sfn /usr/include /tmp/vcpkg/installed/arm64-linux/include
for pair in "libavcodec libavcodec.so.63" "libavutil libavutil.so.61" "libavformat libavformat.so.63"; do
  set -- $pair
  printf 'INPUT(/usr/lib/%s)\n' "$2" > "/tmp/vcpkg/installed/arm64-linux/lib/$1.a"
done
export VCPKG_ROOT=/tmp/vcpkg
cd src
cargo update -p openssl-sys >/dev/null 2>&1 || true
cargo update -p openssl >/dev/null 2>&1 || true
CC=clang CXX=clang++ CARGO_INCREMENTAL=0 CARGO_PROFILE_RELEASE_LTO=true CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1 CARGO_BUILD_JOBS=$(nproc) \
  cargo build --release --lib --features flutter,linux-pkg-config,hwcodec,drm
cp target/release/librustdesk.so /ci/librustdesk.so
ls -la /ci/librustdesk.so
