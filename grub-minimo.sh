#!/usr/bin/env bash
# ============================================================================
#  GRUB-MINIMO — menú de arranque minimalista para Kubuntu con arranque dual
#
#  sudo bash grub-minimo.sh                  menú principal
#  sudo bash grub-minimo.sh --vista-previa   ver cómo quedaría el menú (no cambia nada)
#  sudo bash grub-minimo.sh --aplicar        aplicar tema e iconos y ocultar entradas
#  sudo bash grub-minimo.sh --restaurar      volver a tu menú de antes
#  sudo bash grub-minimo.sh --estado         ver qué hay ahora en el menú
#
#  Opciones:  --fondo IMAGEN    usar una imagen de fondo: el nombre de una imagen de la
#                               carpeta Imagenes/ del proyecto o cualquier ruta
#             --iconos ESTILO   «gris» (por defecto) o «color» (colores de cada sistema)
#             --oscurecer N     oscurecer la imagen, 0–90 % (por defecto 0: brillo completo)
#             --sin-fondo       quitar la imagen y volver al fondo liso
#             --mantener-uefi   no ocultar «UEFI Firmware Settings»
#             --si              no preguntar (responde «sí» a la confirmación)
#
#  Qué hace, sin borrar nada:
#   · Tema minimalista con iconos por sistema operativo (theme.txt + PNG).
#   · Oculta «Advanced options», los «Memory test» y «UEFI Firmware Settings»
#     quitando el permiso de ejecución a sus generadores de /etc/grub.d.
#   · Las entradas sin icono propio (p. ej. Fortnite) reciben uno predeterminado,
#     sin editar el archivo que las crea.
#   · Deja intactas el resto de entradas (Windows, Fortnite, otros sistemas)
#     y mantiene os-prober activo para que aparezcan sistemas nuevos.
#   · Genera el menú nuevo en un entorno aislado y lo valida antes de instalarlo.
# ============================================================================
# shellcheck disable=SC1090  # se cargan los archivos de configuración de GRUB del sistema
set -euo pipefail
shopt -s nullglob

readonly APP="grub-minimo"
readonly VERSION="1.0.0"
DIR_SCRIPT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
readonly DIR_SCRIPT
readonly TEMA_ORIGEN="$DIR_SCRIPT/tema"
readonly DIR_IMAGENES="$DIR_SCRIPT/Imagenes"   # aquí copia el usuario sus fondos

readonly GRUB_D="/etc/grub.d"
readonly DEFAULT_GRUB="/etc/default/grub"
readonly DEFAULT_GRUB_D="/etc/default/grub.d"
readonly GRUB_CFG="/boot/grub/grub.cfg"
readonly GRUBENV="/boot/grub/grubenv"
readonly TEMA_DESTINO="/boot/grub/themes/$APP"
readonly DROPIN="$DEFAULT_GRUB_D/99-$APP.cfg"
readonly SUFIJO="_minimo"   # envoltorios: /etc/grub.d/<original>_minimo
readonly RESPALDOS="/var/backups/$APP"
readonly ESTADO="$RESPALDOS/estado"
readonly MARCA="# Creado por GRUB-MINIMO"
readonly FONDO_GUARDADO="$RESPALDOS/fondo.jpg"   # tu imagen ya preparada, para reaplicar
readonly PREFERENCIAS="$RESPALDOS/preferencias"
readonly ANCHO_FONDO=1920 ALTO_FONDO=1080

OCULTAR_UEFI=1
SI=0
TMP=""
FONDO_ORIGEN=""      # imagen indicada con --fondo
SIN_FONDO=0
OSCURECER=0
ICONOS=""            # gris | color; vacío = el elegido la última vez
FONDO_LISTO=""       # imagen ya convertida para esta ejecución
STAGE=""             # tema preparado dentro de /boot/grub, antes de instalarlo
DESTINO_CREADO=0

# --- Utilidades de salida ---------------------------------------------------
if [[ -t 1 ]]; then
  B=$'\033[1m'; R=$'\033[0m'; GRIS=$'\033[0;90m'; VERDE=$'\033[0;32m'
  AMARILLO=$'\033[0;33m'; ROJO=$'\033[0;31m'
else
  B=""; R=""; GRIS=""; VERDE=""; AMARILLO=""; ROJO=""
fi
titulo() { printf '\n%s✦ %s%s\n' "$B" "$*" "$R"; }
info()   { printf '  %s\n' "$*"; }
ok()     { printf '  %s✓%s %s\n' "$VERDE" "$R" "$*"; }
aviso()  { printf '  %s! %s%s\n' "$AMARILLO" "$*" "$R"; }
fallo()  { printf '  %s✗ %s%s\n' "$ROJO" "$*" "$R" >&2; }
morir()  { fallo "$*"; exit 1; }

confirmar() {  # pregunta → 0 si la respuesta es sí
  (( SI )) && return 0
  local r
  read -r -p "  $1 [s/N] " r || return 1
  [[ "$r" =~ ^[sSyY]$ ]]
}

limpiar() {
  [[ -n "$TMP" && -d "$TMP" ]] && rm -rf "$TMP"
  [[ -n "$STAGE" && -d "$STAGE" ]] && rm -rf "$STAGE"
  # Si la carpeta del tema se creó solo para la prueba y quedó vacía, se quita.
  if (( DESTINO_CREADO )); then
    rmdir "$TEMA_DESTINO" 2>/dev/null
    (( DESTINO_CREADO == 2 )) && rmdir "${TEMA_DESTINO%/*}" 2>/dev/null
  fi
  return 0
}
trap limpiar EXIT

# --- Comprobaciones previas -------------------------------------------------
requisitos() {
  if (( EUID != 0 )); then
    info "Hace falta permiso de administrador; se pedirá tu contraseña."
    exec sudo -- bash "$0" "$@"
  fi
  local c
  for c in grub-mkconfig grub-script-check grub-editenv unshare mount awk flock file; do
    command -v "$c" >/dev/null || morir "No encuentro «$c». ¿Está instalado GRUB (paquete grub-common)?"
  done
  [[ -f "$GRUB_CFG" ]]       || morir "No existe $GRUB_CFG; este equipo no parece arrancar con GRUB."
  [[ -f "$DEFAULT_GRUB" ]]   || morir "No existe $DEFAULT_GRUB."
  [[ -f "$GRUB_D/10_linux" ]] || morir "No existe $GRUB_D/10_linux; no sé generar la entrada de Linux."
  [[ -d "$TEMA_ORIGEN" && -f "$TEMA_ORIGEN/theme.txt" ]] \
    || morir "Falta la carpeta tema/ junto al script ($TEMA_ORIGEN)."
  mkdir -p "$RESPALDOS"
  exec 9>"$RESPALDOS/.bloqueo"
  flock -n 9 || morir "Ya hay otra ejecución de $APP en marcha."
  TMP="$(mktemp -d "/tmp/$APP.XXXXXX")"
}

# --- Lectura de un grub.cfg -------------------------------------------------
# Imprime una línea por entrada de primer nivel:  tipo␟id␟clases␟título (separados por el carácter 0x1F)
entradas() {
  awk '
    function cadena(s,   c, q, r, i) {   # lee una cadena entre comillas al inicio de s
      q = substr(s, 1, 1); r = ""; i = 2
      if (q != "\047" && q != "\"") { match(s, /^[^ \t]+/); RESTO = substr(s, RLENGTH + 1); return substr(s, 1, RLENGTH) }
      while (i <= length(s)) {
        c = substr(s, i, 1)
        if (q == "\"" && c == "\\") { r = r substr(s, i + 1, 1); i += 2; continue }
        if (c == q) {
          if (q == "\047" && substr(s, i, 4) == "\047\\\047\047") { r = r "\047"; i += 4; continue }
          RESTO = substr(s, i + 1); return r
        }
        r = r c; i++
      }
      RESTO = ""; return r
    }
    {
      linea = $0; sub(/^[ \t]+/, "", linea)
      if (linea ~ /^(menuentry|submenu)[ \t]/) {
        tipo = (linea ~ /^menuentry/) ? "menuentry" : "submenu"
        resto = linea; sub(/^(menuentry|submenu)[ \t]+/, "", resto)
        titulo = cadena(resto); resto = RESTO
        id = ""; clases = ""
        n = split(resto, p, /[ \t]+/)
        for (k = 1; k <= n; k++) {
          if (p[k] == "--class" && k < n) { clases = clases (clases == "" ? "" : ",") p[k + 1]; gsub(/[\047"]/, "", clases) }
          if (p[k] == "$menuentry_id_option" && k < n) { id = p[k + 1]; gsub(/[\047"]/, "", id) }
        }
        if (prof == 0) printf "%s\037%s\037%s\037%s\n", tipo, id, clases, titulo
      }
      if (linea ~ /\{[ \t]*$/) prof++
      else if (linea ~ /^\}[ \t]*$/ && prof > 0) prof--
    }' "$1"
}

# ¿Esta entrada es de las que se ocultan?  (tipo id clases)
es_oculta() {
  local tipo=$1 id=$2 clases=$3
  [[ $tipo == submenu && $id == gnulinux-advanced-* ]] && return 0
  [[ $tipo == menuentry && ( $id == memtest86* || ",$clases," == *",memtest,"* ) ]] && return 0
  (( OCULTAR_UEFI )) && [[ $tipo == menuentry && $id == uefi-firmware ]] && return 0
  return 1
}

clave_de() {  # id si existe, si no el título
  if [[ -n $1 ]]; then printf 'id:%s' "$1"; else printf 'titulo:%s' "$2"; fi
}

icono_de() {  # clases separadas por coma → nombre del icono que mostrará GRUB
  local c IFS=,
  for c in $1; do
    [[ -f "$TEMA_ORIGEN/icons/$c.png" ]] && { printf '%s' "$c"; return; }
  done
  printf ''
}

mostrar_menu() {  # archivo → lista legible del menú con su icono
  local tipo id clases tit ic n=0
  while IFS=$'\037' read -r tipo id clases tit; do
    ic="$(icono_de "$clases")"
    if [[ -n $ic ]]; then
      printf '    %s%-2s%s %-56s %sicono: %s%s\n' "$GRIS" "$n" "$R" "$tit" "$GRIS" "$ic" "$R"
    else
      printf '    %s%-2s%s %-56s %ssin icono%s\n' "$GRIS" "$n" "$R" "$tit" "$AMARILLO" "$R"
    fi
    n=$((n + 1))
  done < <(entradas "$1")
}

# --- Configuración efectiva de GRUB -----------------------------------------
valor_config() {  # variable → valor tal como lo verá grub-mkconfig
  # Se carga igual que lo hace grub-mkconfig: /etc/default/grub y luego grub.d/*.cfg
  ( set +eu
    . "$DEFAULT_GRUB"
    for x in "$DEFAULT_GRUB_D"/*.cfg; do [[ -e $x && $x != "$DROPIN" ]] && . "$x"; done
    eval "printf '%s' \"\${$1-}\"" ) 2>/dev/null
}

saved_entry_actual() {
  grub-editenv "$GRUBENV" list 2>/dev/null | sed -n 's/^saved_entry=//p' | head -n1
}

# Traduce una referencia de GRUB (número, id, título o ruta «a>b») a la clave
# estable de la entrada de primer nivel en el archivo dado. Vacío si no existe.
resolver_ref() {
  local ref=$1 archivo=$2 primero tipo id clases tit n=0
  primero="${ref%%>*}"
  while IFS=$'\037' read -r tipo id clases tit; do
    if [[ $primero =~ ^[0-9]+$ ]]; then
      (( n == primero )) && { printf '%s\037%s\037%s\037%s' "$tipo" "$id" "$clases" "$tit"; return; }
    elif [[ $primero == "$id" || $primero == "$tit" ]]; then
      printf '%s\037%s\037%s\037%s' "$tipo" "$id" "$clases" "$tit"; return
    fi
    n=$((n + 1))
  done < <(entradas "$archivo")
}

entrada_kubuntu() {  # archivo → id de la entrada principal del Linux de este equipo
  entradas "$1" | awk -F'\037' '$1 == "menuentry" && $2 ~ /^gnulinux-simple-/ { print $2; exit }'
}

# --- Respaldo ---------------------------------------------------------------
RESPALDO_ACTUAL=""
respaldar() {
  local fecha dir rutas=() r
  fecha="$(date +%Y-%m-%d_%H-%M-%S)"
  dir="$RESPALDOS/$fecha"
  mkdir -p "$dir"
  for r in etc/default/grub etc/default/grub.d etc/grub.d boot/grub/grub.cfg boot/grub/grubenv; do
    [[ -e "/$r" ]] && rutas+=("$r")
  done
  tar -C / -cpzf "$dir/respaldo.tar.gz" "${rutas[@]}"
  tar -tzf "$dir/respaldo.tar.gz" >/dev/null || morir "El respaldo quedó dañado; no sigo."
  cp -p "$GRUB_CFG" "$dir/grub.cfg"
  # El primer respaldo se guarda aparte y nunca se sobrescribe.
  [[ -e "$RESPALDOS/original" ]] || ln -s "$fecha" "$RESPALDOS/original"
  # Se conservan los 10 respaldos más recientes además del original.
  local original viejo
  original="$(readlink "$RESPALDOS/original")"
  while read -r viejo; do
    [[ $(basename "$viejo") != "$original" ]] && rm -rf "$viejo"
  done < <(find "$RESPALDOS" -mindepth 1 -maxdepth 1 -type d -name '20*' | sort -r | tail -n +11)
  RESPALDO_ACTUAL="$dir"
  ok "Respaldo guardado en $dir"
}

# --- Cambios en la configuración --------------------------------------------
# Generadores cuyas entradas se ocultan del todo.
generadores_ocultos() {
  local f
  for f in "$GRUB_D"/*memtest86*; do [[ $f == *"$SUFIJO" ]] || printf '%s\n' "$f"; done
  if (( OCULTAR_UEFI )); then
    for f in "$GRUB_D"/*uefi-firmware*; do [[ $f == *"$SUFIJO" ]] || printf '%s\n' "$f"; done
  fi
}

# Generadores que producen entradas sin clase (sin icono) en este archivo.
generadores_sin_clase() {  # grub.cfg
  awk '
    /^### BEGIN \/etc\/grub\.d\// { sec = $3; sub(/.*\//, "", sec); next }
    /^### END / { sec = ""; next }
    {
      linea = $0; sub(/^[ \t]+/, "", linea)
      if (prof == 0 && sec != "" && linea ~ /^(menuentry|submenu)[ \t]/ && linea !~ /--class/) print sec
      if (linea ~ /\{[ \t]*$/) prof++
      else if (linea ~ /^\}[ \t]*$/ && prof > 0) prof--
    }' "$1" | sort -u
}

# Calcula una sola vez qué generadores se envuelven (ENVOLVER) y cuáles pierden el
# permiso de ejecución (OCULTAR). Se envuelven 10_linux (para quitar el submenú) y
# los que dan entradas sin icono, como la de Fortnite (para ponerles uno genérico).
ENVOLVER=""; OCULTAR=""
planear_generadores() {
  local ocultos base f lista=""
  ocultos="$(generadores_ocultos | sort -u)"
  lista+="$GRUB_D/10_linux"$'\n'
  while read -r base; do
    [[ -z $base || $base == *"$SUFIJO" || $base == 00_header ]] && continue
    lista+="$GRUB_D/$base"$'\n'
  done < <(generadores_sin_clase "$GRUB_CFG")
  lista+="$(generadores_envueltos)"$'\n'
  if (( ! OCULTAR_UEFI )); then
    for f in "$GRUB_D"/*uefi-firmware*; do [[ $f == *"$SUFIJO" ]] || lista+="$f"$'\n'; done
  fi
  ENVOLVER="$(while read -r f; do
      [[ -n $f && -f $f ]] || continue
      grep -qxF -- "$f" <<<"$ocultos" && continue
      printf '%s\n' "$f"
    done <<<"$lista" | sort -u)"
  OCULTAR="$(printf '%s\n%s\n' "$ocultos" "$ENVOLVER" | sed '/^$/d' | sort -u)"
}

generadores_a_ocultar() { [[ -n $OCULTAR ]] && printf '%s\n' "$OCULTAR"; return 0; }
generadores_a_envolver() { [[ -n $ENVOLVER ]] && printf '%s\n' "$ENVOLVER"; return 0; }

generadores_a_reactivar() {  # ocultados antes por este script que ya no se quieren ocultar
  comm -23 <(generadores_deshabilitados) <(generadores_a_ocultar)
}

envoltorios_sobrantes() {  # envueltos antes que ya no hace falta envolver
  comm -23 <(generadores_envueltos) <(generadores_a_envolver)
}

escribir_envoltorio() {  # destino nombre_del_original
  local filtrar=0
  [[ $2 == 10_linux ]] && filtrar=1
  sed -e "s|@ORIGINAL@|$2|g" -e "s|@FILTRAR@|$filtrar|g" >"$1" <<'EOF'
#!/bin/sh
# Creado por GRUB-MINIMO (grub-minimo.sh). Para quitarlo usa: grub-minimo.sh --restaurar
#
# Ejecuta el generador original «@ORIGINAL@» (que queda sin permiso de ejecución, sin
# cambiar su contenido) y retoca su salida:
#   · pone «--class os» (icono genérico) a las entradas que no tienen ninguna clase;
#   · en 10_linux, además, quita el submenú «Advanced options».
# Si el original vuelve a ser ejecutable (por ejemplo, tras actualizar GRUB), este
# archivo no hace nada para no duplicar entradas.
set -e
original="$(dirname "$(readlink -f "$0")")/@ORIGINAL@"
[ -f "$original" ] || exit 0
[ -x "$original" ] && exit 0

interprete="$(sed -n '1s/^#![[:space:]]*//p' "$original")"
salida="$(${interprete:-/bin/sh} "$original")"

if [ @FILTRAR@ = 1 ]; then
  filtrada="$(printf '%s\n' "$salida" | awk '
    /^submenu[ \t]/ { saltar = 1; next }
    saltar && /^}[ \t]*$/ { saltar = 0; next }
    !saltar { print }
  ')"
  # Si por algún motivo el filtro dejara el menú sin Linux, se usa la salida completa.
  if printf '%s\n' "$filtrada" | grep -q '^menuentry[ \t]'; then
    salida="$filtrada"
  fi
fi

printf '%s\n' "$salida" | awk '
  /^[ \t]*(menuentry|submenu)[ \t]/ && !/--class/ && /\{[ \t]*$/ { sub(/[ \t]*\{[ \t]*$/, " --class os {") }
  { print }
'
EOF
  chmod 0755 "$1"
}

escribir_dropin() {  # destino default_nuevo
  {
    printf '%s (grub-minimo.sh). Para quitarlo usa: grub-minimo.sh --restaurar\n' "$MARCA"
    printf 'GRUB_THEME="%s/theme.txt"\n' "$TEMA_DESTINO"
    printf '# Buscar otros sistemas (Windows, otras distribuciones) en cada actualización.\n'
    printf 'GRUB_DISABLE_OS_PROBER=false\n'
    printf 'GRUB_DISABLE_RECOVERY=true\n'
    if [[ -n ${2-} ]]; then
      printf '# Tu opción predeterminada, guardada por nombre para que no cambie al ocultar entradas.\n'
      printf "GRUB_DEFAULT='%s'\n" "${2//\'/\'\\\'\'}"
    fi
    case "$(valor_config GRUB_TERMINAL_OUTPUT)$(valor_config GRUB_TERMINAL)" in
      *console*) printf '# El tema necesita modo gráfico.\nGRUB_TERMINAL_OUTPUT=gfxterm\n' ;;
    esac
  } >"$1"
  chmod 0644 "$1"
}

# Decide cómo queda la opción predeterminada tras ocultar entradas.
# Rellena DEFAULT_NUEVO (para GRUB_DEFAULT) y SAVED_NUEVO (para grubenv).
DEFAULT_NUEVO=""; SAVED_NUEVO=""
planear_predeterminada() {
  local def saved linea tipo id clases tit kub
  DEFAULT_NUEVO=""; SAVED_NUEVO=""
  # Si ya estaba aplicado, se conserva la opción que se guardó entonces.
  if [[ -f $DROPIN ]]; then
    DEFAULT_NUEVO="$( (set +eu; . "$DROPIN"; [[ ${GRUB_DEFAULT-} != saved ]] && grep -q '^GRUB_DEFAULT=' "$DROPIN" && printf '%s' "$GRUB_DEFAULT") 2>/dev/null || true)"
    [[ -n $DEFAULT_NUEVO ]] && return 0
  fi
  def="$(valor_config GRUB_DEFAULT)"; def="${def:-0}"
  kub="$(entrada_kubuntu "$GRUB_CFG")"
  if [[ $def == saved ]]; then
    saved="$(saved_entry_actual)"
    [[ -z $saved ]] && return 0
    linea="$(resolver_ref "$saved" "$GRUB_CFG")"
    [[ -z $linea ]] && return 0
    IFS=$'\037' read -r tipo id clases tit <<<"$linea"
    if es_oculta "$tipo" "$id" "$clases"; then
      SAVED_NUEVO="$kub"
      aviso "La última opción guardada estaba en una entrada que se oculta; pasará a Kubuntu."
    elif [[ $saved =~ ^[0-9] ]]; then
      SAVED_NUEVO="${id:-$tit}"
    fi
    return 0
  fi
  # Un número de posición dejaría de apuntar a la misma entrada al ocultar otras:
  # se cambia por su identificador. Lo mismo si apuntaba a una entrada que se oculta.
  linea="$(resolver_ref "$def" "$GRUB_CFG")"
  if [[ -z $linea ]]; then
    [[ $def =~ ^[0-9]+$ ]] && DEFAULT_NUEVO="$kub"
    return 0
  fi
  IFS=$'\037' read -r tipo id clases tit <<<"$linea"
  if es_oculta "$tipo" "$id" "$clases"; then
    DEFAULT_NUEVO="$kub"
    aviso "Tu opción predeterminada estaba en una entrada que se oculta; pasará a Kubuntu."
  elif [[ $def =~ ^[0-9] ]]; then
    DEFAULT_NUEVO="${id:-$tit}"
  fi
}

# Prepara copias de /etc/grub.d y /etc/default/grub.d con los cambios aplicados.
preparar_copias() {  # modo(aplicar|restaurar)
  local modo=$1 f base
  rm -rf "$TMP/grub.d" "$TMP/default.d"
  cp -a "$GRUB_D" "$TMP/grub.d"
  mkdir -p "$TMP/default.d"
  [[ -d $DEFAULT_GRUB_D ]] && cp -a "$DEFAULT_GRUB_D/." "$TMP/default.d/"
  if [[ $modo == aplicar ]]; then
    # Lo que se ocultó antes y ahora se quiere ver (p. ej. --mantener-uefi) vuelve a activarse.
    while read -r f; do
      base="$(basename "$f")"
      [[ -e "$TMP/grub.d/$base" ]] && chmod a+x "$TMP/grub.d/$base"
    done < <(generadores_a_reactivar)
    while read -r f; do rm -f "$TMP/grub.d/$(basename "$f")$SUFIJO"; done < <(envoltorios_sobrantes)
    while read -r f; do
      [[ -e $f ]] && chmod a-x "$TMP/grub.d/$(basename "$f")"
    done < <(generadores_a_ocultar)
    while read -r f; do
      base="$(basename "$f")"
      escribir_envoltorio "$TMP/grub.d/$base$SUFIJO" "$base"
    done < <(generadores_a_envolver)
    escribir_dropin "$TMP/default.d/$(basename "$DROPIN")" "$DEFAULT_NUEVO"
  else
    while read -r f; do
      base="$(basename "$f")"
      [[ -e "$TMP/grub.d/$base" ]] && chmod a+x "$TMP/grub.d/$base"
    done < <(generadores_deshabilitados)
    while read -r f; do rm -f "$TMP/grub.d/$(basename "$f")"; done < <(envoltorios_creados)
    rm -f "$TMP/default.d/$(basename "$DROPIN")"
  fi
}

# Genera el menú con las copias montadas encima de las originales, en un espacio
# de montaje privado: el sistema real no ve ningún cambio.
generar_aislado() {  # salida
  local salida=$1
  [[ -d $DEFAULT_GRUB_D ]] || mkdir -p "$DEFAULT_GRUB_D"
  local tema="${STAGE:-}"
  if [[ -n $tema && ! -d $TEMA_DESTINO ]]; then
    [[ -d ${TEMA_DESTINO%/*} ]] || DESTINO_CREADO=2   # también se crea la carpeta themes
    (( DESTINO_CREADO )) || DESTINO_CREADO=1
    mkdir -p "$TEMA_DESTINO"
  fi
  if ! unshare --mount --propagation private -- bash -c '
        set -e
        mount --bind "$1" /etc/grub.d
        mount --bind "$2" /etc/default/grub.d
        [ -n "$4" ] && mount --bind "$4" "$5"
        grub-mkconfig -o "$3"
      ' _ "$TMP/grub.d" "$TMP/default.d" "$salida" "$tema" "$TEMA_DESTINO" >"$TMP/mkconfig.log" 2>&1; then
    fallo "No se pudo generar el menú de prueba. Detalle:"
    sed 's/^/      /' "$TMP/mkconfig.log" | tail -n 20 >&2
    return 1
  fi
}

# --- Validación -------------------------------------------------------------
# Comprueba que un grub.cfg es seguro de instalar. modo: aplicar | restaurar
validar() {
  local cfg=$1 modo=$2 errores=0 tipo id clases tit clave kub linux_ruta def ref
  declare -A nuevas=()

  if grub-script-check "$cfg" 2>"$TMP/check.log"; then
    ok "Sintaxis del menú correcta (grub-script-check)."
  else
    fallo "El menú generado tiene errores de sintaxis:"; sed 's/^/      /' "$TMP/check.log" >&2
    return 1
  fi

  while IFS=$'\037' read -r tipo id clases tit; do
    nuevas["$(clave_de "$id" "$tit")"]=1
    nuevas["titulo:$tit"]=1
  done < <(entradas "$cfg")

  # 1. Todas las entradas actuales que no se ocultan deben seguir existiendo.
  while IFS=$'\037' read -r tipo id clases tit; do
    [[ $modo == aplicar ]] && es_oculta "$tipo" "$id" "$clases" && continue
    clave="$(clave_de "$id" "$tit")"
    if [[ -n ${nuevas[$clave]-} || -n ${nuevas["titulo:$tit"]-} ]]; then
      ok "Se mantiene: $tit"
    else
      fallo "Desaparecería: $tit"; errores=$((errores + 1))
    fi
  done < <(entradas "$GRUB_CFG")

  # 2. La entrada principal de Linux existe y su kernel e initrd están en disco.
  kub="$(entrada_kubuntu "$cfg")"
  if [[ -z $kub ]]; then
    fallo "No hay entrada principal de Linux en el menú nuevo."; errores=$((errores + 1))
  else
    while read -r linux_ruta; do
      if [[ -e "/boot/$(basename "$linux_ruta")" || -e "$linux_ruta" ]]; then
        ok "Kernel/initrd presente: $(basename "$linux_ruta")"
      else
        fallo "No encuentro en disco: $linux_ruta"; errores=$((errores + 1))
      fi
    done < <(awk -v id="$kub" '
        index($0, "\047" id "\047") && /menuentry/ { dentro = 1; next }
        dentro && /^[ \t]*(linux|initrd)[ \t]/ { for (i = 2; i <= NF; i++) if ($i ~ /^\//) { print $i; break } }
        dentro && /^}/ { exit }' "$cfg")
  fi

  # 3. La opción predeterminada apunta a una entrada que existe.
  def="$(awk '/^[ \t]*set default=/ && !/next_entry/ { sub(/.*set default=/, ""); gsub(/"/, ""); print; exit }' "$cfg")"
  ref="$def"
  if [[ $def == '${saved_entry}' ]]; then
    ref="${SAVED_NUEVO:-$(saved_entry_actual)}"
  fi
  if [[ -z $ref ]] || [[ -n "$(resolver_ref "$ref" "$cfg")" ]]; then
    ok "Opción predeterminada válida: ${ref:-0}"
  else
    fallo "La opción predeterminada «$ref» no existe en el menú nuevo."; errores=$((errores + 1))
  fi

  # 4. El tema se carga (solo al aplicar).
  if [[ $modo == aplicar ]]; then
    if grep -q "^set theme=.*$APP/theme.txt" "$cfg"; then
      ok "El tema se cargará desde $TEMA_DESTINO"
    else
      aviso "GRUB no podrá leer el tema; el menú funcionará pero sin diseño nuevo."
    fi
    if [[ -n "$(fondo_a_usar)" ]]; then
      if grep -q '^insmod jpeg' "$cfg"; then ok "La imagen de fondo se cargará."
      else fallo "GRUB no cargaría el lector de JPEG para el fondo."; errores=$((errores + 1)); fi
    fi
    while IFS=$'\037' read -r tipo id clases tit; do
      es_oculta "$tipo" "$id" "$clases" && aviso "Sigue visible (no es grave): $tit"
    done < <(entradas "$cfg")
  fi

  (( errores == 0 ))
}

# --- Instalación ------------------------------------------------------------
instalar_cfg() {  # archivo validado
  local nuevo="$GRUB_CFG.$APP.nuevo"
  cp "$1" "$nuevo"
  chmod --reference="$GRUB_CFG" "$nuevo"
  grub-script-check "$nuevo" || { rm -f "$nuevo"; morir "La copia final no pasó la revisión; no se tocó tu menú."; }
  sync
  mv -f "$nuevo" "$GRUB_CFG"
  sync
  ok "Menú instalado en $GRUB_CFG"
}

# ¿Está apt/dpkg instalando algo ahora? Se mira si alguien tiene bloqueado el archivo
# de bloqueo de dpkg (como hacen apt y dpkg), no qué procesos existen: el servicio
# unattended-upgrades está siempre en marcha aunque no esté instalando nada.
paquetes_ocupados() {
  local f ino
  for f in /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock; do
    [[ -e $f ]] || continue
    ino="$(stat -c %i "$f" 2>/dev/null)" || continue
    awk -v ino="$ino" '{ n = split($6, d, ":"); if (d[n] == ino) { hay = 1 } } END { exit !hay }' /proc/locks \
      && return 0
  done
  return 1
}

# Antes de cambiar algo, espera (hasta 10 minutos) a que termine una instalación de
# paquetes: si se está instalando un kernel, GRUB se regenerará al terminar.
esperar_paquetes() {
  paquetes_ocupados || return 0
  aviso "Se están instalando paquetes ahora mismo; espero a que terminen…"
  local i
  for (( i = 0; i < 120; i++ )); do
    sleep 5
    paquetes_ocupados || { ok "La instalación de paquetes terminó."; return 0; }
  done
  morir "La instalación de paquetes sigue en curso tras 10 minutos. No se cambió nada; inténtalo más tarde."
}

generadores_deshabilitados() {
  [[ -f $ESTADO ]] && sed -n 's/^deshabilitado=//p' "$ESTADO" | sort -u
  return 0
}

generadores_envueltos() {
  [[ -f $ESTADO ]] && sed -n 's/^envuelto=//p' "$ESTADO" | sort -u
  return 0
}

envoltorios_creados() {  # archivos *_minimo de /etc/grub.d creados por este script
  local f
  for f in "$GRUB_D"/*"$SUFIJO"; do
    grep -q 'Creado por GRUB-MINIMO' "$f" 2>/dev/null && printf '%s\n' "$f"
  done
  return 0
}

guardar_estado() {  # lista de archivos deshabilitados por este script (uno por línea)
  local tmp="$ESTADO.nuevo" saved_previo=""
  [[ -f $ESTADO ]] && saved_previo="$(sed -n 's/^saved_entry_anterior=//p' "$ESTADO" | head -n1)"
  {
    printf 'version=%s\n' "$VERSION"
    printf 'fecha=%s\n' "$(date -Iseconds)"
    printf 'respaldo=%s\n' "$RESPALDO_ACTUAL"
    { comm -12 <(generadores_deshabilitados) <(generadores_a_ocultar); printf '%s\n' "$1"; } \
      | sed '/^$/d' | sort -u | sed 's/^/deshabilitado=/'
    generadores_a_envolver | sed 's/^/envuelto=/'
    if [[ -n $saved_previo ]]; then
      printf 'saved_entry_anterior=%s\n' "$saved_previo"
    elif [[ -n $SAVED_NUEVO ]]; then
      printf 'saved_entry_anterior=%s\n' "$(saved_entry_actual)"
    fi
  } >"$tmp"
  mv -f "$tmp" "$ESTADO"
}

# Aplica en el sistema real los cambios ya probados.
cambiar_sistema() {
  local f nuevos=""
  while read -r f; do [[ -e $f ]] && chmod a+x "$f"; done < <(generadores_a_reactivar)
  while read -r f; do
    if [[ -x $f ]]; then chmod a-x "$f"; nuevos+="$f"$'\n'; fi
  done < <(generadores_a_ocultar)
  while read -r f; do rm -f "$f$SUFIJO"; done < <(envoltorios_sobrantes)
  while read -r f; do escribir_envoltorio "$f$SUFIJO" "$(basename "$f")"; done < <(generadores_a_envolver)
  mkdir -p "$DEFAULT_GRUB_D"
  escribir_dropin "$DROPIN" "$DEFAULT_NUEVO"
  guardar_estado "$nuevos"
  [[ -n $SAVED_NUEVO ]] && grub-editenv "$GRUBENV" set saved_entry="$SAVED_NUEVO"
  return 0
}

deshacer_sistema() {
  local f anterior
  while read -r f; do [[ -e $f ]] && chmod a+x "$f"; done < <(generadores_deshabilitados)
  while read -r f; do rm -f "$f"; done < <(envoltorios_creados)
  rm -f "$DROPIN"
  if [[ -f $ESTADO ]]; then
    anterior="$(sed -n 's/^saved_entry_anterior=//p' "$ESTADO" | head -n1)"
    [[ -n $anterior ]] && grub-editenv "$GRUBENV" set saved_entry="$anterior"
  fi
  return 0
}

# --- Imagen de fondo --------------------------------------------------------
# GRUB solo lee JPEG «baseline», PNG no entrelazado y TGA, y escalar fotos grandes
# al arrancar es lento. Por eso la imagen se recorta a 1920×1080, se oscurece para
# que el texto se lea y se guarda como JPEG baseline.
convertir_fondo() {  # origen destino
  local o=$1 d=$2 f=$(( 100 - OSCURECER ))
  local tam="${ANCHO_FONDO}x${ALTO_FONDO}"
  if command -v magick >/dev/null || command -v convert >/dev/null; then
    "$(command -v magick || command -v convert)" "${o}[0]" -auto-orient -resize "$tam^" \
      -gravity center -extent "$tam" -fill black -colorize "$OSCURECER" -strip \
      -interlace none -sampling-factor 4:2:0 -quality 90 "jpg:$d" 2>/dev/null && return 0
  fi
  if command -v python3 >/dev/null && python3 -c 'import PIL' 2>/dev/null; then
    python3 - "$o" "$d" "$ANCHO_FONDO" "$ALTO_FONDO" "$f" <<'PY' 2>/dev/null && return 0
import sys
from PIL import Image, ImageOps, ImageEnhance
o, d, w, h, f = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
im = ImageOps.exif_transpose(Image.open(o)).convert("RGB")
im = ImageOps.fit(im, (w, h), Image.LANCZOS)
im = ImageEnhance.Brightness(im).enhance(f / 100)
im.save(d, "JPEG", quality=90, progressive=False, optimize=True)
PY
  fi
  if command -v ffmpeg >/dev/null; then
    local m; m="$(awk -v f="$f" 'BEGIN { printf "%.2f", f / 100 }')"
    ffmpeg -loglevel error -y -i "$o" -frames:v 1 -vf \
      "scale=$ANCHO_FONDO:$ALTO_FONDO:force_original_aspect_ratio=increase,crop=$ANCHO_FONDO:$ALTO_FONDO,colorchannelmixer=rr=$m:gg=$m:bb=$m,format=yuvj420p" \
      -q:v 3 -f mjpeg "$d" && return 0
  fi
  return 1
}

fondo_valido() {  # archivo → 0 si GRUB puede leerlo
  local t
  t="$(file -b "$1" 2>/dev/null)"
  case $t in
    *JPEG*baseline*) return 0 ;;
    *JPEG*) [[ $t != *progressive* ]] && return 0 ;;
  esac
  return 1
}

preparar_fondo() {
  [[ -z $FONDO_ORIGEN ]] && return 0
  [[ -f $FONDO_ORIGEN && -r $FONDO_ORIGEN ]] || morir "No encuentro la imagen: $FONDO_ORIGEN"
  case "$(file -b --mime-type "$FONDO_ORIGEN" 2>/dev/null)" in
    image/*) ;;
    *) morir "El archivo no parece una imagen: $FONDO_ORIGEN" ;;
  esac
  titulo "Preparando tu imagen de fondo"
  if ! convertir_fondo "$FONDO_ORIGEN" "$TMP/fondo.jpg"; then
    fallo "No hay ninguna herramienta para convertir imágenes (ImageMagick, Pillow o ffmpeg)."
    if confirmar "¿Instalo Pillow (python3-pil, unos 3 MB) para poder hacerlo?"; then
      apt-get install -y python3-pil >/dev/null || morir "No se pudo instalar python3-pil. No se cambió nada."
      convertir_fondo "$FONDO_ORIGEN" "$TMP/fondo.jpg" || morir "No se pudo convertir la imagen. No se cambió nada."
    else
      morir "Sin la imagen convertida no sigo. No se cambió nada."
    fi
  fi
  fondo_valido "$TMP/fondo.jpg" || morir "La imagen convertida no es compatible con GRUB. No se cambió nada."
  FONDO_LISTO="$TMP/fondo.jpg"
  ok "Imagen lista: ${ANCHO_FONDO}×${ALTO_FONDO}, oscurecida un ${OSCURECER} % para que el texto se lea."
}

fondo_a_usar() {  # → ruta de la imagen que llevará el tema (vacío = fondo liso)
  if [[ -n $FONDO_LISTO ]]; then printf '%s' "$FONDO_LISTO"
  elif (( ! SIN_FONDO )) && [[ -f $FONDO_GUARDADO ]]; then printf '%s' "$FONDO_GUARDADO"
  fi
}

entradas_visibles() {  # cuántas entradas tendrá el menú tras ocultar las que sobran
  local tipo id clases tit n=0
  while IFS=$'\037' read -r tipo id clases tit; do
    es_oculta "$tipo" "$id" "$clases" || n=$((n + 1))
  done < <(entradas "$GRUB_CFG")
  printf '%s' "$n"
}

# Prepara el tema completo en una carpeta de /boot/grub (mismo disco que el destino,
# para que grub-mkconfig lo vea igual que el definitivo).
preparar_tema() {
  local fondo
  STAGE="$(mktemp -d "/boot/grub/.$APP.XXXXXX")"
  cp -r "$TEMA_ORIGEN/." "$STAGE/"
  if [[ "$(estilo_iconos)" == color ]]; then
    cp "$STAGE/icons-color/"*.png "$STAGE/icons/"
  fi
  rm -rf "$STAGE/icons-color"
  fondo="$(fondo_a_usar)"
  if [[ -n $fondo ]]; then
    cp "$fondo" "$STAGE/fondo.jpg"
    # La imagen se ve a brillo completo; para que el texto se lea se pone un panel
    # translúcido detrás de la lista, del alto justo para las entradas (y una de más
    # por si aparece otro sistema), y textos más claros.
    local n alto
    n="$(entradas_visibles)"; n=$(( n + 1 )); (( n < 3 )) && n=3; (( n > 8 )) && n=8
    alto=$(( n * 58 + 36 ))
    sed -i -e "s/^  height = 40%/  height = $alto\n  menu_pixmap_style = \"panel_*.png\"/" \
      -e 's/^  left = 30%/  left = 29%/' -e 's/^  width = 40%/  width = 42%/' \
      -e 's/"#a3a8b1"/"#c3c8d0"/' -e 's/"#7d828c"/"#e6e8ec"/' -e 's/"#5d626c"/"#c3c8d0"/' \
      "$STAGE/theme.txt"
    {
      printf '\n# Imagen de fondo elegida con --fondo\n'
      printf 'desktop-image: "fondo.jpg"\n'
      printf 'desktop-image-scale-method: "crop"\n'
    } >>"$STAGE/theme.txt"
  else
    rm -f "$STAGE"/panel_*.png
  fi
  find "$STAGE" -type d -exec chmod 0755 {} + -o -type f -exec chmod 0644 {} +
}

# Sustituye el tema instalado por el preparado. Guarda el anterior por si hay que volver.
instalar_tema() {
  rm -rf "$TEMA_DESTINO.anterior"
  [[ -d $TEMA_DESTINO ]] && cp -a "$TEMA_DESTINO" "$TEMA_DESTINO.anterior"
  rm -rf "$TEMA_DESTINO"
  mv "$STAGE" "$TEMA_DESTINO"
  STAGE=""; DESTINO_CREADO=0
}

deshacer_tema() {
  rm -rf "$TEMA_DESTINO"
  [[ -d "$TEMA_DESTINO.anterior" ]] && mv "$TEMA_DESTINO.anterior" "$TEMA_DESTINO"
  return 0
}

# --- Preferencias (estilo de iconos) ------------------------------------------
preferencia() {  # clave → valor guardado
  [[ -f $PREFERENCIAS ]] && sed -n "s/^$1=//p" "$PREFERENCIAS" | tail -n1
  return 0
}

estilo_iconos() {
  local e="${ICONOS:-$(preferencia iconos)}"
  [[ $e == color ]] && printf 'color' || printf 'gris'
}

guardar_preferencias() {
  printf 'iconos=%s\n' "$(estilo_iconos)" >"$PREFERENCIAS.nuevo"
  mv -f "$PREFERENCIAS.nuevo" "$PREFERENCIAS"
}

guardar_fondo() {
  if [[ -n $FONDO_LISTO ]]; then cp "$FONDO_LISTO" "$FONDO_GUARDADO"
  elif (( SIN_FONDO )); then rm -f "$FONDO_GUARDADO"
  fi
  rm -rf "$TEMA_DESTINO.anterior"
}

# --- Acciones ---------------------------------------------------------------
accion_aplicar() {  # solo_ver(0|1)
  local solo_ver=$1
  titulo "Menú actual"
  mostrar_menu "$GRUB_CFG"

  preparar_fondo
  planear_predeterminada
  planear_generadores
  preparar_tema

  titulo "Generando el menú nuevo en un entorno aislado"
  preparar_copias aplicar
  if ! generar_aislado "$TMP/grub.cfg.prueba"; then
    morir "No se cambió nada."
  fi

  titulo "Comprobaciones de seguridad"
  if ! validar "$TMP/grub.cfg.prueba" aplicar; then
    morir "El menú nuevo no es seguro. No se cambió nada en tu sistema."
  fi

  titulo "Así quedará tu menú"
  mostrar_menu "$TMP/grub.cfg.prueba"

  if (( solo_ver )); then
    cp "$TMP/grub.cfg.prueba" "$RESPALDOS/vista-previa.grub.cfg"
    titulo "Vista previa terminada: no se cambió nada"
    info "El menú generado quedó en $RESPALDOS/vista-previa.grub.cfg"
    return 0
  fi

  printf '\n'
  if ! confirmar "¿Instalar este menú?"; then
    info "Cancelado. No se cambió nada."
    return 0
  fi

  titulo "Aplicando"
  esperar_paquetes
  respaldar
  instalar_tema
  cambiar_sistema
  ok "Configuración actualizada (sin borrar ningún archivo de GRUB)."

  # Se vuelve a generar ya con la configuración real, exactamente como lo hará
  # update-grub en el futuro, y se valida otra vez antes de instalar.
  if ! grub-mkconfig -o "$TMP/grub.cfg.final" >"$TMP/mkconfig.log" 2>&1 \
     || ! validar "$TMP/grub.cfg.final" aplicar >/dev/null; then
    fallo "La generación final falló; deshago los cambios."
    deshacer_sistema
    deshacer_tema
    rm -f "$ESTADO"
    morir "Tu menú no se tocó. Respaldo en $RESPALDO_ACTUAL"
  fi
  cp "$TMP/grub.cfg.final" "$RESPALDO_ACTUAL/grub.cfg.instalado"
  instalar_cfg "$TMP/grub.cfg.final"
  guardar_fondo
  guardar_preferencias

  titulo "Listo"
  info "Reinicia para ver el nuevo menú. Si algo no te gusta: sudo bash $0 --restaurar"
  info "Si GRUB se actualiza y vuelven a aparecer opciones, ejecuta otra vez --aplicar."
}

accion_restaurar() {
  if [[ ! -f $ESTADO && ! -e $DROPIN && -z "$(envoltorios_creados)" ]]; then
    info "GRUB-MINIMO no está aplicado; no hay nada que restaurar."
    return 0
  fi
  titulo "Menú actual"
  mostrar_menu "$GRUB_CFG"

  titulo "Generando el menú original en un entorno aislado"
  preparar_copias restaurar
  generar_aislado "$TMP/grub.cfg.prueba" || morir "No se cambió nada."

  titulo "Comprobaciones de seguridad"
  validar "$TMP/grub.cfg.prueba" restaurar || morir "El menú restaurado no es seguro. No se cambió nada."

  titulo "Así quedará tu menú"
  mostrar_menu "$TMP/grub.cfg.prueba"
  printf '\n'
  confirmar "¿Volver a este menú?" || { info "Cancelado. No se cambió nada."; return 0; }

  titulo "Restaurando"
  esperar_paquetes
  respaldar
  deshacer_sistema
  if ! grub-mkconfig -o "$TMP/grub.cfg.final" >"$TMP/mkconfig.log" 2>&1 \
     || ! validar "$TMP/grub.cfg.final" restaurar >/dev/null; then
    fallo "La generación final falló. Tu menú actual sigue instalado."
    fallo "Detalle en $TMP/mkconfig.log; respaldo en $RESPALDO_ACTUAL"
    trap - EXIT
    exit 1
  fi
  instalar_cfg "$TMP/grub.cfg.final"
  rm -rf "$TEMA_DESTINO"
  mv -f "$ESTADO" "$RESPALDO_ACTUAL/estado-anterior"
  titulo "Listo: tu menú volvió a como estaba"
}

accion_estado() {
  titulo "GRUB-MINIMO $VERSION"
  if [[ -f $DROPIN ]]; then ok "Aplicado."; else info "No aplicado."; fi
  if [[ -f $TEMA_DESTINO/fondo.jpg ]]; then ok "Con imagen de fondo."; else info "Fondo liso."; fi
  info "Iconos: $(estilo_iconos)"
  titulo "Imágenes en $DIR_IMAGENES"
  local img d n=0
  while IFS= read -r img; do info "$(basename "$img")"; n=$((n + 1)); done < <(imagenes_disponibles)
  (( n )) || info "Ninguna. Copia ahí las imágenes que quieras usar de fondo."
  titulo "Menú instalado ahora"
  mostrar_menu "$GRUB_CFG"
  titulo "Respaldos"
  n=0
  for d in "$RESPALDOS"/20*/; do info "$(basename "$d")"; n=$((n + 1)); done
  (( n )) || info "Ninguno todavía."
}

ayuda() { sed -n '3,28p' "$0" | sed 's/^# \{0,1\}//'; }

imagenes_disponibles() {  # imágenes de la carpeta Imagenes/, ordenadas por nombre
  [[ -d $DIR_IMAGENES ]] || return 0
  find "$DIR_IMAGENES" -maxdepth 1 -type f \
    \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \
       -o -iname '*.bmp' -o -iname '*.gif' -o -iname '*.tif' -o -iname '*.tiff' \) \
    | LC_ALL=C sort
}

resolver_imagen() {  # nombre o ruta → ruta absoluta (busca también en Imagenes/)
  if [[ -f $1 ]]; then readlink -f -- "$1"
  elif [[ -f "$DIR_IMAGENES/$1" ]]; then printf '%s' "$DIR_IMAGENES/$1"
  else printf '%s' "$1"
  fi
}

pedir_fondo() {
  local r lista=() img i=1 tam
  mapfile -t lista < <(imagenes_disponibles)
  titulo "Elige la imagen de fondo"
  if (( ${#lista[@]} )); then
    info "Imágenes en $DIR_IMAGENES:"
    for img in "${lista[@]}"; do
      tam="$(file -b "$img" 2>/dev/null | grep -oE '[0-9]+ ?x ?[0-9]+' | head -n1 | tr -d ' ')"
      printf '    %s%2d)%s %s %s%s%s\n' "$B" "$i" "$R" "$(basename "$img")" "$GRIS" "$tam" "$R"
      i=$((i + 1))
    done
    printf '    %s 0)%s Otra imagen (escribir la ruta)\n' "$B" "$R"
    read -r -p "  Elige [0-${#lista[@]}]: " r || exit 0
    if [[ $r =~ ^[0-9]+$ ]] && (( r >= 1 && r <= ${#lista[@]} )); then
      FONDO_ORIGEN="${lista[r-1]}"
      return 0
    fi
    [[ $r == 0 ]] || morir "Opción no válida."
  else
    info "La carpeta $DIR_IMAGENES está vacía."
    info "Copia ahí tus imágenes y aparecerán en esta lista. O escribe la ruta de una imagen:"
  fi
  info "Arrastra aquí la imagen o escribe su ruta y pulsa Enter."
  read -r -p "  Imagen: " r || exit 0
  r="${r#"${r%%[![:space:]]*}"}"; r="${r%"${r##*[![:space:]]}"}"   # espacios
  r="${r#\'}"; r="${r%\'}"; r="${r#\"}"; r="${r%\"}"; r="${r#file://}"           # comillas y file://
  [[ $r == \~/* ]] && r="$(getent passwd "${SUDO_USER:-root}" | cut -d: -f6)/${r#\~/}"
  [[ -n $r ]] || morir "No indicaste ninguna imagen."
  FONDO_ORIGEN="$(resolver_imagen "$r")"
}

pedir_iconos() {
  local r
  titulo "Estilo de los iconos"
  info "1) Gris claro (minimalista)"
  info "2) A color (el color de cada sistema: Windows, Kubuntu, Ubuntu…)"
  read -r -p "  Elige [1-2] (ahora: $(estilo_iconos)): " r || exit 0
  case $r in
    1) ICONOS=gris ;;
    2) ICONOS=color ;;
    *) morir "Opción no válida." ;;
  esac
}

menu_principal() {
  titulo "GRUB-MINIMO — menú de arranque minimalista"
  info "1) Vista previa (no cambia nada)"
  info "2) Aplicar"
  info "3) Elegir imagen de fondo (de la carpeta Imagenes) y aplicar"
  info "4) Quitar la imagen de fondo y aplicar"
  info "5) Elegir iconos grises o a color y aplicar"
  info "6) Restaurar el menú de antes"
  info "7) Ver estado"
  info "8) Salir"
  local r; read -r -p "  Elige [1-8]: " r || exit 0
  case $r in
    1) accion_aplicar 1 ;;
    2) accion_aplicar 0 ;;
    3) pedir_fondo; accion_aplicar 0 ;;
    4) SIN_FONDO=1; accion_aplicar 0 ;;
    5) pedir_iconos; accion_aplicar 0 ;;
    6) accion_restaurar ;;
    7) accion_estado ;;
    *) exit 0 ;;
  esac
}

main() {
  local accion="" a args=("$@")
  while (( $# )); do
    a=$1; shift
    case $a in
      --vista-previa|--aplicar|--restaurar|--estado) accion=$a ;;
      --fondo) [[ $# -gt 0 ]] || morir "Falta la ruta de la imagen después de --fondo."
               FONDO_ORIGEN="$(resolver_imagen "$1")"; shift ;;
      --fondo=*) FONDO_ORIGEN="$(resolver_imagen "${a#--fondo=}")" ;;
      --iconos|--iconos=*)
        if [[ $a == --iconos ]]; then a="${1-}"; shift || true; else a="${a#--iconos=}"; fi
        case $a in gris|color) ICONOS=$a ;; *) morir "--iconos necesita «gris» o «color»." ;; esac ;;
      --sin-fondo) SIN_FONDO=1 ;;
      --oscurecer) [[ ${1-} =~ ^[0-9]+$ ]] && (( $1 <= 90 )) || morir "--oscurecer necesita un número de 0 a 90."
                   OSCURECER=$1; shift ;;
      --mantener-uefi) OCULTAR_UEFI=0 ;;
      --si) SI=1 ;;
      -h|--ayuda|--help) ayuda; exit 0 ;;
      *) morir "Opción desconocida: $a (usa --ayuda)" ;;
    esac
  done
  [[ -n $FONDO_ORIGEN ]] && (( SIN_FONDO )) && morir "Usa --fondo o --sin-fondo, no los dos."
  requisitos "${args[@]}"
  case $accion in
    --vista-previa) accion_aplicar 1 ;;
    --aplicar)      accion_aplicar 0 ;;
    --restaurar)    accion_restaurar ;;
    --estado)       accion_estado ;;
    "")             menu_principal ;;
  esac
}

main "$@"
