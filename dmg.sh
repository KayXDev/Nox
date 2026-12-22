#!/bin/zsh
# Mete la app ya compilada (./build.sh) en Nox.dmg, con el acceso a Aplicaciones para arrastrarla.
set -euo pipefail
cd "${0:A:h}"
codesign --verify --deep --strict build/Nox.app
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
ditto build/Nox.app "$TMP/Nox.app"
ln -s /Applications "$TMP/Applications"
hdiutil create -quiet -ov -volname Nox -srcfolder "$TMP" -fs HFS+ -format UDZO Nox.dmg
hdiutil verify -quiet Nox.dmg
echo "Listo: Nox.dmg"

# La receta de Homebrew apunta siempre al último .dmg: al publicarlo en Releases, tiene que ser este mismo archivo.
V=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" build/Nox.app/Contents/Info.plist)
H=$(shasum -a 256 Nox.dmg | cut -d' ' -f1)
sed -i '' -E "s/^  version \"[^\"]*\"/  version \"$V\"/; s/^  sha256 \"[^\"]*\"/  sha256 \"$H\"/" Casks/nox.rb
echo "Homebrew: versión $V, $H"
