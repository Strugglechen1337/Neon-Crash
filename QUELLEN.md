# Quellen und Lizenzen

**Neon-Crash** verwendet eigene Blender-Fahrzeuge und Street-Props, eigene Neon-Billboards, Soundeffekte und Synthwave-Musik sowie freie CC0-Umgebungs-Assets.

## Oberflächen, Himmel & bestehende Street-Props: CC0 (Poly Haven)

- **PBR-Materialien:** asphalt_04, concrete_floor_worn_001, concrete_wall_003, metal_plate_02, corrugated_iron_02, container_side
- **HDRI-Nachthimmel:** rogland_moonlit_night
- **3D-Props:** `concrete_road_barrier_02`, `old_military_crate`, `portable_generator`, `Barrel_01`, `flood_lights`, `fire_hydrant`, `WetFloorSign_01` (Poly Haven, CC0)
- **Eigene Cyberpunk-Props & Shader:** `streetlamp.glb`, `hvac.glb`, `skyline_albedo.png`, `skyline_emis.png`, `wet_asphalt.gdshader`, `shop.gdshader` (aus dem eigenen Projekt *Chrome Protocol*, frei verwendbar)

## Frühere Fahrzeuge und Fallbacks: CC0 1.0 (Mint)

Alle 6 Fahrzeugmodelle stammen von [Mint](https://mint.gg/free-3d-models) (**CC0 1.0 Universal**), in Blender 5.2.3 auf Spielmaßstab & Ausrichtung gebracht:

- **Kusanagi-X** (`kusanagi.glb`): *Cyberpunk Motorcycle*
- **Hazard-99** (`hazard.glb`): *Yellow Taxi Cab*
- **Ram-Bot** (`rambot.glb`): *Forklift*
- **Night-Prowler** (`prowler.glb`): *Chopper Motorcycle*
- **Express-44** (`express.glb`): *Cargo Motor Tricycle*
- **Neon-Rebel** (`rebel.glb`): *Cyberpunk Sports Car*

## Eigene Street-Props, Billboards & Audio (28.12.2026)

- **Street-Props:** market_stall, monorail, transport_drone, checkpoint_arch. Eigene Blender-Modellierung mit PBR-Farbmaterial und Emission, ohne externe Dateien.
- **Billboards:** billboard_0..2.png. Eigene rasterisierte Grafikdesigns (1024×512), keine fremden Bilder oder Logos; keine Schriftdateien verteilt.
- **Soundeffekte:** boost, crash, hack, shield, beep, go. Eigenständige prozedurale Synthese ohne Fremdsamples.

Die neuen Assets wurden eigens für die Nutzung und Bearbeitung im Projekt erstellt. Keine zusätzlichen Drittanbieter-Assetlizenzen oder Quellenangaben erforderlich. Details zur technischen Prüfung: [Asset-Update](docs/ASSET-UPDATE-2026-12-28.md).

## Eigene Originalmusik (30.12.2026)

Fünf für Neon-Crash erzeugte Stücke (prozedurale Synthese, Dotty / OpenAI), ohne fremde Melodien oder Samples.

| Einsatz | Titel | BPM |
|---|---|---:|
| Menü (menue.ogg) | Rain Above Sector Zero | 100 |
| Rennen (match1.ogg) | Neon Slipstream | 148 |
| Rennen (match2.ogg) | Glass Circuit | 160 |
| Rennen (match3.ogg) | Midnight Compression | 174 |
| Rennen (match4.ogg) | Voltage Undertow | 168 |

Die Item-Symbole in `assets/textures/items` sind eigene Grafiken aus `tools/make_item_icons.py`.

### Frühere Musik (ersetzt; Credits nur für Altdateien)

- Dark City — cinameng (CC0, OpenGameArt)
- Open Warfare — Ruskerdax (CC0, OpenGameArt)
- Cybersecutor — ShggothSlave (CC0, OpenGameArt)
- Claimed by the Void — vitalezzz (CC0, OpenGameArt)

## Engine & Tools

- [Godot Engine 4.7.2](https://godotengine.org/license) (MIT-Lizenz)
- [Blender 5.2.3](https://www.blender.org/) (GPL – erzeugte Assets gehören dem Projekt)

## Weitere Strecken- und Deko-Modelle (28.12.2026)

Original-GLBs aus der öffentlichen, kostenlos herunterladbaren Mint-Bibliothek (Autor/Anbieter: Mint Modeler, KI-generierte Bibliotheksmodelle). Lizenz laut jeweiliger Objektseite: [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/). Modell und Texturen zur Bearbeitung und Weitergabe freigegeben; keine Hinweise auf Rips, NoAI oder geschützte Spiel-/Filmvorlagen erkannt. Skalierung/Ausrichtung wird in Blender für das Projekt angepasst.

| Asset | Originalquelle | Dreiecke | Lizenz |
| --- | --- | ---: | --- |
| `vending_machine.glb` | [Outdoor Vending Machine](https://mint.gg/free-3d-models/outdoor-vending-machine) | 19.850 | CC0 1.0 |
| `overpass.glb` | [Flyover Bridge](https://mint.gg/free-3d-models/flyover-bridge) | 19.756 | CC0 1.0 |
| `drone_cargo.glb` | [Delivery Drone](https://mint.gg/free-3d-models/package-delivery-drone) | 19.428 | CC0 1.0 |

## Neue Streckengebaeude, Kran, Container und Neon-Reklame (28.12.2026)

Grab3D: laut Quelle prozedurale Blender-Skripte mit KI-Programmierassistenz; keine direkte generative KI fuer Mesh/Textur. Mint: Mint Modeler Bibliotheksmodell. Jeweils ausdruecklich CC0 1.0 (Modelle und Texturen). Original-GLBs mit eingebetteten 2K-Texturen.

| Asset | Autor und Originalquelle | Dreiecke | Lizenz |
| --- | --- | ---: | --- |
| `building_cyber_1.glb` | [Grab3D](https://grab3d.com/models/sci-fi/cyberpunk-building/) | 17588 | CC0 1.0 |
| `building_cyber_2.glb` | [Grab3D](https://grab3d.com/models/buildings/retro-video-store-front/) | 39492 | CC0 1.0 |
| `building_industrial.glb` | [Grab3D](https://grab3d.com/models/buildings/warehouse/) | 32456 | CC0 1.0 |
| `container.glb` | [Grab3D](https://grab3d.com/models/city/shipping-container-proz/) | 4208 | CC0 1.0 |
| `crane.glb` | [Mint](https://mint.gg/free-3d-models/port-container-crane) | 19456 | CC0 1.0 |
| `neon_sign_1.glb` | [Grab3D](https://grab3d.com/models/city/neon-sign/) | 15988 | CC0 1.0 |
| `neon_sign_2.glb` | [Grab3D](https://grab3d.com/models/city/motel-sign-pole/) | 14932 | CC0 1.0 |


### Neues Renn-Billboard

- `assets/textures/billboard_racing.png`: mit OpenAI Imagegen für dieses Projekt generiert. Prompt: „Flat front-facing cyberpunk arcade racing billboard, original futuristic racing motorcycle, midnight blue, cyan and magenta, NEON CRASH / NIGHT RACING / CITY CIRCUIT, futuristic automotive campaign.“


## Neues Arcade-Asset-Paket (29.12.2026)

21 zusätzliche GLBs (6 Mint-Arcade-Rennwagen, 3 Grab3D-Alternativen, 12 Straßen-/Stadtobjekte), 10 CC0-PBR-Sets aus ambientCG/Poly Haven, eigene Neon-Billboards sowie CC0 VFX und Motor-/Driftgeräusche. Die sechs neuen Rennwagen sind den bestehenden Fahrzeug-IDs zugeordnet; ausgewählte Texturen, Stadtobjekte, Partikel und Geräusche sind eingebunden. Die alten Modelle bleiben als Fallback erhalten. Vollständige Herkunft, Autoren, Lizenzen und Dateiprüfsummen: [Asset-Paket und Handoff](docs/ASSET-INPUT-2026-12-29.md).

## Detaillierte Fahrzeuge und Stadtkulisse (30.12.2026)

Änderungen an den Originalen: Texturen auf höchstens 1024 px verkleinert und neu komprimiert; im Spiel skaliert, ausgerichtet und je Material zusammengefasst.

| Datei | Werk und Urheber | Lizenz |
| --- | --- | --- |
| `assets/models/vehicles/car_kusanagi.glb` | [JDM Sport '99 – Daniel Zhabotinsky](https://sketchfab.com/3d-models/none-6dd4ae19c454414d9eed2bc524515d78) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/models/vehicles/car_hazard.glb` | [Saba V12 '95 – Daniel Zhabotinsky](https://sketchfab.com/3d-models/saba-v12-95-low-poly-model-3ab977050c334c13b6abb5de078b4957) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/models/vehicles/car_rambot.glb` | [Rancher '80 Lifted - Daniel Zhabotinsky](https://sketchfab.com/3d-models/none-fbf1767c4c3a450caa59c6431af79263) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/models/vehicles/car_prowler.glb` | [Hazer Turbo '81 - Daniel Zhabotinsky](https://sketchfab.com/3d-models/none-ef6411864cd24046aad6ae75dbdb7ea7) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/models/vehicles/car_express.glb` | [Tiara GT '83 Tuned - Daniel Zhabotinsky](https://sketchfab.com/3d-models/none-59a0eaaa2af144b2956957e7032d0221) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/models/vehicles/car_rebel.glb` | [Duke '69 - Daniel Zhabotinsky](https://sketchfab.com/3d-models/none-46fed79f600c4fc69e060991f9e3e4f9) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/models/vehicles/car_armored.glb` | [MD '84 Armored - Daniel Zhabotinsky](https://sketchfab.com/3d-models/none-26e809cce40e4359a3199649f12ef295) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/models/vehicles/car_police.glb` | [Trinity '03 Cop Interceptor - Daniel Zhabotinsky](https://sketchfab.com/3d-models/none-6a5c6c8a75764eea905541fd5b05e9bf) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/models/vehicles/car_taxi.glb` | [Negotiator '80 Taxi - Daniel Zhabotinsky](https://sketchfab.com/3d-models/none-436ee962d7ff4397ba1c2d0c7ce998d5) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/models/street/downtown.glb` | [Downtown Buildings Set - Daniel Zhabotinsky](https://sketchfab.com/3d-models/none-7378e7fb9c914c39880d9913a6f4e1d6) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/models/street/neon_vertical.glb` | [Game Ready Japanese Small Vertical Neon Sign - Alex Bes](https://sketchfab.com/3d-models/none-5849c107ecb7472bb1eef028f5b97f0d) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/models/street/motel.glb` | [Neon sign Motel in 3 types - Black vizual](https://sketchfab.com/3d-models/none-794708f56b4e454caec677701781bca0) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/models/street/ramen-stand.glb` | [Ramen Stand – Grab3D](https://grab3d.com/models/buildings/ramen-stand/) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `assets/models/street/noodle-shop-front.glb` | [Noodle Shop Front – Grab3D](https://grab3d.com/models/buildings/noodle-shop-front/) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |

## Waffen, Effekte, Geräusche und Stadt (30.12.2026)

### Eigene Werke (für Neon-Crash erzeugt, Dotty / OpenAI)
- Schildmodell `assets/models/weapons/shield_powerup.glb`
- Die Waffen und Geschosse entstehen im Code (`scripts/weapon_models.gd`, `shaders/`)
- Effekt-Bildfolgen `assets/textures/fx/*.png`
- `countdown_beep.wav`, `go.wav`, `mine_armed.wav`

### Geräusche `assets/sfx/pack2` – CC0 1.0
| Datei | Urheber und Quelle |
|---|---|
| engine_low / mid / high | domasx2, [Racing car engine sound loops](https://opengameart.org/content/racing-car-engine-sound-loops) |
| tire_skid_loop_cc0 | Dorian Clair, [Screeching tires](https://bigsoundbank.com/screeching-tires-1-s2368.html) |
| impact_light / medium / heavy / guardrail | Joseph Sardin ([BigSoundBank](https://bigsoundbank.com)), Dorian Clair, Kenney |
| boost, shield, wheel_click, wheel_win, finish | Kenney ([Sci-Fi Sounds](https://opengameart.org/content/sci-fi-sounds), [Interface Sounds](https://opengameart.org/content/interface-sounds)) |
| emp, shield_hit | Joseph Sardin, faxcorp ([Electricity Pack](https://opengameart.org/content/electricity-game-sound-pack)), Kenney |
| rocket_launch, minigun_loop, laser_fire | Kenney, Sci-Fi Sounds |
| laser_charge | faxcorp, Electricity Pack |
| explosion_close / far | Kenney, Joseph Sardin ([Explosion #1](https://bigsoundbank.com/explosion-1-s1807.html)) |

### Stadtmodelle `assets/models/city`
- [Grab3D](https://grab3d.com/models/) – CC0 1.0: billboard, camera-drone, cardboard-box-stack, construction-barrier, cyberpunk-building, dumpster, grandstand, noodle-shop-front, record-store-front, retro-video-store-front, shipping-container-proz, start-light-gantry, utility-cabinet
- Zuschauer (man-in-hoodie, man-with-backpack, woman-in-denim-jacket, woman-in-tracksuit): [vinish.dev](https://vinish.dev/free-3d-models/casual-people) – [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); im Spiel skaliert und abgedunkelt

### Himmel und Asphalt – Poly Haven, CC0 1.0
- [modern_buildings_night](https://polyhaven.com/a/modern_buildings_night) (Greg Zaal) als `night_city.hdr` (sehr helle Lampen gekappt, sonst grelle Spiegelflecken auf der Straße)
- [asphalt_track](https://polyhaven.com/a/asphalt_track) (Dimitrios Savva), auf 1024 px verkleinert, AO und Rauheit zusammengefasst

## Fahrerbilder

assets/ui/portraits/face_00.png bis face_11.png sind eigene Zeichnungen für Neon-Crash, erzeugt mit tools/make_portraits.py und tools/render_portraits.gd. Keine fremden Vorlagen.
