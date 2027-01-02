# lg-webos-lean-hooks

![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)
![Platform: webOS 25](https://img.shields.io/badge/platform-LG%20webOS%2025-a01f3c.svg)
![Shell: POSIX sh](https://img.shields.io/badge/shell-POSIX%20sh-89b4fa.svg)
![Requires: Homebrew Channel](https://img.shields.io/badge/requires-Homebrew%20Channel-f9a825.svg)
![Reversible](https://img.shields.io/badge/reversible-yes-a6e3a1.svg)
![PRs welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)

Boot-Hooks für gerootete LG webOS-TVs (Homebrew Channel), die RAM freimachen und
LG-Hintergrunddienste reversibel abschalten. Keine Firmware-Änderung — alles läuft
über `/var/lib/webosbrew/init.d/`, lässt sich pro Hook einzeln entfernen.

## Screenshots

Verifikation auf dem TV (erzwungener Start bleibt `inactive`, Daemons stillgelegt):

![Verifikation der Hooks auf dem TV](assets/verify.svg)

Freier RAM vorher/nachher:

![Freier RAM vorher und nachher](assets/ram.svg)

**Getestet auf:** LG OLED55B39LA, webOS 25 (10.3.x). Andere Modelle/Versionen nutzen
die gleiche systemd-/preload-/Luna-Mechanik, sind aber nicht geprüft.

> Nur für **gerootete** TVs mit installiertem [Homebrew Channel](https://github.com/webosbrew/webos-homebrew-channel).
> Rooting hat eigene Risiken. Alles hier ist reversibel, aber auf eigene Gefahr.

## Messwerte

Gemessen auf LG OLED55B39LA (1,7 GB RAM gesamt), webOS 25, per `free -m`:

| Zustand | verfügbar | frei | Swap belegt |
|---|---|---|---|
| Vorher (LG-Standard, Streaming-Apps vorgeladen) | ~357 MB | 43 MB | ~425 MB |
| Nach `70`–`72` + manuellem App-Cleanup | ~617 MB | 184 MB | — |
| Sauberer Post-Boot, RAM-Hooks `70`–`73` aktiv | **~518 MB** | 85 MB | **243 MB** |

- Preload-Aus + Daemon-Stubs holen am meisten (sdx + iconnectivity allein ~23 MB resident,
  dazu entfallen die vorgeladenen Netflix/Amazon/YouTube).
- Der **Swap sinkt um ~180 MB** — weniger Flash-Swapping, flüssigeres Umschalten in Streaming-Apps.
- Absolutwerte schwanken mit der App im Vordergrund; die Hooks halten den Grundstock dauerhaft frei.

**DNS-Latenz (`74-dns-fix`):** `time_namelookup` via `curl` gegen `waipu.de`, 3 Läufe:

| Zustand | DNS-Lookup |
|---|---|
| Vorher (`nameserver ::1` zuerst, IPv6 aus) | **~5,01 s** je Lookup |
| Nach `74-dns-fix` | **~0,003–0,03 s** |

Jeder nicht-gecachte Host-Lookup sparte so ~5 s — spürbar beim App- und Stream-Start (z. B. waipu-Umschalten), unabhängig vom RAM.

## Was die Hooks tun

| Hook | Wirkung | Technik |
|---|---|---|
| `70-no-preload` | Schaltet LGs App-Preload-Manager ab (lädt sonst Netflix/Amazon/… dauerhaft in den RAM vor). | `/run`-Drop-in mit fehlschlagender `ConditionPathExists` + `stop`. Blockt jeden Start, auch nach App-Manager-Neustart. |
| `71-no-telemetry` | Stoppt `remotelogger`, `service-logger`, `contentminer`, `nudge`. | wie oben; `nudge` ignoriert SIGTERM → zusätzlicher SIGKILL. |
| `72-cleantv-lean` | Legt `sdx` (Analytics), `iconnectivity` (ThinQ/IoT), `acr2` (ACR-Tracking), `adoverlay` (Werbe-Overlay) still und blockt `wowplay`/`voiceconductor`/`voiceinput` (Voice), `user-context-manager`, `ftms` (Fitness), `chromecast-provisioning` (Cast). | Dynamische Luna-Daemons: Schlaf-Stub per `mount --bind` über die Binary → ls-hubd startet nur noch `sleep`, kein Respawn. systemd-Units: Condition-Drop-in. |
| `73-autoclose` | Schließt Apps, die >5 Min im Hintergrund hängen. Nie Vordergrund, System-/Homebrew-Apps oder die Keep-Liste. Pausiert bei Standby/Screensaver. | Minütlicher Loop über `com.webos.applicationManager`, mit `getPowerState`-Check. |
| `74-dns-fix` | Entfernt den toten `nameserver ::1` aus `resolv.conf`. Spart ~5 s pro DNS-Lookup (App-/Stream-Start, z. B. waipu-Umschalten). | ConnMan schreibt `::1` zuerst, aber nospy hat IPv6 aus → 5 s Timeout pro Lookup vor Fallback auf `127.0.0.1`. Hook löscht die `::1`-Zeile und sperrt die Datei mit `chattr +i`. IPv6 bleibt aus, nospy-Schutz intakt. |

### Warum ein Dienst-Kill statt der Preload-Luna-API?

Das Setzen von `setPreloadPolicy` pro App (offizielle API) setzt voraus, dass der
Preload-Manager läuft. `70-no-preload` killt den ganzen Dienst — gröber, aber stärker:
gar kein Preload mehr. Nur die Config-Datei
`/var/preferences/webos-preload-manager-conf.json` auf `false` zu setzen **wirkt nicht**,
der Dienst lädt trotzdem vor.

### Warum Condition-Drop-in statt `systemctl mask`?

Eine Unit-Datei in `/etc/systemd/system` übertrumpft eine Runtime-Maske in `/run`.
`mask --runtime` ist deshalb wirkungslos. Ein `/run`-Drop-in mit
`ConditionPathExists=/nonexistent-slim-block` wird dagegen mit der `/etc`-Unit gemerged
und lässt jeden Start fehlschlagen.

## Nebenwirkungen (durch `72-cleantv-lean`)

- Mikrofon-/Sprach-Taste der Fernbedienung funktioniert nicht mehr (Voice aus).
- LG-ThinQ-App-Fernsteuerung und IoT-Cloud-Link weg (ThinQ/iconnectivity aus).
- Google Cast weg.
- ACR-Inhaltserkennung und Werbe-Overlays lokal still.

Wer das nicht will, lässt `72-cleantv-lean` weg oder editiert die `UNITS`/`BINS`-Listen darin.

## Voraussetzungen

- Gerooteter LG webOS-TV mit Homebrew Channel.
- SSH-Server im Homebrew Channel aktiviert, Root-Login per Key.
- Auf dem PC: `ssh`/`scp` (macOS/Linux; Windows per OpenSSH).

## Usage

### 1. Klonen

```sh
git clone https://github.com/zomk3/lg-webos-lean-hooks.git
cd lg-webos-lean-hooks
```

### 2. Installieren

```sh
./install.sh <ssh-host>
```

`<ssh-host>` ist alles, was `ssh` akzeptiert — ein `~/.ssh/config`-Alias (z. B. `tv`)
oder `root@192.168.x.y`. Das Script kopiert die fünf Hooks nach
`/var/lib/webosbrew/init.d/`, macht sie ausführbar und startet sie sofort (ohne Neustart).
Beim nächsten Boot laufen sie automatisch über `run-parts`.

> **Dateinamen ohne `.sh`:** `run-parts` überspringt Namen mit Punkt. Die Hooks heißen
> deshalb `70-no-preload` usw. — nicht umbenennen.

### 3. Prüfen

```sh
ssh <ssh-host> 'systemctl is-active preload-manager; pgrep -xc sdx; free -m | head -2'
```

Erwartet: `preload-manager` → `inactive`, `sdx` → `0`, und mehr freier/verfügbarer RAM.

### Einzelne Hooks

Nicht alle wollen? Nur die gewünschten kopieren — jeder Hook ist eigenständig:

```sh
scp hooks/70-no-preload hooks/71-no-telemetry <ssh-host>:/var/lib/webosbrew/init.d/
ssh <ssh-host> 'chmod 755 /var/lib/webosbrew/init.d/7*; for h in 70-no-preload 71-no-telemetry; do sh /var/lib/webosbrew/init.d/$h; done'
```

### Steuerbefehle (auf dem TV)

```sh
# Auto-Close-Daemon anhalten (bis zum nächsten Boot)
sh /var/lib/webosbrew/init.d/73-autoclose stop

# einen Hook dauerhaft entfernen
rm /var/lib/webosbrew/init.d/72-cleantv-lean   # + Neustart löst dessen Bind-Mounts

# 74-dns-fix einzeln rückgängig: erst die resolv.conf-Sperre lösen
chattr -i /var/lib/misc/resolv.conf; rm /var/lib/webosbrew/init.d/74-dns-fix
```

## Deinstallation

```sh
./uninstall.sh <ssh-host>
```

Entfernt alle fünf Hooks, stoppt den Auto-Close-Daemon, hebt die `resolv.conf`-Sperre auf und startet den TV neu
(Neustart löst die Bind-Mounts und `/run`-Drop-ins). Einzeln rückgängig: die jeweilige
Datei aus `/var/lib/webosbrew/init.d/` löschen und neu starten.

## Anpassen

- **Keep-Liste** (nie auto-geschlossen): `KEEP="…"` in `hooks/73-autoclose`.
- **Welche Dienste aus:** `UNITS`/`BINS` in `hooks/72-cleantv-lean`.
- **Intervall:** `TICK` in `hooks/73-autoclose` (Sekunden, Standard 60).

## Troubleshooting

**Hooks laufen beim Boot nicht.**
`run-parts` überspringt Dateinamen mit Punkt. Die Hooks müssen `70-no-preload` usw.
heißen — **ohne `.sh`**. Prüfen, was beim Boot laufen würde:
```sh
ssh <host> 'run-parts --list /var/lib/webosbrew/init.d 2>/dev/null; ls -l /var/lib/webosbrew/init.d/7*'
```
Die fünf `7x`-Dateien müssen gelistet und ausführbar (`chmod 755`) sein.

**`sdx`/`iconnectivity` laufen kurz nach dem Boot doch.**
Boot-Timing: `ls-hubd` startet sie, bevor der Stub-Bind-Mount greift. `72-cleantv-lean`
tötet sie darum ~90 s lang nach (9× alle 10 s). Prüfe erst **nach** diesem Fenster
(uptime > 100 s). Hängt es trotzdem: `sh /var/lib/webosbrew/init.d/72-cleantv-lean` erneut.

**Ein Dienst kommt immer wieder.**
Eine `systemctl mask --runtime` ist wirkungslos — die Unit in `/etc/systemd/system`
übertrumpft die `/run`-Maske. Darum nutzt das Projekt ein `/run`-Drop-in mit
`ConditionPathExists`. Prüfen, ob es greift: `systemctl show <unit> -p ConditionResult`
muss `no` zeigen.

**Preload lässt sich nicht über die Config-Datei abstellen.**
`/var/preferences/webos-preload-manager-conf.json` auf `false` zu setzen **wirkt nicht** —
der Dienst lädt trotzdem vor. `70-no-preload` stoppt deshalb den ganzen Dienst.

**`luna-send` gibt im Script nichts zurück / hängt.**
Ohne Terminal braucht es `</dev/null` und ein Timeout: `luna-send -n 1 -w 5000 … </dev/null`.
Die Hooks machen das bereits.

**Mikrofon-Taste / ThinQ-App / Google Cast funktionieren nicht mehr.**
Gewollte Nebenwirkung von `72-cleantv-lean`. Rückgängig: betreffende Namen aus
`UNITS`/`BINS` in `hooks/72-cleantv-lean` entfernen, neu installieren, Neustart —
oder `72-cleantv-lean` ganz weglassen.

**Eine App wird ständig automatisch geschlossen.**
`73-autoclose` schließt Hintergrund-Apps nach ~5 Min. Setze sie auf die Keep-Liste:
`KEEP="…"` in `hooks/73-autoclose` erweitern, neu kopieren, Daemon neu starten
(`sh …/73-autoclose stop` dann `sh …/73-autoclose`).

**App-/Stream-Start dauert ~5 s länger als nötig.**
DNS-Timeout auf dem toten `nameserver ::1`. Prüfen:
```sh
ssh <host> 'curl -s -o /dev/null -w "lookup=%{time_namelookup}s\n" https://waipu.de/; cat /etc/resolv.conf'
```
~5 s statt ~0 s heißt `74-dns-fix` greift nicht. Einmal `sh /var/lib/webosbrew/init.d/74-dns-fix`
ausführen; danach darf `resolv.conf` nur noch `nameserver 127.0.0.1` enthalten und
`lsattr /var/lib/misc/resolv.conf` muss `i` (immutable) zeigen. Setzt voraus, dass IPv6
aus ist (nospy) und ConnMan einen lokalen DNS-Proxy auf `127.0.0.1` fährt — sonst den Hook weglassen.

**Logs ansehen.**
```sh
ssh <host> 'cat /tmp/autoclose.log 2>/dev/null; journalctl -b 2>/dev/null | tail -40'
```

**SSH verbindet nicht.**
Im Homebrew Channel muss **SSH Server** aktiv sein (danach TV neu starten), und dein
Public Key muss in `/home/root/.ssh/authorized_keys` liegen. Passwort-Login ist auf vielen
gerooteten TVs deaktiviert.

**Alles zurücksetzen.**
`./uninstall.sh <host>` entfernt alle Hooks und startet neu (löst Bind-Mounts und
`/run`-Drop-ins). Danach ist der TV wieder im LG-Standard.

## Dank / verwandte Projekte

Techniken zusammengeführt aus Recherche u. a. von
[joenilan/webos-slim](https://github.com/joenilan/webos-slim) (Condition-Drop-in),
[albaerts/lg-webos-clean-tv](https://github.com/albaerts/lg-webos-clean-tv) (Schlaf-Stub),
[johhhnny-sins/debloat-lg-tv](https://github.com/johhhnny-sins/debloat-lg-tv) (Auto-Close).
Ad-/ACR-Domains blockt am besten zusätzlich ein DNS-Tool wie
[nospy / lifesgoodwithoutspying](https://github.com/throwaway96) auf dem TV selbst.

## Lizenz

MIT — siehe [LICENSE](LICENSE).
