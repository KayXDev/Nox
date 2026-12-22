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
