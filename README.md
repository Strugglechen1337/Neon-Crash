<p align="center"><img src="docs/concept_gameplay.jpg" alt="Neon-Crash: Cyberpunk LAN-Fun-Racer" width="100%"></p>

<h1 align="center">NEON-CRASH</h1>

<p align="center">
<b>Cyberpunk LAN-Fun-Racer für Windows, Linux und Android (auch AYN Thor).</b><br>
Bis zu 8 Fahrer, 6 Fahrzeuge, 5 Quick-Hacks, 3 Spielmodi. Allein gegen Cyber-Bots oder zusammen im WLAN und übers Internet.
</p>

<p align="center">
<a href="https://github.com/Strugglechen1337/Neon-Crash/releases/latest"><img src="https://img.shields.io/github/v/release/Strugglechen1337/Neon-Crash?style=for-the-badge&label=Version&color=00f0ff&labelColor=090e17" alt="Neueste Version"></a>
<a href="https://github.com/Strugglechen1337/Neon-Crash/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Strugglechen1337/Neon-Crash/ci.yml?branch=main&style=for-the-badge&label=Tests&labelColor=090e17" alt="CI Status"></a>
<img src="https://img.shields.io/badge/Windows%20%2B%20Linux%20%2B%20Android-gemeinsam%20spielen-ff2a85?style=for-the-badge&labelColor=090e17" alt="Crossplay">
<img src="https://img.shields.io/badge/Godot-4.7.2-ffb833?style=for-the-badge&labelColor=090e17" alt="Godot 4.7.2">
</p>

## Fahrzeug-Roster

<p align="center"><img src="docs/concept_roster.jpg" alt="Neon-Crash Fahrzeug-Roster" width="100%"></p>

| Fahrzeug | Klasse | Charakteristik |
|---|---|---|
| **Kusanagi-X** | Cyber-Motorcycle | Leicht & wendig, starker Drift, schmale Silhouette, wird leicht weggerammt |
| **Hazard-99** | Cyber Hover-Taxi | Allrounder mit stabilem Drift-Verhalten und solidem Raketen-Boost |
| **Ram-Bot** | Heavy Industrial Forklift | Schwerer Tank; schiebt Gegner problemlos an die Bande |
| **Night-Prowler** | Cyber-Chopper | Aggressives Cruiser-Bike mit hoher Endgeschwindigkeit und Plasma-Drift |
| **Express-44** | Rocket Delivery Trike | Sehr hohe Beschleunigung und Agilität, leicht bei Seitenkollisionen |
| **Neon-Rebel** | Cyber-Buggy / Kart | Mikro-Racer mit Fokus auf Drift-Kontrolle, Boost-Ketten und enges Kurven-Handling |

## Core-Gameplay & Quick-Hacks

- **Plasma-Drift:** Driften lädt den Kondensator in 3 Stufen auf (**Cyan → Orange → Magenta**) und zündet beim Loslassen den Nachbrenner.
- **Overclock-Leiste:** Knappes Vorbeirasen an Banden oder Gegnern (*Near Miss*) lädt automatisch einen Mini-Boost.
- **Dynamische Strecken:** Neon-Boost-Pads (Standard & Drift-Winkel), schließende Sicherheits-Schotts, kreuzende Transportdrohnen, Stromausfall-Zonen und Risk/Reward-Wartungsschächte.
- **5 Quick-Hacks:**
  - **EMP-Impuls:** Lässt Gegner im Umkreis kurz stottern.
  - **Glitch-Spur:** Digitale Artefakte auf dem Asphalt invertieren die Lenkung für 2 Sekunden.
  - **Ziel-Drohne:** Verfolgt den Vordermann und wirft ihn mit einem Schubser aus der Kurve.
  - **Firewall-Schild:** Blockiert 1 Angriff oder Banden-Abprall und schützt in Wartungsschächten.
  - **Signal-Jammer:** Comeback-Hack mit kurzem Tempo-Lag bei den Führenden.

## Spielmodi

| Modus | Ziel |
|---|---|
| **City-Circuit** | 3 Runden über Megacity-Straßen und Industrie-Docks mit Checkpoint-Wertung |
| **Blackout-Elimination** | Alle 20 Sekunden wird der Letzte ausgeloggt, bis nur noch ein Fahrer übrig ist |
| **Scrap-Arena** | Offene Neon-Arena – Rammen und Quick-Hacks geben Punkte bis zum Zeitlimit |

## Zusammen spielen (LAN & Internet)

- **Im WLAN (Zero-Config):** Einer wählt **Netzwerkspiel → Lobby eröffnen**. Bei allen anderen erscheint die Lobby automatisch unter **Gefundene Spiele im LAN**.
- **Übers Internet (ohne Server):** Der Gastgeber klickt in der Lobby auf **Internet öffnen** und teilt den 15-stelligen Einladungscode (UPnP-Portfreigabe).
- **Host-Migration & Bots:** Fällt im WLAN der Gastgeber aus, übernimmt ein Mitspieler automatisch. Leere Plätze füllen Cyber-Bots (`N3ON_01`, `V-BOT`, …) auf bis zu 8 Fahrer auf.
- **Auto-Updater:** Neue GitHub-Releases werden beim Start automatisch erkannt, stückweise geladen, per SHA-256 geprüft und auf Wunsch direkt installiert.

## Steuerung

| Aktion | Tastatur | Controller / AYN Thor | Touch |
|---|---|---|---|
| Lenken | `A / D` oder `◀ / ▶` | Linker Stick / Steuerkreuz | Links ziehen |
| Gas / Bremse | `W / S` oder `▲ / ▼` | `RT` / `LT` | Automatisch / Bremse |
| Plasma-Drift | `Umschalt` (`Shift`) oder `Leertaste` | `B` oder `LB` | DRIFT |
| Quick-Hack nutzen | `E`, `F` oder `Enter` | `A`, `X` oder `RB` | HACK |
| Scoreboard / Chat / Pause | `Tab` / `T` / `Esc` | `Select` / D-Pad runter / `Start` | Tippen |

## Selbst bauen und testen

Gebaut mit **Godot 4.7.2**:

```bash
godot --headless --editor --path . --quit
for t in tests/test_*.gd; do godot --headless --path . --script "res://$t" || exit 1; done
tools/build.sh 0.1.0
```
