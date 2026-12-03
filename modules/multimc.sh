# multimc: installer MultiMC i ~/MULTIMC_NEW_DIR hvis den mangler, og oppdater den når MULTIMC_URL endres.
# Setter den opp så oppstartsveiviseren ikke vises: språk (MULTIMC_LANGUAGE, med oversettelsen lastet ned på
# forhånd), Java (MULTIMC_JAVA), vertsnavn, minne (MULTIMC_MEMORY_MB, eller ut fra RAM hvis tom), ingen analytics
# og ingen automatisk oppdatering.

root_part() {
  # Qt5-bibliotekene MultiMC trenger
  apt_install libqt5core5a libqt5gui5 libqt5network5 libqt5widgets5
}

# Før innloggingsskjermen, uten nett: innstillingene er på plass før eleven rekker å starte MultiMC
early_user_part() {
  configure_multimc
}

user_part() {
  update_multimc
  install_translation
  configure_multimc
}

memory_mb() {
  local mb=${MULTIMC_MEMORY_MB:-} total
  if [ -z "$mb" ]; then
    # En tredel av RAM, mellom 2 og 4 GB, rundet ned til 512 MB
    total=$(awk '/MemTotal/ {print int($2/1024)}' /proc/meminfo)
    mb=$(( total / 3 / 512 * 512 )); [ "$mb" -lt 2048 ] && mb=2048; [ "$mb" -gt 4096 ] && mb=4096
  fi
  echo "$mb"
}

# MultiMC viser veiviseren når Language er tom, LastHostname ikke er maskinens navn, JavaPath ikke finnes,
# eller Analytics er på og ikke bekreftet (Application::createSetupWizard i MultiMC).
configure_multimc() {
  local d mb jp settings
  if pgrep -u "$(id -u)" -x MultiMC >/dev/null 2>&1; then return 0; fi   # MultiMC skriver filen når den lukkes
  mb=$(memory_mb)
  jp=$(java_path "$MULTIMC_JAVA")
  settings=("Language=${MULTIMC_LANGUAGE:-en_US}" "LastHostname=$(hostname)" "Analytics=false" "AutoUpdate=false"
            "MaxMemAlloc=$mb" "MinMemAlloc=512")
  if [ -n "$jp" ]; then settings+=("JavaPath=$jp"); else log "Java $MULTIMC_JAVA er ikke installert, MultiMC vil spørre etter Java."; fi
  while IFS= read -r d; do
    if [ -n "$(ini_set "$d/multimc.cfg" "${settings[@]}")" ]; then
      log "MultiMC i $d: språk ${MULTIMC_LANGUAGE:-en_US}, Java $MULTIMC_JAVA, $mb MB minne."
    fi
  done < <(multimc_dirs)
  return 0
}

# Uten oversettelsen i translations/ starter MultiMC på engelsk første gang, selv med Language satt
install_translation() {
  local lang=${MULTIMC_LANGUAGE:-en_US} base="https://files.multimc.org/translations" d info file sha
  [ "$lang" != en_US ] || return 0
  if ! curl -fsSL -A "$UA" "$base/index_v2.json" -o "$KK_TMP/mmc-translations.json"; then
    log "Fikk ikke hentet MultiMC-oversettelsene, prøver neste gang."; return 0
  fi
  info=$(python3 -I - "$KK_TMP/mmc-translations.json" "$lang" <<'PY'
import json, sys
lang = json.load(open(sys.argv[1]))["languages"].get(sys.argv[2])
if lang:
    print(lang["file"], lang["sha1"])
PY
)
  if [ -z "$info" ]; then log "MultiMC har ikke språket $lang."; return 0; fi
  read -r file sha <<< "$info"
  while IFS= read -r d; do
    if [ "$(sha1sum "$d/translations/mmc_$lang.qm" 2>/dev/null | cut -d' ' -f1)" = "$sha" ]; then continue; fi
    if [ ! -f "$KK_TMP/mmc_$lang.qm" ]; then
      curl -fsSL -A "$UA" "$base/$file" -o "$KK_TMP/mmc_$lang.qm"
      if [ "$(sha1sum "$KK_TMP/mmc_$lang.qm" | cut -d' ' -f1)" != "$sha" ]; then
        log "Sjekksum feilet for MultiMC-oversettelsen $lang, hopper over."; rm -f "$KK_TMP/mmc_$lang.qm"; return 0
      fi
    fi
    mkdir -p "$d/translations"
    cp "$KK_TMP/mmc-translations.json" "$d/translations/index_v2.json"
    cp "$KK_TMP/mmc_$lang.qm" "$d/translations/mmc_$lang.qm"
    log "MultiMC i $d: lastet ned oversettelsen $lang."
  done < <(multimc_dirs)
  return 0
}

update_multimc() {
  local dirs etag old d etag_file="$HOME/.local/state/kodeklubb/multimc.etag"
  mkdir -p "$(dirname "$etag_file")"
  dirs=$(multimc_dirs)
  if [ -z "$dirs" ]; then
    dirs="$HOME/$MULTIMC_NEW_DIR"
    log "MultiMC ikke funnet, installerer i $dirs."
    # instances/ gjør at multimc_dirs finner den, også før MultiMC har vært startet
    mkdir -p "$dirs/instances"
    rm -f "$etag_file"
  fi
  etag=$(curl -fsSIL -A "$UA" "$MULTIMC_URL" | tr -d '\r' | awk -F': ' 'tolower($1)=="etag"{print $2}' | tail -n1)
  old=$(cat "$etag_file" 2>/dev/null || true)
  if [ -n "$etag" ] && [ "$etag" = "$old" ]; then
    log "MultiMC er oppdatert."
    return 0
  fi
  if pgrep -u "$(id -u)" -x MultiMC >/dev/null 2>&1; then
    log "MultiMC kjører, oppdaterer neste gang."
    return 0
  fi
  curl -fsSL -A "$UA" "$MULTIMC_URL" -o "$KK_TMP/mmc.tar.gz"
  while IFS= read -r d; do
    # Pakkes ut over den gamle; instances, innstillinger og kontoer blir liggende
    tar -xzf "$KK_TMP/mmc.tar.gz" -C "$d" --strip-components=1
    log "MultiMC oppdatert i $d."
  done <<< "$dirs"
  echo "$etag" > "$etag_file"
  desktop_entry "$(head -n1 <<< "$dirs")"
}

desktop_entry() {  # lager en snarvei bare hvis det ikke finnes en MultiMC-snarvei fra før
  local f="$HOME/.local/share/applications/multimc.desktop"
  if grep -qil '^Exec=.*multimc' "$HOME/.local/share/applications/"*.desktop /usr/share/applications/*.desktop 2>/dev/null; then
    return 0
  fi
  mkdir -p "$(dirname "$f")"
  cat > "$f" <<EOF
[Desktop Entry]
Type=Application
Name=MultiMC
Comment=Minecraft-launcher
Exec=$1/MultiMC
Icon=applications-games
Categories=Game;
Terminal=false
EOF
}
