# Neon Crash - Materialerweiterung 29.12.2026

10 neue PBR-Sets (CC0 1.0) und drei eigene, projektbezogene Neon-Billboardgrafiken. Keine vorhandene Datei ersetzt. Die alten Asphalt-, Beton-, Metall-, Container-, Corrugated- und Billboard-Dateien sind unberührt.

Die offiziellen Assetseiten/Metadaten und Lizenztexte wurden geprüft. Keine Rip-, fremde Spiel- oder NoAI-Kennzeichnung gefunden.
ambientCG: https://docs.ambientcg.com/license/ - CC0 erlaubt explizit auch Rohdateien und kommerzielle Nutzung im Spiel.
Poly Haven: https://polyhaven.com/license - CC0.

## Materialsets

| Asset / Autor | Quelle | Nutzung | Pixel | Dateien |
|---|---|---|---|---|
| Asphalt024C / ambientCG (Lennart Demes) | https://ambientcg.com/a/Asphalt024C | cracked wet asphalt | 1024x1024 | wet_asphalt_cracked_ao.jpg, wet_asphalt_cracked_albedo.jpg, wet_asphalt_cracked_normal.jpg, wet_asphalt_cracked_roughness.jpg, wet_asphalt_cracked_arm.png |
| Asphalt025C / ambientCG (Lennart Demes) | https://ambientcg.com/a/Asphalt025C | wet dark rain asphalt | 2048x2048 | wet_asphalt_dark_ao.jpg, wet_asphalt_dark_albedo.jpg, wet_asphalt_dark_normal.jpg, wet_asphalt_dark_roughness.jpg, wet_asphalt_dark_arm.png |
| Facade021A / ambientCG (Lennart Demes) | https://ambientcg.com/a/Facade021A | black skyscraper facade with emissive windows | 2048x2048 | tower_facade_glass_ao.png, tower_facade_glass_albedo.png, tower_facade_glass_emission.png, tower_facade_glass_metallic.png, tower_facade_glass_normal.png, tower_facade_glass_roughness.png, tower_facade_glass_arm.png |
| Metal011 / ambientCG (Lennart Demes) | https://ambientcg.com/a/Metal011 | brushed / scratched silver steel | 1024x1024 | brushed_guardrail_steel_albedo.jpg, brushed_guardrail_steel_metallic.jpg, brushed_guardrail_steel_normal.jpg, brushed_guardrail_steel_roughness.jpg, brushed_guardrail_steel_arm.png |
| RoadLines003 / ambientCG (Lennart Demes) | https://ambientcg.com/a/RoadLines003 | continuous road edge line, with opacity | 256x1024 | lane_edge_marking_ao.png, lane_edge_marking_albedo.png, lane_edge_marking_normal.png, lane_edge_marking_opacity.png, lane_edge_marking_roughness.png, lane_edge_marking_arm.png, lane_edge_marking_decal.png |
| RoadLines013 / ambientCG (Lennart Demes) | https://ambientcg.com/a/RoadLines013 | white directional arrow, with opacity | 1024x1024 | straight_arrow_marking_albedo.png, straight_arrow_marking_normal.png, straight_arrow_marking_opacity.png, straight_arrow_marking_roughness.png, straight_arrow_marking_arm.png, straight_arrow_marking_decal.png |
| Sign031A / ambientCG (Lennart Demes) | https://ambientcg.com/a/Sign031A | reflective black-yellow safety sign sheet | 1024x1024 | hazard_chevron_albedo.jpg, hazard_chevron_metallic.jpg, hazard_chevron_normal.jpg, hazard_chevron_roughness.jpg, hazard_chevron_arm.png |
| asphalt_track / Dimitrios Savva (All) | https://polyhaven.com/a/asphalt_track | racing speedway tarmac variation; dry basis for existing wet shader | 2048x2048 | asphalt_race_track_albedo.jpg, asphalt_race_track_normal.jpg, asphalt_race_track_arm.jpg |
| concrete_panels / Amal Kumar (All) | https://polyhaven.com/a/concrete_panels | weathered concrete underpass and bridge panels | 1024x1024 | bridge_concrete_panels_albedo.jpg, bridge_concrete_panels_normal.jpg, bridge_concrete_panels_arm.jpg |
| metal_grate_rusty / Rob Tuytel (Processing), Dimitrios Savva (Photography) | https://polyhaven.com/a/metal_grate_rusty | drainage grate / manhole industrial details | 1024x1024 | drainage_grate_rusty_albedo.jpg, drainage_grate_rusty_normal.jpg, drainage_grate_rusty_arm.jpg |

## Zusätzliche Billboards (eigene Grafiken)

- billboard_night_sector.png: eine cyanfarbene Expressway-Anzeige.
- billboard_ion_grid.png: gelbe Neon-Energiewerbung.
- billboard_vector_lane.png: magenta-farbene Werkstattwerbung.
Alle 1024x512, lesbar und optisch geprüft; originale Geometrie, Texte und abstrakte Symbole, keine fremden Bilder oder Logos. PNGs können als Albedo und Emissionstextur verwendet werden.

## Verwendung in Godot

- Albedo ist sRGB; OpenGL-Normalmaps sind für Godot geeignet. ARM: R=AO, G=Roughness, B=Metallic, jeweils linear. Wo keine AO-/Metalness-Map existierte, wurde weiss/schwarz neutral eingesetzt. ARM-Kanäle gegen Quelldateien geprüft.
- Die zwei Markierungen besitzen _decal.png als RGBA mit Alpha aus dem Original-Opacity-Kanal. Lane-edge ist absichtlich 256x1024 (langes Format); der Richtungspfeil 1024x1024.
- Nassasphalt ist ein eigener PBR-Quellsatz mit nasser Roughness. Bitte nicht zwangsweise mit dem alten Wet-Shader doppelt abdunkeln; Shader entsprechend abstimmen.
- Tower-Fassade liefert eine zusätzliche Emissionstextur für Hintergrundgebäude; Emissionsintensität/Farbe in Godot an Tages-/Nacht-Licht anpassen.
- Zusätzliche Einzelkanäle zu ARM können als alternative Materialbelegung genutzt werden, sind aber optional. Es wurden für diese Aufgabe nur Bilder extrahiert, keine Blend-/USD-/Materialdateien ins Projekt importiert.

## Verifikation

Alle 52 PNG/JPG-Dateien als Bild dekodiert und per ffprobe auf Format/Auflösung geprüft. Poly-Haven-Rohmaterialien entsprechen dem vom Hersteller veröffentlichten MD5. AmbientCG-Archive CRC-geprüft. SHA256 für alle Bilder in SHA256SUMS.txt, vollständige Einzeldatei-/Quellenübersicht in manifest.json.
