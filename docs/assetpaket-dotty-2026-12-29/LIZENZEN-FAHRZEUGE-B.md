# Neue Arcade-Fahrzeuge: RAM, TURBO, BUGGY

Quelle: offizielle Mint-Modellseiten, Lizenz CC0 1.0 Universal (https://creativecommons.org/publicdomain/zero/1.0/). Anbieter kennzeichnet diese drei Modelle als Mint-Modeler-generierte Originale (KI-generiert); die Seiten erlauben kommerzielle Nutzung, Bearbeitung und Weitergabe einschließlich eingebetteter Texturen. Keine Rips, anderen Spielquellen, Marken- oder NoAI-Hinweise in den Modellbeschreibungen. Keine klar erkennbaren realen Marken im visuellen Check der Anbieter-Renderings; SUV hat laut Seite fiktive Team-Decals. Keine Garantie über unabhängige Drittrechte.

Volle original GLB-Dateien, jeweils 1 statisches Mesh, drei 2048x2048-PBR-Texturen (diffuse, normal, ORM), keine separate Radanimation. Unveränderte Originale. Keine Drivable-Pakete/Anmeldung/Käufe; Codex normiert Ausrichtung und Maße. Die tatsächlichen Bounds sind mittig um Ursprung; Fahrzeugboden muss auf y=0 gebracht werden.

Prüfung: GLB2 Header/Gesamtlänge, Dreieckszahl, alle Bilder in GLB-BufferViews, Bilddimensionen, SHA256; Blender 5.2.3 LTS importiert alle drei erfolgreich, 1 Mesh und drei gepackte 2K-Texturen je. Visuelle Hersteller-Vorschau der herunterladbaren Modelle geprüft; kein eigener Spielszenentest.

| Datei | Modell/Quelle | Tris | Bytes | Bounding-Box X/Y/Z (m) | Lizenz |
|---|---|---:|---:|---|---|
| ram-racer.glb | [Rally Raid SUV](https://mint.gg/free-3d-models/rally-raid-suv) | 19978 | 2163272 | [0.8673, 0.9532, 1.8912] | CC0 1.0 |
| turbo-racer.glb | [2000s Sport Compact Car](https://mint.gg/free-3d-models/2000s-sport-compact-car) | 19054 | 2078568 | [0.8282, 0.6221, 1.9058] | CC0 1.0 |
| cyber-buggy.glb | [Dune Buggy](https://mint.gg/free-3d-models/orange-dune-buggy) | 19052 | 2122536 | [1.2669, 0.8654, 1.89] | CC0 1.0 |

## Download-Nachweise und Prüfsummen

Siehe vehicle-manifest.json sowie SHA256SUMS.txt. Quell-HTML und Preview-Dateien sind reine Nachweise und gehören nicht in die Godot-Assets.
## Detaillierte Sichtprüfung der tatsächlichen Albedo-Maps

Die drei 2048er Albedo-Maps wurden direkt aus den GLB-BIN-BufferViews entnommen und in voller Auflösung begutachtet. RAM: mehrere unleserliche / pseudoalphabetische Schriftzüge und geometrische Sponsor-like-Dekore; Mint bezeichnet die Team-Aufkleber explizit als fiktiv. Keine klar identifizierbare reale Marke festgestellt. Empfehlung: Für die kommerzielle Veröffentlichung die mehrdeutigen Pseudo-Schriftzüge im neuen Neon-Crash-Livery ohnehin mit eigenen fiktiven Teamgrafiken ersetzen. TURBO: gleichmäßiger gelber Lack ohne erkennbare Sponsorenlogos oder Schriftzüge; kleiner nicht identifizierbarer Punkt/Badge auf Haube, bei Bedarf in eigener Lackierung neutralisieren. BUGGY: orange/graue Materialien ohne sichtbare Schriftzüge. Quelltexture-Inspektionsbilder liegen als reine Prüfnachweise bei; nicht ins Projekt übernehmen.
