#!/usr/bin/env bash
# Instala la release de prueba en el emulador (instalación nueva), la abre y espera el resultado
# de lib/dev/autotest_release.dart (DIAG=release, RELEASE_CI=true). Falla si alguna comprobación
# falla: sobre todo, si yt-dlp o la búsqueda de YouTube no funcionan en la release.
set -u
APK=build/app/outputs/flutter-apk/app-release.apk
adb install "$APK"
adb logcat -c
adb shell monkey -p com.drmusic.free -c android.intent.category.LAUNCHER 1 >/dev/null
adb logcat -v brief | grep --line-buffered -E 'DRREL|DRYTDLP|AndroidRuntime' > prueba.log &
for _ in $(seq 1 200); do
  grep -q 'DRREL FIN' prueba.log && break
  sleep 3
done
sed 's/^.*DRREL //' prueba.log
# Cada comprobación que falló, como anotación (se ve en el resumen sin abrir el registro).
grep -E 'DRREL (FALLA|EXCEPCION)' prueba.log | sed 's/^.*DRREL //' | while IFS= read -r l; do
  echo "::error::$l"
done
# Bloqueo anti-bot de YouTube a la IP de GitHub: aviso, no falla (lo decide la prueba en la app).
grep -E 'DRREL AVISO' prueba.log | sed 's/^.*DRREL AVISO //' | while IFS= read -r l; do
  echo "::warning::$l"
done
grep -q 'DRREL FIN' prueba.log || echo "::error::La prueba no terminó (últimas líneas: $(tail -3 prueba.log | sed 's/^.*DRREL //' | tr '
' ' '))"
if ! grep -q 'DRREL FIN fallas=0' prueba.log; then
  echo "::error::La release no pasó la prueba de YouTube (yt-dlp, búsqueda o actualización). Ver el registro arriba."
  exit 1
fi
echo "La release pasó la prueba de YouTube."
