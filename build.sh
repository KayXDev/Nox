#!/bin/zsh
# Compila Nox.app en Nox/build. No necesita Xcode, solo las Command Line Tools.
set -euo pipefail
cd "${0:A:h}"
APP=build/Nox.app
TARGET="$(uname -m)-apple-macosx26.0"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -swift-version 5 -target "$TARGET" Hook/*.swift -o "$APP/Contents/MacOS/nox-hook"
swiftc -O -wmo -num-threads 8 -swift-version 5 -target "$TARGET" -parse-as-library App/*.swift -o "$APP/Contents/MacOS/Nox"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Nox</string>
<key>CFBundleDisplayName</key><string>Nox</string>
<key>CFBundleIdentifier</key><string>app.nox.notch</string>
<key>CFBundleExecutable</key><string>Nox</string>
<key>CFBundleIconFile</key><string>Nox</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.7.2</string>
<key>CFBundleVersion</key><string>10</string>
<key>CFBundleDevelopmentRegion</key><string>es</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
<key>NSAppleEventsUsageDescription</key><string>Nox te lleva a la pestaña de tu terminal, lee tu correo en Mail y cambia el modo oscuro cuando se lo pides.</string>
<key>NSCalendarsFullAccessUsageDescription</key><string>Nox lee tu calendario para avisarte antes de tus reuniones.</string>
<key>NSMicrophoneUsageDescription</key><string>Nox te escucha cuando dictas, cuando tomas notas de una llamada y, si lo activas, para oír «Oye Nox».</string>
<key>NSSpeechRecognitionUsageDescription</key><string>Nox convierte en texto lo que le dices.</string>
<key>NSDownloadsFolderUsageDescription</key><string>Nox ordena tus Descargas cuando se lo pides.</string>
</dict></plist>
PLIST

# El icono lo dibuja la propia app.
ICONSET=build/Nox.iconset
rm -rf "$ICONSET"
"$APP/Contents/MacOS/Nox" --icon "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/Nox.icns"
rm -rf "$ICONSET"

# Con el certificado de ./firma.sh macOS reconoce cada versión como la misma app y conserva los permisos.
SIGN=$(security find-identity -p codesigning | awk '/"Nox \(firma local\)"/{print $2; exit}')
[ -n "$SIGN" ] || echo "Sin certificado propio (./firma.sh): macOS volverá a pedir los permisos con cada versión."
codesign --force --sign "${SIGN:--}" "$APP/Contents/MacOS/nox-hook"
codesign --force --sign "${SIGN:--}" "$APP"
echo "Listo: Nox/$APP"
