#!/usr/bin/env bash
# Alarma de caída: pregunta a las direcciones públicas si responden.
# Si alguna no responde abre un aviso (issue) y termina en error; cuando vuelve, lo cierra.
# Sin secretos: solo visita páginas públicas de salud.
set -u

OBJETIVOS=(
  'Web (adker.com.co)|https://adker.com.co/api/health|version'
  'API (api.adker.com.co)|https://api.adker.com.co/api/v1/health|"database":"connected"'
  'AI Marketing (ai.adker.com.co)|https://ai.adker.com.co/healthz/|version'
)
# Solo para probar el aviso: una dirección que NO existe (no toca producción).
if [ -n "${URL_PRUEBA:-}" ]; then
  OBJETIVOS+=("PRUEBA del aviso|${URL_PRUEBA}|version")
fi

INTENTOS="${INTENTOS:-3}"   # reintentos antes de darlo por caído (evita avisar por un parpadeo)
PAUSA="${PAUSA:-20}"        # segundos entre reintentos
TOPE="${TOPE:-20}"          # segundos máximos por visita
ETIQUETA="caida"
MOTIVO=""

revisar() { # url clave -> 0 si responde 200 y trae la palabra clave; deja el porqué en MOTIVO
  local url="$1" clave="$2" i cuerpo codigo
  for i in $(seq 1 "$INTENTOS"); do
    cuerpo="$(mktemp)"
    codigo="$(curl -sS -o "$cuerpo" -w '%{http_code}' --max-time "$TOPE" \
      -A 'adker-alarma/1 (revision de disponibilidad)' "$url" 2>/dev/null)" || codigo="000"
    if [ "$codigo" = "200" ] && grep -qF -- "$clave" "$cuerpo"; then
      rm -f "$cuerpo"; MOTIVO=""; return 0
    fi
    if [ "$codigo" = "200" ]; then MOTIVO="respondió 200 pero sin el dato esperado"
    elif [ "$codigo" = "000" ]; then MOTIVO="no respondió (sin conexión o tiempo agotado)"
    else MOTIVO="respondió con error $codigo"; fi
    rm -f "$cuerpo"
    [ "$i" -lt "$INTENTOS" ] && sleep "$PAUSA"
  done
  return 1
}

# Hora de Bogotá = UTC-5 todo el año (Colombia no cambia la hora). Se calcula desde UTC para
# no depender de que la máquina tenga instalada la base de zonas horarias.
AHORA="$(date -u -d '-5 hours' '+%d-%m-%Y %H:%M')"
CAIDOS=()      # "Nombre: motivo"
NOMBRES=()     # solo el nombre, para el título
DETALLE=""

for o in "${OBJETIVOS[@]}"; do
  IFS='|' read -r nombre url clave <<< "$o"
  if revisar "$url" "$clave"; then
    DETALLE+="- ✅ ${nombre}: responde"$'\n'
  else
    DETALLE+="- 🔴 ${nombre}: ${MOTIVO}"$'\n'
    CAIDOS+=("${nombre}: ${MOTIVO}")
    NOMBRES+=("${nombre}")
  fi
done

echo "Revisión de las ${AHORA} (hora Bogotá)"
printf '%s' "$DETALLE"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  { echo "### Revisión de las ${AHORA} (hora Bogotá)"; printf '%s' "$DETALLE"; } >> "$GITHUB_STEP_SUMMARY"
fi

# Fuera de GitHub Actions (prueba local) no se abren ni cierran avisos.
EN_ACTIONS=0
[ "${GITHUB_ACTIONS:-}" = "true" ] && EN_ACTIONS=1

abierto=""
if [ "$EN_ACTIONS" = 1 ]; then
  gh label create "$ETIQUETA" --color B60205 --description "Producción no responde" >/dev/null 2>&1 || true
  abierto="$(gh issue list --label "$ETIQUETA" --state open --limit 1 --json number --jq '.[0].number // empty' 2>/dev/null || true)"
fi

if [ "${#CAIDOS[@]}" -gt 0 ]; then
  total="${#OBJETIVOS[@]}"
  if [ "${#CAIDOS[@]}" -eq "$total" ] && [ -z "${URL_PRUEBA:-}" ]; then
    lectura="Cayeron todos a la vez: lo más probable es que el servidor completo no responda."
  else
    lectura="No cayeron todos: el servidor sigue arriba y falló solo lo marcado en rojo."
  fi
  titulo="🔴 No responde: $(IFS=', '; echo "${NOMBRES[*]}")"
  # El aviso se asigna al dueño del repositorio y lo menciona: así GitHub le escribe por correo
  # aunque no tenga marcado "vigilar" este repositorio.
  dueno="${GITHUB_REPOSITORY_OWNER:-}"
  para=""
  [ -n "$dueno" ] && para="Aviso para @${dueno}."
  cuerpo="**Detectado a las ${AHORA} (hora Bogotá).** ${para}

${DETALLE}
${lectura}

Este aviso se cierra solo cuando todo vuelva a responder."
  echo "::error::${titulo}"
  if [ "$EN_ACTIONS" = 1 ] && [ -z "$abierto" ]; then
    gh issue create --title "$titulo" --label "$ETIQUETA" --body "$cuerpo" --assignee "$dueno" \
      || gh issue create --title "$titulo" --label "$ETIQUETA" --body "$cuerpo" \
      || echo "::warning::No se pudo abrir el aviso"
  fi
  exit 1
fi

if [ "$EN_ACTIONS" = 1 ] && [ -n "$abierto" ]; then
  gh issue close "$abierto" --comment "✅ **Todo volvió a responder a las ${AHORA} (hora Bogotá).**

${DETALLE}" || echo "::warning::No se pudo cerrar el aviso #${abierto}"
fi
echo "Todo responde."
