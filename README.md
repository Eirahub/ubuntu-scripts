# ubuntu-scripts

Holder kurslaptopene (Zorin OS / Ubuntu) oppdatert og i standardoppsett, uten håndarbeid.
Kjører ved oppstart og hver 6. time, henter først siste versjon av dette repoet og kjører så modulene.
En liten del (nøkkelringen) kjøres i tillegg før innloggingsskjermen, uten nett.

## Installer på en laptop (én gang)

1. Logg inn med en bruker som kan bruke `sudo`, og åpne terminalen med **Ctrl+Alt+T**.
2. Lim inn denne kommandoen og skriv passordet:

   ```bash
   wget -qO- https://raw.githubusercontent.com/Eirahub/ubuntu-scripts/main/install.sh | sudo ELEV_PASSWORD='...' WIFI_PASSWORD='...' RUSTDESK_PASSWORD='...' TAILSCALE_AUTHKEY='...' bash
   ```

   Passordene og Tailscale-nøkkelen står i `.env` på admin-PC-en (ikke i repoet). De lagres bare på laptopen, i
   `/etc/ubuntu-scripts/config.local.sh`, som bare root kan lese. Kjør kommandoen på nytt for å endre dem.

   (`wget` fordi `curl` ikke alltid er installert på Zorin. Installasjonen legger selv inn det den trenger.)
3. Vent til loggen vises. Første kjøring tar 5–10 minutter (Java, VS Code, Brave, MultiMC).
4. **Start maskinen på nytt**, så nøkkelringen blir ordnet før innloggingsskjermen.

Gjør det først på én laptop og sjekk `cat /var/log/ubuntu-scripts.log` før du tar resten.

MultiMC som allerede er installert blir funnet uansett hvor i hjemmemappa den ligger, og instanser
som har moden får alltid siste versjon. Ingenting må gjøres for hånd.

Etter det er alt styrt herfra: endringer som pushes til `main` når laptopene ved neste kjøring.

## Moduler

| Modul | Hva den gjør |
|---|---|
| `pakker` | apt-pakkene kursene trenger (`APT_PACKAGES`), og sjekk av port 2220 til Bandit (Hackerskolen) |
| `java` | Eclipse Temurin 17, 21 og 25 fra Adoptiums apt-repo |
| `vscode` | VS Code fra Microsofts apt-repo, fjerner flatpak/snap-versjonen |
| `intellij` | IntelliJ IDEA Community 2025.2.x i `/opt`, fjerner snap-versjonen |
| `brave` | Brave fra apt og standard nettleser. Åpner `BRAVE_URL` ved innlogging (uten "gjenopprett sider"-spørsmål), bokmerkelinje med kurslenker, ingen passordlagring, uten Rewards/Wallet/VPN/AI, SafeSearch |
| `vscode` (bruker) | Utvidelsene i `VSCODE_EXTENSIONS`, ingen telemetri og ingen "stoler du på mappa?"-spørsmål |
| `multimc` | Installerer MultiMC i `~/MultiMC` hvis den mangler og oppdaterer når nedlastingen endres. Setter den opp så oppstartsveiviseren ikke vises: norsk (`MULTIMC_LANGUAGE`), Java `MULTIMC_JAVA`, minnet Minecraft får, ingen analytics og ingen oppdateringsspørsmål |
| `instance-java` | Gir hver MultiMC-instans riktig Java (26.x: 25, 1.20.5 til 1.21.x: 21, 1.17 til 1.20.4: 17) |
| `halisoncode` | Siste [Halison Code](https://github.com/halisonworks/mod-halisoncode) (og Fabric API) i MultiMC-instansene, og en ny instans for den nyeste Minecraft-versjonen i siste release |
| `elevbruker` | Elevbrukeren `bruker`: aldri admin, logges inn automatisk |
| `hackerlab` | Hackerskolen ferdig satt opp: laben i `~/hackerlab` (og `/etc/skel`), Kiosken på `http://www.kiosken.localhost` via Caddy (bare på maskinen selv) og den hemmelige tjenesten, som brukertjenester for elevbrukeren. Kiosken starter på nytt når `kiosk.py` lagres. Slått av: tjenestene og Caddy-oppsettet fjernes |
| `ssh` | SSH-server: bare admin-kontoene, bare med nøklene i `SSH_KEYS`, aldri passord |
| `tailscale` | Tailscale fra den offisielle apt-kilden. Logges inn én gang med `TAILSCALE_AUTHKEY` (og taggene i `TAILSCALE_TAGS`), en innlogget laptop røres ikke |
| `rustdesk` | RustDesk `RUSTDESK_VERSION` med direkte IP-tilgang (port 21118), fast passord fra laptopen og bare fra `RUSTDESK_WHITELIST`. Slår av Wayland i GDM (Xorg) og åpner 21118 i ufw fra Tailscale og `RUSTDESK_LAN_CIDRS` hvis ufw er på |
| `systeminnstillinger` | GNOME-innstillinger fra [files/gnome.ini](files/gnome.ini), låst etter [files/gnome-laast.txt](files/gnome-laast.txt): skjermen slås ikke av, ingen dvale på strøm, ingen låseskjerm, norsk tastatur, ingen oppdateringsvarsler. Tidssone, sikkerhetsoppdateringer i bakgrunnen, bakgrunnsbilde med laptopnavnet |
| `wifi` | Kurs-nettet `WIFI_SSID` lagret for alle brukere, kobler til før innlogging. Passordet hentes fra laptopen, aldri fra repoet |
| `nullstill` | Tilbakestiller elevbrukeren mellom kurs (se under) |
| `keyring` | Nøkkelring uten passord, så det aldri kommer "lås opp nøkkelring"-vinduer |
| `desktop` | Fester MultiMC, Terminal, VS Code og IntelliJ i taskbar, fjerner festede apper som ikke finnes, og midtstiller ikonene |

Halison Code legges i instanser som har moden fra før, eller som har `Halison` i navnet.
Når siste release har en nyere Minecraft-versjon enn instansene, lages `Halison Code <versjon>` med
`HALISON_NEW_INSTANCE_LOADER` (NeoForge). Eldre instanser blir liggende. Lag gjerne flere selv, f.eks. en
Fabric-instans som heter `Halison Code 1.21.11`, så fylles den ved neste kjøring.

## Nullstille elevbrukeren mellom kurs

Elevbrukeren får en ren hjemmemappe: filer, nettleserdata (også Halison-prosjektene), VS Code-data, Minecraft-verdener
og nøkkelring slettes. MultiMC med instanser og Microsoft-innlogging beholdes (`RESET_KEEP`). Det skjer før
innloggingsskjermen, så ingenting er i bruk.

- **Alle laptopene:** øk `RESET_GENERATION` i [config.sh](config.sh) og push. Hver laptop nullstiller ved oppstarten
  etter at den har hentet endringen (oftest to omstarter).
- **Én laptop:** `sudo /opt/ubuntu-scripts/run.sh --nullstill`, og start på nytt.

Hackerskolen: elevene får ikke samme laptop hver gang. Nullstill mellom øktene, så neste elev starter med en ny lab
og ikke ser flaggene til den forrige. Fremgangen følger eleven: `python3 sjekk.py status` viser en fremgangskode,
og `python3 sjekk.py hent KODE` henter flaggene på en annen laptop.

## Elevbruker og admin

Elevene bruker `bruker`, som logges inn automatisk og ikke er admin. Admin-kontoen på hver laptop (f.eks. `pc-01`)
er urørt: logg ut, eller bruk SSH. MultiMC hos `bruker` er klar med Halison-instansen; bare
Microsoft-kontoen må legges inn, én gang. Den overlever nullstilling.

SSH fra admin-PC-en: `ssh pc-01@eira-pc-01.local` (bare med nøkkelen i `SSH_KEYS`).

## Fjernstyring (RustDesk over Tailscale)

Hver laptop logges inn i Tailscale med `TAILSCALE_AUTHKEY` og kjører RustDesk med direkte IP-tilgang.
Fra admin-PC-en (som også må være i Tailscale): skriv laptopens Tailscale-IP (`tailscale ip -4` på laptopen,
eller se admin-konsollet) i RustDesk og bruk passordet `RUSTDESK_PASSWORD` fra `.env`. På kurs-nettet går også
LAN-adressen. Bare adressene i `RUSTDESK_WHITELIST` slipper inn. Etter første installasjon må laptopen startes på nytt
før skjermen kan deles (Xorg i stedet for Wayland).

Slås modulen `rustdesk` av, fjernes brannmurreglene den la til. RustDesk og Tailscale blir stående.

### Sette eller bytte RustDesk-passordet på en laptop

Logg inn som admin, åpne terminalen (**Ctrl+Alt+T**) og lim inn:

```bash
wget -qO- https://raw.githubusercontent.com/Eirahub/ubuntu-scripts/main/install.sh | sudo bash -s rustdesk-passord
```

Først spør `sudo` etter admin-passordet. Så spør skriptet etter RustDesk-passordet to ganger (står i `.env` på
admin-PC-en, minst 8 tegn). Det vises ikke og havner ikke i historikken. De andre passordene på laptopen
(`ELEV_PASSWORD`, `WIFI_PASSWORD`) blir stående. Start laptopen på nytt etterpå hvis den fortsatt
bruker Wayland (`echo $XDG_SESSION_TYPE` viser `wayland`), ellers kan ikke RustDesk vise skjermen.

Laptoper som logges inn i Tailscale for hånd i stedet for med `TAILSCALE_AUTHKEY`, skal ha taggen:
`sudo tailscale up --advertise-tags=tag:kodeklubb`. Uten taggen slipper ikke admin-PC-en til.

**Slå av/på:** rediger `MODULES` i [config.sh](config.sh). En avslått modul rydder etter seg hvis den kan.

**Én laptop annerledes:** skriv overstyringer i `/etc/ubuntu-scripts/config.local.sh` på den laptopen.

**Ny modul:** lag `modules/<navn>.sh` med en eller flere av funksjonene

- `root_part`: kjøres som root (apt, systemfiler)
- `user_part`: kjøres som hver vanlig bruker (hjemmemappe, innstillinger)
- `uninstall_part`: kjøres som root når modulen er slått av

og legg navnet til i `MODULES`. Hjelpefunksjoner (`log`, `apt_install`, `add_apt_repo`, `multimc_instances` osv.) ligger i [lib/common.sh](lib/common.sh).
En modul som feiler stopper ikke de andre.

## På laptopen

```bash
sudo systemctl start ubuntu-scripts.service   # kjør nå
cat /var/log/ubuntu-scripts.log               # hva skjedde
sudo /opt/ubuntu-scripts/run.sh --modul halisoncode   # bare én modul
/opt/ubuntu-scripts/run.sh --status
```

Fjern: `wget -qO- https://raw.githubusercontent.com/Eirahub/ubuntu-scripts/main/install.sh | sudo bash -s -- --avinstaller`

## Sikkerhet

Laptopene kjører det som ligger på `main` som root. Alle med skrivetilgang til dette repoet har dermed root på
laptopene. Hold tilgangen liten og slå på branch protection for `main`. Legg aldri passord eller tokens her: repoet er offentlig.
