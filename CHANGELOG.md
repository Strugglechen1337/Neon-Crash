# Änderungsprotokoll

## 0.2.1 – Hochdetaillierte 3D-Fahrzeuge (Mint CC0)
- Alle 6 Fahrzeuge im Roster durch hochdetaillierte ~19k-Tri PBR-Modelle von **Mint (CC0 1.0)** ersetzt: *Cyberpunk Motorcycle* (**Kusanagi-X**), *Vintage Yellow Taxi* (**Hazard-99**), *Industrial Forklift* (**Ram-Bot**), *Chopper Motorcycle* (**Night-Prowler**), *Cargo Motor Tricycle* (**Express-44**) und *Dune Buggy* (**Neon-Rebel**).
- Frische 3rd-Person Vulkan-Screenshots im GitHub-README.

## 0.2.0 – 3rd-Person Mario-Kart-Kamera & echte 3D-Stadt-Assets
- Neue **3rd-Person Verfolgerkamera** direkt hinter dem Fahrzeug wie in Mario Kart (mit dynamischem Drift-Winkel, Boost-FOV-Kick und Kamera-Umschalter via `C` / `R3`: 3rd-Person / Nah / Isometrisch).
- Echte CC0-3D-Gebäude aus dem **Kenney City Kit** (`building-small-a..d`, `building-garage`) und fotorealistische **Poly Haven PBR-Street-Props** (`flood_lights`, `fire_hydrant`, `wet_sign`) entlang der Strecken und rund um die Scrap-Arena.
- Alle 23 eigenen Assets (6 detaillierte Fahrzeuge, 4 Streckenobjekte, 3 Neon-Billboards, 6 SFX, 4 Synthwave-Tracks) voll eingebunden.

## 0.1.0 – Grundgerüst, Auto-Updater & LAN/Internet-Multiplayer
- Godot 4.7.2 Projekt-Setup für Windows, Linux und Android (inkl. AYN Thor).
- In-Game Auto-Updater mit GitHub-Release-Prüfung, Range-Downloads, SHA-256-Verifikation und atomarem Tausch.
- Host-autoritativer ENet-Multiplayer mit automatischer LAN-Suche (UDP-Broadcast/Subnet-Scan), UPnP-Einladungscode fürs Internet, Lobby-Chat, Strecken-Abstimmung, Host-Migration im WLAN und automatischer KI-Bot-Auffüllung.
- Alle 6 Fahrzeuge aus dem Roster (**Kusanagi-X**, **Hazard-99**, **Ram-Bot**, **Night-Prowler**, **Express-44**, **Neon-Rebel**) mit individuellen Fahrwerten und 3D-Modellen.
- Plasma-Drift (3 Stufen: Cyan → Orange → Magenta), Overclock-Leiste (Near Miss), Neon-Boost-Pads, dynamische Hindernisse (Sicherheits-Schotts, Transportdrohnen, Stromausfall-Zonen) und Abkürzungen.
- Alle 5 Quick-Hacks (**EMP-Impuls**, **Glitch-Spur**, **Ziel-Drohne**, **Firewall-Schild**, **Signal-Jammer**).
- Drei Spielmodi (**City-Circuit**, **Blackout-Elimination**, **Scrap-Arena**) und drei Strecken/Arenen.
