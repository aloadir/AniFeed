#!/bin/bash
# Builds AniFeed for armv7 / iOS 9 and packs the .deb into out/. Run tools/setup.sh once before.
set -euo pipefail
. "$(dirname "$0")/tools/common.sh"
SDK=$TC/iPhoneOS9.3.sdk; LD=$TC/bin/arm-apple-darwin11-ld
[ -x "$LD" ] && [ -d "$SDK" ] || { echo "Run tools/setup.sh first."; exit 1; }
export LD_LIBRARY_PATH="$TC/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
VER=$(python3 -c 'import plistlib,sys; print(plistlib.load(open(sys.argv[1],"rb"))["CFBundleShortVersionString"])' "$ROOT/Res/Info.plist")
O=$ROOT/obj; D=$ROOT/out/deb; A=$D/Applications/AniFeed.app
rm -rf "$O" "$D"; mkdir -p "$O" "$A" "$D/DEBIAN"
for f in "$ROOT"/App/*.m; do
  clang -target armv7-apple-ios9.0 -isysroot "$SDK" -fobjc-arc -fblocks -Os -Wall -Wextra -Werror -Wno-unused-parameter -Wunguarded-availability \
    -c "$f" -o "$O/$(basename "$f" .m).o"
done
"$LD" -arch armv7 -ios_version_min 9.0 -syslibroot "$SDK" -pie -dead_strip -o "$A/AniFeed" "$O"/*.o \
  -framework UIKit -framework Foundation -framework CoreFoundation -framework CoreGraphics -framework QuartzCore \
  -framework CFNetwork -framework Security -lobjc -lSystem
cp "$ROOT"/Res/* "$A/"
"$TC/bin/arm-apple-darwin11-strip" -x "$A/AniFeed"
"$TC/bin/ldid" -S "$A/AniFeed"
chmod -R u=rwX,go=rX "$D"; chmod 755 "$A/AniFeed"
cat > "$D/DEBIAN/control" <<C
Package: app.anifeed
Name: AniFeed
Version: $VER
Architecture: iphoneos-arm
Section: Multimedia
Priority: optional
Maintainer: AniFeed
Installed-Size: $(du -sk "$D/Applications" | cut -f1)
Description: Follow anime series through saved Nyaa searches
C
for s in postinst postrm; do cat > "$D/DEBIAN/$s" <<'C'
#!/bin/sh
if [ -x /usr/bin/uicache ]; then su mobile -c /usr/bin/uicache 2>/dev/null || /usr/bin/uicache || true; fi
exit 0
C
chmod 755 "$D/DEBIAN/$s"; done
# gzip only: the package tools on iOS 9 don't know newer formats
dpkg-deb --root-owner-group -Zgzip -b "$D" "$ROOT/out/AniFeed_$VER.deb"
