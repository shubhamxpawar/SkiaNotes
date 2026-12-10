#!/usr/bin/env bash
set -euo pipefail

bundle=${1:?Flutter Linux release bundle required}
output=${2:?Absolute AppImage output path required}
packaging_dir=$(dirname "$0")
temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT

appdir="$temp/SkiaNotes.AppDir"
id=dev.skianotes.skianotes
mkdir -p "$appdir/usr/bin"
cp -a "$bundle/." "$appdir/usr/bin/"
test -x "$appdir/usr/bin/skianotes"
cp "$bundle/data/flutter_assets/assets/branding/skianotes.png" "$appdir/$id.png"
cp "$packaging_dir/../LICENSE" "$packaging_dir/THIRD_PARTY_NOTICES.md" \
  "$packaging_dir/FLUTTER-LICENSE.txt" "$packaging_dir/AppImage-RUNTIME-LICENSE.txt" "$appdir/"
cat > "$appdir/AppRun" <<'EOF'
#!/bin/sh
appdir=$(dirname "$(readlink -f "$0")")
exec "$appdir/usr/bin/skianotes" "$@"
EOF
chmod +x "$appdir/AppRun"
cat > "$appdir/$id.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=SkiaNotes
Exec=skianotes
Icon=$id
Categories=Office;Utility;
Terminal=false
StartupWMClass=$id
EOF
desktop-file-validate "$appdir/$id.desktop"

tool="$temp/appimagetool.AppImage"
curl --fail --location --retry 3 --output "$tool" \
  https://github.com/AppImage/appimagetool/releases/download/1.9.1/appimagetool-x86_64.AppImage
printf '%s  %s\n' ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0 "$tool" | sha256sum --check
chmod +x "$tool"

# The upstream continuous release URL moves. Refresh the digest and license together.
runtime="$temp/runtime-x86_64"
curl --fail --location --retry 3 --output "$runtime" \
  https://github.com/AppImage/type2-runtime/releases/download/continuous/runtime-x86_64
printf '%s  %s\n' 617aa77314d57c8b8e4fae9c3f0b35af7b30d5529cb69e98f64f92510ed98a46 "$runtime" | sha256sum --check
APPIMAGE_EXTRACT_AND_RUN=1 ARCH=x86_64 "$tool" --no-appstream --runtime-file "$runtime" "$appdir" "$output"
