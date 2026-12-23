#!/usr/bin/env bash
# Ejecuta toda la bateria repartida en procesos simultaneos.
# Uso: bash herramientas/probar.sh [PROCESOS]   (10 si no se indica)
# Los archivos de pruebas/red se reparten caso a caso; los demas, por archivo.
# Falla si algun caso falla o si alguno se queda sin ejecutar.
cd "$(dirname "$0")/.." || exit 1
export GODOT="../Godot_v4.7.1-stable_win64_console.exe"
export SALIDA; SALIDA=$(mktemp -d)
trap 'rm -rf "$SALIDA"' EXIT

mapfile -t archivos < <(find pruebas -name 'prueba_*.gd' -not -path 'pruebas/ejemplos/*' | sed 's|^pruebas/||' | sort)
for archivo in "${archivos[@]}"; do
  metodos=$(grep -oE '^func prueba_[A-Za-z0-9_]+' "pruebas/$archivo" | sed 's/^func //')
  for metodo in $metodos; do echo "$archivo::$metodo" >> "$SALIDA/esperados"; done
  case "$archivo" in
    red/*) for metodo in $metodos; do echo "$archivo::$metodo"; done ;;
    *) echo "$archivo" ;;
  esac
done > "$SALIDA/todas"
# Primero las partidas completas, que son las mas largas.
{ grep -E 'completa|dificil|arreglos' "$SALIDA/todas"; grep -vE 'completa|dificil|arreglos' "$SALIDA/todas"; } > "$SALIDA/tareas"

una() {
  local registro; registro="$SALIDA/$(echo "$1" | tr '/:' '__').log"
  "$GODOT" --headless --path . --script res://pruebas/ejecutar.gd -- "--solo=$1" > "$registro" 2>&1 \
    || echo "$1" >> "$SALIDA/fallidas"
}
export -f una
xargs -P "${1:-10}" -I{} bash -c 'una "$1"' _ {} < "$SALIDA/tareas"

cat "$SALIDA"/*.log | tr -d '\r' | grep -oE '^ok +[^ ]+' | awk '{print $2}' | sort -u > "$SALIDA/correctos"
faltan=$(sort -u "$SALIDA/esperados" | comm -23 - "$SALIDA/correctos")
echo "$(wc -l < "$SALIDA/correctos") correctos de $(sort -u "$SALIDA/esperados" | wc -l)"
if [ -s "$SALIDA/fallidas" ] || [ -n "$faltan" ]; then
  echo "Fallidos o sin ejecutar:"; echo "$faltan"
  while read -r tarea; do
    echo "--- $tarea"; grep -A8 '^FALLO' "$SALIDA/$(echo "$tarea" | tr '/:' '__').log" || tail -20 "$SALIDA/$(echo "$tarea" | tr '/:' '__').log"
  done < <(cat "$SALIDA/fallidas" 2>/dev/null)
  exit 1
fi
