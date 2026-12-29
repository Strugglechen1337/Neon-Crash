# Neon-Crash Fahrzeugpaket A – 29.12.2026

## Bevorzugte realistische Modelle (3 GLB, keine Aenderung der Originaldateien)

CC0 1.0 Universal: https://creativecommons.org/publicdomain/zero/1.0/
Urheber/Hersteller: Mint Modeler; Anbieter nennt die Dateien eigene KI-generierte Modelle und wendet CC0 auf Modell und Texturen an. Quellen und generische Fahrzeugbeschreibungen geprueft: kein Rip, Spielebezug als Quelle, NoAI-Verbot oder echte Marke angegeben. Kein Login und kein Kauf. Sichtpruefung der publizierten, aus den GLB-Dateien gerenderten Vorschaubilder: keine sichtbaren Markenlogos.
Die GLB sind ungeriggt; pro Fahrzeug ein Mesh und ein Material mit drei eingebetteten PBR-Texturen. Originalmasstab knapp 1,9 m Laenge; fuer Spiel gleichfoermig ca. 1,8–2,1-fach skalieren (3,4–4,0 m). Reifen nicht getrennt animierbar. Der Codex-Chat kann die Achsenausrichtung und Bodenlage nach Bedarf korrigieren.

### drift-racer.glb
- Quelle: https://mint.gg/free-3d-models/widebody-drift-car
- Direktdatei: https://cdn.mint.gg/owned-artifacts/b255034d832e54d1cdb057d70f2b2f2e5be4914e26770cdd47d9ff21068e3907
- GLB 2.0. 18.392 Dreiecke. 3 eingebettete Texturen. 2.019.664 Bytes
- SHA256: 1fa3ebb08620bd97eb53c7bc80dc301d623b0a78e91cca2136fd7e5e0087dc14

### gt-racer.glb
- Quelle: https://mint.gg/free-3d-models/gt-race-car
- Direktdatei: https://cdn.mint.gg/owned-artifacts/5fd14cf8dd82a15b4716da69bd19d70293fa63db75b1f017f960e8b5439fff87
- GLB 2.0. 18.848 Dreiecke. 3 eingebettete Texturen. 1.940.860 Bytes
- SHA256: ff0e464063e3d5a47b099427b4c2d5cc4cffbe0844335340d612b1475a3eb34a

### speed-racer.glb
- Quelle: https://mint.gg/free-3d-models/electric-hypercar
- Direktdatei: https://cdn.mint.gg/owned-artifacts/1495d1869e98c9a1b51583a08fd4453417ec7c2b292acb8b7b286ff43016f111
- GLB 2.0. 19.330 Dreiecke. 3 eingebettete Texturen. 1.530.680 Bytes
- SHA256: 9bace58a8a328a121f97b7ed231571a6e73b50161a1b52c2146e2519e7bf9216

## Alternative Modelle mit getrennten Rad-Me​shes

Hersteller: Grab3D, CC0 1.0. Offizielle Lizenz und Herkunftsmanifest je Unterordner; prozedural mit Blender-Skripten erstellt, KI-assistierter Code, keine direkt KI-generierte Geometrie/Textur. Stil deutlich spielzeughafter, aber 4 einzeln bewegliche Radobjekte und 2K PBR.

### drift-racer-alt/drift-racer-alt.glb
- Quelle: https://grab3d.com/models/vehicles/1990s-sports-car/
- Direktdatei: https://grab3d.com/dl/1990s-sports-car/1990s-sports-car.glb
- 16,983 Dreiecke; 2048px; geliefert 1.875 x 4.418 x 1.230 m; 4 getrennte Raeder; Originaldatei 1,132,192 Bytes
- SHA256: d42cbc1c71c7d6c91b85315196f8633ad0053de465377d46c7af3c7982e6fa51

### gt-racer-alt/gt-racer-alt.glb
- Quelle: https://grab3d.com/models/vehicles/sports-car/
- Direktdatei: https://grab3d.com/dl/sports-car/sports-car.glb
- 34,763 Dreiecke; 2048px; geliefert 1.968 x 4.378 x 1.219 m; 4 getrennte Raeder; Originaldatei 1,551,344 Bytes
- SHA256: 0bcd58581de6982f9cb3f1bf64140b2cf53c8c3d91bddecd9fe71cc8354cabe9

### speed-racer-alt/speed-racer-alt.glb
- Quelle: https://grab3d.com/models/vehicles/1980s-sports-car/
- Direktdatei: https://grab3d.com/dl/1980s-sports-car/1980s-sports-car.glb
- 18,905 Dreiecke; 2048px; geliefert 1.826 x 4.416 x 1.230 m; 4 getrennte Raeder; Originaldatei 1,217,424 Bytes
- SHA256: 97eec0fb81cc33222da4c641fa80661ff615fe6b2e99cfd9f5adb98f096edda2

## Hinweise fuer Codex
- Hauptwunsch: realistische Mint-Modelle; separat geriggte Grab3D nur als Alternativen.
- Die gelieferten Quellen erlauben kommerzielle Nutzung, Bearbeitung und Weitergabe. Fremdmarken wurden nicht bewusst nachgebildet.
- Originalstatus: Alle GLBs unangetastet; weder alte Projektmodelle noch aktiver Git-Checkout veraendert.

## Verifikation in Godot 4.7.2
Isolierte Import-Probe und PackedScene-Instanziierung fuer 6/6 GLB-Dateien mit Exitcode 0; keine Fehler im erneuten, korrekten Testlauf nach deferred Tree-Initialisierung. Dateien enthalten eingebettete Texturen. Bounds im nativen Godot-Koordinatensystem:
- drift-racer: 0.920 x 0.594 x 1.898 m, minY -0.2965 (zentriert, muss angehoben werden).
- gt-racer: 0.866 x 0.532 x 1.881 m, minY -0.2672.
- speed-racer: 0.873 x 0.480 x 1.904 m, minY -0.2394.
- drift-racer-alt: 1.875 x 1.230 x 4.418 m, minY 0.
- gt-racer-alt: 1.968 x 1.219 x 4.378 m, minY 0.
- speed-racer-alt: 1.826 x 1.230 x 4.416 m, minY 0.
Die Ausrichtung der Front ist bei Mint-Originalen nicht bestaetigt (Codex soll pruefen); Originaldateien bleiben fuer die spaetere Integration unveraendert. Kein Gameplay-Test.
Visuell gepruefte offizielle Vorschaubilder: official-preview-grid.jpg (oben Mint, unten Grab3D); die drei Mint-Fahrzeuge sind deutlich realistischer und entsprechen der gewuenschten optischen Richtung. Vorschau-/Quellmaterial nicht ungefragt ins Game exportieren.
