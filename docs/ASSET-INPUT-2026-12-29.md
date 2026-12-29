# Neon-Crash: Asset-Paket 29.12.2026 (Dotty)

**Für den aktiven Codex-Chat „Neon-Crash visuell aufwerten“:** Alle Dateien liegen direkt im aktuellen lokalen Checkout. Keine vorhandenen Assets oder Gameplay-Skripte wurden überschrieben. Noch nicht in die Spielszenen integriert; Git-Commit/Push bewusst nicht ausgeführt.

## Priorität 1: neues Arcade-Roster

Sechs realistische, generische GLB2.0-Originalmodelle, CC0 1.0, Anbieter Mint Modeler (KI-generierte Bibliotheksmodelle). 3 eingebettete 2K-PBR-Texturen pro Fahrzeug, 1 statisches Mesh, Räder nicht separat animierbar. Alle 6 bestanden den Godot-4.7.2-Import und PackedScene-Instanziierung. Kein automatischer Wechsel der bisherigen Fahrzeuge. Originale rund 1,9 m lang; für das Spiel skalieren, Front nach -Z, Boden Y=0, Ziel 3–4 m. Orientierung bei den Mint-Originalen nicht als bestätigt annehmen. Eigene Neon-Crash-Lackierung/Emissive-Details und ggf. eigene Rad-Meshes ergänzen. Für den SUV empfiehlt sich Austausch der fiktiven Team-Schriftzüge im eigenen Design; keine erkennbaren realen Marken festgestellt. Keine Fremd-Spielmodelle übernommen.

| Datei in assets/models/vehicles/ | Tris | Quellmodell |
|---|---:|---|
| drift-racer.glb | 18,392 | [Mint](https://mint.gg/free-3d-models/widebody-drift-car) |
| gt-racer.glb | 18,848 | [Mint](https://mint.gg/free-3d-models/gt-race-car) |
| speed-racer.glb | 19,330 | [Mint](https://mint.gg/free-3d-models/electric-hypercar) |
| ram-racer.glb | 19,978 | [Rally Raid SUV](https://mint.gg/free-3d-models/rally-raid-suv) |
| turbo-racer.glb | 19,054 | [2000s Sport Compact Car](https://mint.gg/free-3d-models/2000s-sport-compact-car) |
| cyber-buggy.glb | 19,052 | [Dune Buggy](https://mint.gg/free-3d-models/orange-dune-buggy) |


**Drei Varianten mit getrennten Radobjekten** in assets/models/vehicles/alternativen_20261229/ (Grab3D, CC0; prozeduraler Blender-Code, KI-assistiert laut Hersteller). Drift 16.983, GT 34.763 (vor Android-Einsatz reduzieren), Speed 18.905 Tris, mit 2K-PBR. Originalmaß ca. 4,4 m. Optisch stylisierter als Mint; optional für animierte Räder. Import und Instanziierung ebenfalls separat bestanden.

## Priorität 2: Stadt/Autobahn

12 neue GLBs in assets/models/props/, alle CC0 und Godot-4.7.2-Import/Scene-Instanziierung bestanden. Maßstab vor Platzierung überprüfen; die Mint-Gebäude müssen vergrößert werden. Bestehende Fahrbahn/Physik beibehalten, erst visuell platzieren. Die separate Tunnel-Rückwand ist als Deko gedacht; für Durchfahrt entfernen/anpassen. Das längs kachelbare Highway-Modul kann auf bestehende prozedurale Stützen gesetzt werden. Separate Rampenmodelle wurden nicht übernommen (nicht zuverlässig importierbar oder Dateigröße/Geometrie nicht wie beschrieben).

| Datei | Tris | Quelle |
|---|---:|---|
| construction-barricade.glb | 6,460 | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/road-barrier-highway/) |
| expressway-straight.glb | 18,864 | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/highway-segment/) |
| highway-guardrail.glb | 3,236 | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/highway-guardrail/) |
| lane-traffic-cone.glb | 5,968 | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/traffic-cone/) |
| modern-led-streetlight.glb | 5,280 | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/street-light/) |
| neon-city-block.glb | 19,590 | [Mint Modeler (AI-generated library model)](https://mint.gg/free-3d-models/cyberpunk-city-block) |
| neon-skyline-tower.glb | 19,616 | [Mint Modeler (AI-generated library model)](https://mint.gg/free-3d-models/cyberpunk-city-building) |
| parking-multilevel.glb | 18,976 | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/buildings/parking-garage/) |
| pedestrian-flyover.glb | 16,457 | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/buildings/pedestrian-bridge/) |
| road-signs.glb | 10,060 | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/traffic-sign-set/) |
| traffic-signal.glb | 8,380 | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/traffic-light/) |
| tunnel-portal.glb | 9,692 | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/buildings/tunnel-entrance/) |


## Priorität 3: Oberflächen und Reklame

assets/textures/arcade_pack_20261229/: 52 PNG/JPG, 10 CC0-PBR-Sets und drei neue eigene Werbetafeln. Nasser Asphalt (zwei Varianten), Rennasphalt, Brückenbeton, gebürsteter Stahl, Drainagegitter, reflektierende Warnstreifen, emissive Glasfassade, Richtungspfeil und Fahrbahnrand-Decals. Benutze primär Albedo + Normal + ARM (R=AO, G=Roughness, B=Metallic), Emission bei Fassaden und RGBA-Decals bei Markierungen. Zusatzkanäle sind optional; für Mobile nach Bedarf auf 1K reduzieren. Alle 52 Bilder vollständig dekodiert (ffprobe/ffmpeg) und individuelle Prüfsummen validiert. Kein vollständiger Gameplay-/Android-Performance-Test durchgeführt.

Billboards: billboard_night_sector.png, billboard_ion_grid.png, billboard_vector_lane.png (je 1024×512, eigene fiktive Grafikmotive).

## Priorität 4: VFX und Motoren-/Drift-Sounds

assets/textures/arcade_fx_20261229/: 22 Kenney-Partikel-PNGs, 2 Reifenspur-Decals (24 PNG insgesamt). Kenney-Texturen haben Alpha, als Partikel für Flammen, Funken, Rauch, Flares, Schilde/EMP und Regenspritzer einfärben/animieren. Zwei echte, CC0-Reifenspur-PNGs als Decals.

assets/sfx/arcade_pack_20261229/: 6 CC0 Motor-Loop-WAV in unterschiedlichen Tonhöhen, 2 CC0 Reifengeräusch-OGG. Keine neuen Musikstücke und keine Änderung an bisherigen Boost/Crash/Hack/Shield/Start-SFX. Pitch und Übergänge im Godot-Mixer auf Geschwindigkeit abstimmen. Vollständig dekodiert; 32/32 VFX-/Audio-Ressourcen im isolierten Godot-4.7.2-ResourceLoader-Test geladen. Kein eigenes Regenspritzer-Flipbook, nutze getönten Rauch und kurze Traces. Tatsächlich nahtlosen Loop im Spiel prüfen, keine Behauptung, dass Geräusche bereits eingebaut sind.

## Lizenz-/Prüfnachweise

Alle Fremdquellen CC0 laut jeweiligem Anbieter (einzelne Quelle, Autor und SHA256 in den Manifesten). Eigene Billboards projektbezogen erstellt; keine fremden Bilder, Marken oder Schriftdateien verteilt. Lizenz und Herkunft dokumentiert, aber keine unabhängige Garantie über Drittrechte. Bitte vor Veröffentlichung eigene Fahrzeug-Livery verwenden und Credits bei der tatsächlichen Integration konsistent halten.

- [Fahrzeuge A](assetpaket-dotty-2026-12-29/QUELLEN-vehicles-a.md), [Fahrzeuge B](assetpaket-dotty-2026-12-29/LIZENZEN-FAHRZEUGE-B.md)
- [Streckenobjekte](assetpaket-dotty-2026-12-29/QUELLEN-TRACK-CITY.md)
- [Materialien](assetpaket-dotty-2026-12-29/LIZENZEN-MATERIALIEN.md)
- [VFX/Audio-Quellen](assetpaket-dotty-2026-12-29/QUELLEN-EFFEKTE.md), [Manifest](assetpaket-dotty-2026-12-29/effects-manifest.json), Lizenzbelege im Unterordner effects-licenses.
- [SHA256 aller 105 Asset-Dateien](assetpaket-dotty-2026-12-29/SHA256SUMS-105-ASSETS.txt), [Godot-Importtest 18/18](assetpaket-dotty-2026-12-29/godot-validation-18-models.txt); 3 Grab3D-Fahrzeugalternativen separat geprüft.

**Nächster Schritt für Codex:** sechs Rennwagen zuordnen und Maßstab/Ausrichtung anpassen, mit Testszene visualisieren, anschließend Stadt-/Materialpaket schrittweise einbauen und Android- sowie PC-Performance prüfen. Bestehende Rennphysik, alte Basis-Assets und lokale Streckengenerator-Änderungen erhalten.
