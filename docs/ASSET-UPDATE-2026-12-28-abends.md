# Neon-Crash – Asset-Lieferung 28.12.2026 (abends)

## 10 neue Streckenmodelle – bereits im Projekt

Alle Original-GLBs befinden sich in `assets/models/props/`. GLB-2.0-Struktur, Dateigröße, SHA256, eingebettete Texturen und Lizenz geprüft. Godot 4.7.2: isolierter Headless-Import Exit 0, alle zehn als PackedScene instanziiert, Exit 0. Noch keine Streckenplatzierung, Ausrichtung, Maßstab-Anpassung oder Gameplay-/GPU-Tests vorgenommen.

| Datei | Dreiecke | Quelle / Urheber | Lizenz |
| --- | ---: | --- | --- |
| building_cyber_1.glb | 17.588 | [Grab3D Cyberpunk Building](https://grab3d.com/models/sci-fi/cyberpunk-building/) | CC0 |
| building_cyber_2.glb | 39.492 | [Grab3D Retro Video Store Front](https://grab3d.com/models/buildings/retro-video-store-front/) | CC0 |
| building_industrial.glb | 32.456 | [Grab3D Warehouse](https://grab3d.com/models/buildings/warehouse/) | CC0 |
| crane.glb | 19.456 | [Mint Modeler Port Container Crane](https://mint.gg/free-3d-models/port-container-crane) | CC0 |
| container.glb | 4.208 | [Grab3D Shipping Container](https://grab3d.com/models/city/shipping-container-proz/) | CC0 |
| neon_sign_1.glb | 15.988 | [Grab3D Neon Sign](https://grab3d.com/models/city/neon-sign/) | CC0 |
| neon_sign_2.glb | 14.932 | [Grab3D Motel Sign Pole](https://grab3d.com/models/city/motel-sign-pole/) | CC0 |
| vending_machine.glb | 19.850 | [Mint Outdoor Vending Machine](https://mint.gg/free-3d-models/outdoor-vending-machine) | CC0 |
| overpass.glb | 19.756 | [Mint Flyover Bridge](https://mint.gg/free-3d-models/flyover-bridge) | CC0 |
| drone_cargo.glb | 19.428 | [Mint Delivery Drone](https://mint.gg/free-3d-models/package-delivery-drone) | CC0 |

Die Grab3D-Modelle sind laut Anbieter prozedural von Blender-Skripten erstellt (KI-Coding-Assistenz, keine direkt generativ erzeugte Geometrie/Textur); Mint-Bibliotheksmodelle sind vom Mint Modeler KI-generiert. Alle Objektquellen ausdrücklich CC0 1.0; keine Rip-, NoAI- oder fremden Spiel-/Filmvorlagen-Hinweise festgestellt. Maßstab beim Import beachten: besonders Kran und Überführung müssen skaliert werden. Container bewusst knapp unter Soll-Polygonbudget, realistische Form. Gebäude und beide Neon-Schilder haben Emission; Automat braucht ggf. zusätzlichen Neonakzent. Drohne ist statisch, ohne Rig. Einfache Kollisionsgeometrie bevorzugen.

## Fahrzeuge: vorhandene sechs bleiben im Projekt

Der heutige Checkout enthielt bereits sechs freie, auf Maßstab/Ausrichtung gebrachte Fahrzeuge aus der Mint-Bibliothek. Doppelte Quelldownloads sind keine Verbesserung. Keine bestehende, funktionierende Fahrzeugdatei überschrieben.

**Zwei zusätzlich heruntergeladene und in Godot erfolgreiche Alternativen**, separat unter:

`D:\projekt\Neon-Crash-Assetpaket-2026-12-28-2014\vehicles-ready-alternatives\`

- `hazard-alt-vintage-taxi.glb`: [Vintage Yellow Taxi](https://mint.gg/free-3d-models/vintage-yellow-taxi), Mint Modeler, CC0 1.0, 19.342 Tris. Alternative Retro-Optik; kein garantierter Detailgewinn.
- `express-alt-auto-rickshaw.glb`: [Cargo Auto Rickshaw](https://mint.gg/free-3d-models/cargo-auto-rickshaw), Mint Modeler, CC0 1.0, 19.072 Tris. Geschlossene Kabine mit Ladefläche; Alternative, kein garantierter Qualitätsgewinn.

**Dritter Download, nicht direkt einsetzen:** `dotty-vehicles-1\rambot-alt-tevy-forklift.glb` aus demselben Paket: [Tevy Forklift](https://tevy.dev/models/forklift), CC0 1.0, 35.888 Tris, 15 bewegliche Teile. Native Godot-4.7.2-Importprüfung fehlgeschlagen (EXT_meshopt_compression/KHR_mesh_quantization), Blender-5.2.3-Import ebenfalls fehlgeschlagen (KHR_texture_basisu). Nur mit separater Dekodierung/Konvertierung erneut prüfen. Aktuellen Ram-Bot behalten.

## Geprüfte Sketchfab-Kandidaten – nur Links, nicht heruntergeladen

Der vorhandene Sketchfab-Browserzugang ließ die Downloads/Seitenprüfung nicht verlässlich zu. Keine Umgehung. Im Web sichtbare Modellbeschreibung/Tags und Lizenz geprüft; vor tatsächlichem Download aktuelle Lizenz/Tags nochmals verifizieren und bei Nutzung vollständige CC-BY-Credits anlegen.

- Kusanagi oder Chopper: [Sci-Fi Futuristic Motorbike – cjmitchell](https://sketchfab.com/3d-models/sci-fi-futuristic-motorbike-6b18ab5811f947c0b88efade112ebc08), CC BY, 207,2k Tris, starke Optimierung nötig; keine bestätigte bessere 10–50k-Alternative gefunden.
- Hazard: [Taxi 1 – solid3DDD](https://sketchfab.com/3d-models/taxi-1-5fc4effcf14b4ae4b990e04a83abedb5), CC BY, 18k Tris.
- Ram-Bot: [ForkLift GameReady – Mathieu Godard](https://sketchfab.com/3d-models/forklift-gameready-31c9702da6a04f4eb534fe83cf135c13), CC BY, 17,7k Tris.
- Express: [Low Poly AutoRickshaw – Nirmal Justin](https://sketchfab.com/3d-models/low-poly-autorickshaw-aka-tuktuk-c7c87455ad014b3f9fc8c9fb2d164a61), CC BY, Modell/Geometrie erst nach Download prüfen.
- Rebel: [Retro Car / CyberPunk Car – The_Highlight](https://sketchfab.com/3d-models/retro-car-cyberpunk-car-low-poly-free-d290cdf61ef14a389b4a9968dad7286c), CC BY, 27,5k Tris.

## Dokumentation und Prüfdetails

`QUELLEN.md` enthält die Credits der zehn tatsächlich im Projekt hinzugefügten Modelle. Das separat abgelegte Paket enthält vollständige Quellenlisten, Lizenzbelege und geprüft heruntergeladene Originale. Unklare, doppelte oder ungeeignete Vergleichsmodelle nicht importieren. Godot-Prüfprotokolle: `D:\Temp\Dotty-NeonCrash-verify-20261228-201927\` (isoliertes Prüfprojekt, nicht Produktionscheckout). Keine Git-Pushes oder Releaseänderungen vorgenommen.
