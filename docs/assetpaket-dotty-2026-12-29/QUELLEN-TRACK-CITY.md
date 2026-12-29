# Track-city CC0 Asset-Paket – 29.12.2026

Alle 12 Dateien sind unveränderte offizielle Download-GLBs. Keine bestehenden Projektdateien berührt. Quellen und Lizenznachweise liegen pro Modell unter sources/. CC0: https://creativecommons.org/publicdomain/zero/1.0/

Grab3D: Prozedurale Blender-Skripte, mit KI-Programmierassistenz; laut Original-Lizenz keine direkte generative KI für Geometrie/Texturen. Mint: KI-generierte Mint-Modeler-Bibliotheksmodelle. Bei den Modellbeschreibungen/Tags keine Rips, NoAI oder andere Spiel-/Filmvorlagen erkannt.

| Datei | Originalquelle / Urheber | Tris | Texturen (max.) | Einsatz / Hinweis |
| --- | --- | ---: | --- | --- |
| `construction-barricade.glb` | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/road-barrier-highway/) | 6460 | 3 × ≤2048 px | Striped barricade with separate warning lamp. |
| `expressway-straight.glb` | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/highway-segment/) | 18864 | 10 × ≤1024 px | Tileable 4-lane 23.6 m road with central guardrail; can be raised as visual deck, use existing procedural supports. |
| `highway-guardrail.glb` | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/highway-guardrail/) | 3236 | 3 × ≤2048 px | 4 m tiled rail segment, can repeat/place along ramps. |
| `lane-traffic-cone.glb` | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/traffic-cone/) | 5968 | 1 × ≤512 px | Lightweight road cone, useful as track hazard or decoration. |
| `modern-led-streetlight.glb` | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/street-light/) | 5280 | 5 × ≤2048 px | Distinct modern street light with emissive LED panel, existing streetlamp preserved. |
| `neon-city-block.glb` | [Mint Modeler (AI-generated library model)](https://mint.gg/free-3d-models/cyberpunk-city-block) | 19590 | 3 × ≤2048 px | Compact skyline diorama, background only; meshes not individually separated. |
| `neon-skyline-tower.glb` | [Mint Modeler (AI-generated library model)](https://mint.gg/free-3d-models/cyberpunk-city-building) | 19616 | 3 × ≤2048 px | Neon skyscraper, different source/model from existing Grab3D cyberpunk building; scaled for scenic background. |
| `parking-multilevel.glb` | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/buildings/parking-garage/) | 18976 | 9 × ≤2048 px | Open 3-deck parking structure with exterior ramp and roof lighting; potential distinctive city landmark. |
| `pedestrian-flyover.glb` | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/buildings/pedestrian-bridge/) | 16457 | 2 × ≤1024 px | 20 m span road crossing with access stairs and lights; decorative above circuit, contains its own street tile. |
| `road-signs.glb` | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/traffic-sign-set/) | 10060 | 20 × ≤1536 px | Five road signs as separate meshes; convert to fictional variants if desired. |
| `traffic-signal.glb` | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/city/traffic-light/) | 8380 | 3 × ≤2048 px | Separate red, amber, green lens meshes with emissive materials. |
| `tunnel-portal.glb` | [Grab3D (procedural Blender script, AI-assisted programming per provider)](https://grab3d.com/models/buildings/tunnel-entrance/) | 9692 | 3 × ≤2048 px | 24 m wide portal including 8 m closed tube; use as scenic entrance or remove dark back closure for actual through traffic. |

Für Android exakt skalieren, dekorative Module vom bestehenden Fahrbahn-Collider trennen, wiederholte Objekte über Instancing/MultiMesh. Tunnel-GLB hat dunkle Rückwand; nicht blind als durchfahrbaren Tunnel verwenden. Ampel/Schilder sind separate Meshes, erlauben individualisierte Verwendung. Mints Maßstab ist nicht in realen Metern eingerichtet; bewusst keine Skalierung oder Kollisionsänderung vorgenommen.

## Prüfung

Alle 12 GLBs in isoliertem Godot 4.7.2-Projekt importiert (Exit 0), als PackedScene instanziiert und nichtleere Meshes / AABB verifiziert (12 PASS, Exit 0). Kein Fehler/Warnung im Importprotokoll. Prüfsummen und gemessene Dimensionen: VERIFICATION.json / SHA256SUMS. Originale blieben unverändert. Kein Gameplay-Test oder Kollisionstest.
