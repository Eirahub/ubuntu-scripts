# halisoncode: siste Halison Code-mod fra GitHub (og Fabric API fra Modrinth) i MultiMC-instansene.
# Får moden: instanser som har halisoncode-*.jar eller codeling-*.jar fra før,
# og instanser med HALISON_INSTANCE_MATCH i navnet. Instansen må ha Fabric eller NeoForge.
# Lager også "Halison Code <mc>" for den nyeste Minecraft-versjonen i siste release (HALISON_NEW_INSTANCE_LOADER).

# Minecraft-versjon -> jar-target. Holdes i takt med scripts/setup-multimc.ps1 i mod-repoet.
target_for() {
  case "$1" in
    1.21|1.21.1)          echo 1.21.1 ;;
    1.21.2|1.21.3)        echo 1.21.3 ;;
    1.21.4)               echo 1.21.4 ;;
    1.21.5)               echo 1.21.5 ;;
    1.21.6|1.21.7|1.21.8) echo 1.21.8 ;;
    1.21.9|1.21.10)       echo 1.21.10 ;;
    1.21.11)              echo 1.21.11 ;;
    26.1|26.1.1|26.1.2)   echo 26.1.2 ;;
    *)                    echo "$1" ;;
  esac
}

load_releases() {
  [ -f "$KK_TMP/releases.json" ] && return 0
  curl -fsSL -A "$UA" "https://api.github.com/repos/$HALISON_REPO/releases?per_page=10" -o "$KK_TMP/releases.json"
}

# pick_release <loader> <target> -> "<tag> <jar-url> <sums-url>" eller "- - -"
pick_release() {
  python3 -I - "$KK_TMP/releases.json" "$1" "$2" "$HALISON_PRERELEASE" <<'PY'
import json, re, sys
releases, loader, target, pre = json.load(open(sys.argv[1])), sys.argv[2], sys.argv[3], sys.argv[4] == "1"
pat = re.compile(rf"^halisoncode-{re.escape(loader)}-{re.escape(target)}-[^-]+\.jar$")
for r in releases:
    if r.get("draft") or (r.get("prerelease") and not pre):
        continue
    jar = next((a for a in r["assets"] if pat.match(a["name"])), None)
    if jar:
        sums = next((a for a in r["assets"] if a["name"] == "SHA256SUMS"), None)
        print(r["tag_name"], jar["browser_download_url"], sums["browser_download_url"] if sums else "-")
        break
else:
    print("- - -")
PY
}

update_mod() {  # <mods-mappe> <loader> <mc-versjon> <navn>
  local dir=$1 loader=$2 mc=$3 name=$4 tag url sums jar want
  read -r tag url sums < <(pick_release "$loader" "$(target_for "$mc")")
  if [ "$tag" = "-" ]; then log "$name: ingen Halison Code-jar for $loader $mc."; return 0; fi
  jar=$(basename "$url")
  if [ -f "$dir/$jar" ]; then log "$name: Halison Code $tag er på plass."; return 0; fi
  if [ ! -f "$KK_TMP/$jar" ]; then
    curl -fsSL -A "$UA" "$url" -o "$KK_TMP/$jar"
    if [ "$sums" != "-" ]; then
      [ -f "$KK_TMP/SHA256SUMS.$tag" ] || curl -fsSL -A "$UA" "$sums" -o "$KK_TMP/SHA256SUMS.$tag"
      want=$(grep -E "[ *]$jar\$" "$KK_TMP/SHA256SUMS.$tag" | cut -d' ' -f1 || true)
      if [ "$(sha256sum "$KK_TMP/$jar" | cut -d' ' -f1)" != "$want" ]; then
        log "$name: sjekksum feilet for $jar, hopper over."; rm -f "$KK_TMP/$jar"; return 0
      fi
    fi
  fi
  find "$dir" -maxdepth 1 -type f \( -name 'halisoncode-*.jar' -o -name 'codeling-*.jar' \) -delete
  cp "$KK_TMP/$jar" "$dir/"
  log "$name: installerte $jar ($tag)."
}

update_fabric_api() {  # <mods-mappe> <mc-versjon> <navn>
  local dir=$1 mc=$2 name=$3 fname furl fsha cache="$KK_TMP/fapi-$2.json"
  if [ ! -f "$cache" ]; then
    if ! curl -fsSL -A "$UA" -G "https://api.modrinth.com/v2/project/fabric-api/version" \
         --data-urlencode 'loaders=["fabric"]' --data-urlencode "game_versions=[\"$mc\"]" -o "$cache"; then
      log "$name: fikk ikke kontakt med Modrinth, hopper over Fabric API."; rm -f "$cache"; return 0
    fi
  fi
  read -r fname furl fsha < <(python3 -I - "$cache" <<'PY'
import json, sys
v = json.load(open(sys.argv[1]))
if not v:
    print("- - -")
else:
    f = next((f for f in v[0]["files"] if f["primary"]), v[0]["files"][0])
    print(f["filename"], f["url"], f["hashes"]["sha512"])
PY
)
  if [ "$fname" = "-" ]; then log "$name: ingen Fabric API for $mc."; return 0; fi
  [ -f "$dir/$fname" ] && return 0
  if [ ! -f "$KK_TMP/$fname" ]; then
    curl -fsSL -A "$UA" "$furl" -o "$KK_TMP/$fname"
    if [ "$(sha512sum "$KK_TMP/$fname" | cut -d' ' -f1)" != "$fsha" ]; then
      log "$name: sjekksum feilet for $fname, hopper over."; rm -f "$KK_TMP/$fname"; return 0
    fi
  fi
  find "$dir" -maxdepth 1 -type f -name 'fabric-api-*.jar' -delete
  cp "$KK_TMP/$fname" "$dir/"
  log "$name: installerte $fname."
}

# newest_target <loader> -> Minecraft-versjonen til den nyeste jar-en for <loader> i siste release, eller tomt
newest_target() {
  python3 -I - "$KK_TMP/releases.json" "$1" "$HALISON_PRERELEASE" <<'PY'
import json, re, sys
releases, loader, pre = json.load(open(sys.argv[1])), sys.argv[2], sys.argv[3] == "1"
pat = re.compile(rf"^halisoncode-{re.escape(loader)}-([0-9.]+)-[^-]+\.jar$")
for r in releases:
    if r.get("draft") or (r.get("prerelease") and not pre):
        continue
    targets = [m.group(1) for a in r["assets"] if (m := pat.match(a["name"]))]
    if targets:
        print(max(targets, key=lambda v: [int(x) for x in v.split(".")]))
        break
PY
}

# pack_json <loader> <mc>: mmc-pack.json med loader-versjonen MultiMC kjenner for <mc>, eller tomt
pack_json() {
  python3 -I - "$1" "$2" "$UA" <<'PY'
import json, sys, urllib.request
loader, mc, ua = sys.argv[1:4]
def index(uid):
    req = urllib.request.Request(f"https://meta.multimc.org/v1/{uid}/index.json", headers={"User-Agent": ua})
    return json.load(urllib.request.urlopen(req, timeout=30))["versions"]
def for_mc(v):
    return any(r.get("uid") == "net.minecraft" and r.get("equals") == mc for r in v.get("requires", []))
comps = [{"uid": "net.minecraft", "version": mc, "important": True}]
if loader == "neoforge":
    vs = [v["version"] for v in index("net.neoforged") if for_mc(v)]   # nyeste først
    pick = next((v for v in vs if "-" not in v), vs[0] if vs else None)
    if not pick:
        sys.exit()
    comps.append({"uid": "net.neoforged", "version": pick})
else:
    if any(v["version"] == mc for v in index("net.fabricmc.intermediary")):
        comps.append({"uid": "net.fabricmc.intermediary", "version": mc, "dependencyOnly": True})
    comps.append({"uid": "net.fabricmc.fabric-loader", "version": index("net.fabricmc.fabric-loader")[0]["version"]})
print(json.dumps({"formatVersion": 1, "components": comps}, indent=4))
PY
}

# Lager "Halison Code <mc>" for den nyeste Minecraft-versjonen i siste release, hvis ingen Halison-instans har den.
# Mod-jar-en legges inn av løkka i user_part, Java av instance-java.
new_instance() {
  local loader=$HALISON_NEW_INSTANCE_LOADER mc root inst name l v dir pack tmp
  [ -n "$loader" ] || return 0
  root=$(multimc_dirs | head -n1)
  [ -n "$root" ] || { log "Fant ikke MultiMC, lager ingen instans."; return 0; }
  mc=$(newest_target "$loader")
  [ -n "$mc" ] || { log "Ingen $loader-jar i siste release, lager ingen instans."; return 0; }
  while IFS= read -r inst; do
    name=$(basename "$inst")
    read -r l v < <(instance_info "$inst")
    if [ "$l $v" = "$loader $mc" ] && { [[ "$name" == *"$HALISON_INSTANCE_MATCH"* ]] ||
       [ -n "$(find "$(instance_mods_dir "$inst")" -maxdepth 1 -name 'halisoncode-*.jar' 2>/dev/null | head -n1)" ]; }; then
      return 0
    fi
  done < <(multimc_instances)
  if ! pack=$(pack_json "$loader" "$mc") || [ -z "$pack" ]; then
    log "MultiMC kjenner ikke $loader for Minecraft $mc ennå, prøver neste gang."; return 0
  fi
  name="Halison Code $mc"
  dir="$root/instances/$name"
  if [ -e "$dir" ]; then log "$name finnes fra før med en annen loader, lager ingen ny."; return 0; fi
  # Lages ferdig ved siden av (med moden) og flyttes inn til slutt: en åpen MultiMC leser instances/ på nytt
  # når mappa endres, og skal ikke se en halvferdig instans
  tmp=$(mktemp -d "$root/.halison-ny.XXXXXX")
  mkdir -p "$tmp/.minecraft/mods"
  printf '%s\n' "$pack" > "$tmp/mmc-pack.json"
  printf '%s\n' "InstanceType=OneSix" "name=$name" "iconKey=default" > "$tmp/instance.cfg"
  update_mod "$tmp/.minecraft/mods" "$loader" "$mc" "$name"
  if [ "$loader" = fabric ] && [ "$HALISON_FABRIC_API" = 1 ]; then update_fabric_api "$tmp/.minecraft/mods" "$mc" "$name"; fi
  chmod 755 "$tmp"
  mv "$tmp" "$dir"
  log "Laget instansen $name ($loader)."
}

user_part() {
  local inst name mods has loader mc
  if [ -n "$HALISON_NEW_INSTANCE_LOADER" ]; then
    if load_releases; then new_instance; else log "Fikk ikke kontakt med GitHub, lager ingen instans."; fi
  fi
  while IFS= read -r inst; do
    name=$(basename "$inst")
    mods=$(instance_mods_dir "$inst")
    has=$(find "$mods" -maxdepth 1 -type f \( -name 'halisoncode-*.jar' -o -name 'codeling-*.jar' \) 2>/dev/null | head -n1)
    if [ -z "$has" ] && { [ -z "$HALISON_INSTANCE_MATCH" ] || [[ "$name" != *"$HALISON_INSTANCE_MATCH"* ]]; }; then
      continue
    fi
    read -r loader mc < <(instance_info "$inst")
    if [ "$loader" = "-" ] || [ "$mc" = "-" ]; then
      log "$name: har ikke Fabric eller NeoForge, kan ikke legge inn Halison Code."; continue
    fi
    if ! load_releases; then log "Fikk ikke kontakt med GitHub, hopper over."; return 0; fi
    mkdir -p "$mods"
    update_mod "$mods" "$loader" "$mc" "$name"
    if [ "$loader" = fabric ] && [ "$HALISON_FABRIC_API" = 1 ]; then update_fabric_api "$mods" "$mc" "$name"; fi
  done < <(multimc_instances)
}
