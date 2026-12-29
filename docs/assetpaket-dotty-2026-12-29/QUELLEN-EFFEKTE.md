# Neon Crash – VFX & Racing SFX (29.12.2026)

**32 neue Dateien, alle CC0 1.0**, keine Musik, keine vorhandenen Soundfiles ersetzt. Ausschließlich die Ordner `textures/` und `sfx/` als Spielassets verwenden. `licenses/` und `MANIFEST.json` enthalten Quellen und Nachweise. `pack-source.zip`, `review-sprites`, Prüfskript und Vorschaubilder sind reine Staging-Nachweise und nicht als Spielassets zu importieren.

## Quellen
- **Kenney Vleugels: Particle Pack 1.1**, [Originalquelle](https://kenney.nl/assets/particle-pack), [Godot-Asset-Library](https://godotengine.org/asset-library/asset/784), [gepinntes Downloadarchiv](https://github.com/Calinou/kenney-particle-pack/archive/7e801dc538996622a91327bb1dd5879cf977aa09.zip). Lizenz CC0 1.0, Original-Lizenzdatei im Archiv geprüft. 22 einzelne transparente 512×512-Sprites, keine Sprite-Sheet-Frames.
- **Free Game 3D Assets**, [Hard Brake Paired Tire Skid Marks](https://3d.freegameui.net/en/decals/tire-skid-mark-pair-hard-brake-night-20261012-212137), [Short Stuttering Tire Skid Marks](https://3d.freegameui.net/en/decals/tire-skid-mark-short-stutter-abs-night-20261012-212137). CC0 1.0 ausdrücklich für kommerzielle Nutzung, Modifikation und Weitergabe. Je 1024×512 RGBA, nominal 2×1 m.
- **domasx2: Racing car engine sound loops**, [OpenGameArt](https://opengameart.org/content/racing-car-engine-sound-loops), CC0 1.0. Der Urheber bestätigt ausdrücklich, dass die aktuellen Dateien mit einem Public-Domain-Originalsample neu erstellt wurden, nachdem frühere Lizenzfragen geklärt wurden. Sechs Pitch-Varianten, 44.1 kHz Mono PCM16. Das historische Public-Domain-Original ist nur durch die Quellenangabe/Erklärung belegt; keine unabhängige Re-Lizenzierung behauptet. Sehr kurze Loops, daher optional mit Godot-Pitch-Variation oder RPM-Crossfade.
- **Dorian CLAIR: Screeching Tires #1 und #4**, [BigSoundBank #1](https://bigsoundbank.com/screeching-tires-1-s2368.html) und [#4](https://bigsoundbank.com/screeching-tires-4-s2371.html). CC0 1.0 vom Anbieter bestätigt, jeweils original per offiziellem Gratisdownload bereitgestellt. OGG Vorbis 48 kHz Mono, tatsächliche Dauer 2.152 s bzw. 6.759 s, als One-Shots, nicht als Seamless-Loop gedacht.

## Einbauhinweise (nur Empfehlung)
- Boost: `kenney_flame_01/03.png` + `kenney_flare_01.png`, Additive, Cyan/Magenta, über Partikelgröße und Lebensdauer animieren.
- Kollision: `kenney_scorch_01.png` (heller Impakt), `kenney_trace_02/06.png` für Funkenstrahlen; elektrische Varianten `kenney_spark_*.png`.
- Driftstaub/Rauch: `kenney_smoke_04/05/07/09.png`; `dirt_01/03.png` für trockenes Material. Nasser Sprühnebel: blassblau getönter Rauch mit kurzen, gerichteten `trace_02/06`-Partikeln kombiniert. Keine fertige Wasser-Splash-Flipbook-Animation enthalten.
- EMP/Shield: `kenney_circle_02.png`, `magic_03/05`, `light_01/02`, elektrische `spark_*`. Ring über Skalierung und Alpha animieren.
- Reifenspuren: `skid_stutter.png` und `skid_hard_brake.png`, Alpha-Blend und 2×1 m Bodenflächen; keine additive Überblendung.
- Die Quell-Assets sind unverändert, nur unter eindeutigen Namen abgelegt. Transparenz und PNG-Metadaten geprüft; Audio vollständig mit FFmpeg dekodiert. Prüflogs siehe `godot-import.log`, `godot-validate.log`.

Jede Datei mit SHA256, Quelle, Lizenz, Autor und Eigenschaften in MANIFEST.json.
