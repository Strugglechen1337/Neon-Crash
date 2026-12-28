# Neon-Crash – Asset-Paket 28.12.2026

23 neue bzw. ersetzte Assets an den vereinbarten Pfaden. Alle können im Projekt verwendet und bearbeitet werden. Keine Spiel-Rips oder Fremdsamples. Siehe QUELLEN.md für Herkunft und Lizenzangaben.

## Fahrzeuge – assets/models/vehicles
Die 6 bestehenden Neon-Crash-Originalmodelle wurden detailliert weiterentwickelt. GLB 2.0, Y-Up, Front -Z, Unterkante Y=0, Länge 3,25 m, 6–7 eigene eingebettete 512×512-Oberflächentexturen pro Modell, 8–10 Materialgruppen (Batching). Stil bewusst stylisiert und mobile-freundlich, nicht fotorealistisch.

| Datei | Dreiecke | Details |
|---|---:|---|
| kusanagi.glb | 8.204 | Fahrer, Rahmenmechanik, Steuerung, Kühler, Reifenprofile |
| hazard.glb | 5.348 | Hover-Cab, Türfugen, Spiegel, Schachbrett-Akzente, Pods |
| rambot.glb | 12.180 | Stapler-Hydraulik, Gitter, Motorabdeckung, Arbeitsplatz |
| prowler.glb | 7.336 | Cruiser mit offenem Motor, Federung und Neonfelgen |
| express.glb | 10.996 | Cargo-Trike, verstärkte Ladung und Triebwerksringe |
| rebel.glb | 11.984 | Kart mit Lenkern, Dämpfern, Seitenpanzern und Sitz |

VehicleVisual lädt die sechs GLBs bereits anhand der IDs. Fahrzeugverhalten, Collision und Game-Balance unverändert. Sicht- und Fahrtest im Spiel ausstehend.

## Props – assets/models/props
| Datei | Abmessungen X × Y × Z (m) | Dreiecke |
|---|---|---:|
| market_stall.glb | 4,52 × 3,74 × 3,06 | 8.168 |
| monorail.glb | 26,00 × 7,64 × 2,72 | 7.592 |
| transport_drone.glb | 3,44 × 1,11 × 1,92 | 4.704 |
| checkpoint_arch.glb | 24,55 × 6,89 × 1,65 | 4.768 |

GLB 2.0, selbstenthalten, PBR-Farbmaterialien und Emission, keine externen Texturdateien. Y-Up, 1 Einheit = 1 m. Marktfront -Z, Boden aller statischen Props bei Y=0. Monorail verläuft entlang X; Tor spannt über X bei Fahrtrichtung -Z. Basisauslegung für 22 m Fahrbahn, bei anderen Breiten X-Skalierung und Pfeilerabstand prüfen. Zivile Cargo-Drohne um Ursprung zentriert; bestehender Spawn Y=1,35 m passt. Modelle sind rein visuell ohne eigene Kollisionen/Animationen.

**Noch zu integrieren:** TrackBuilder nutzt weiterhin prozedurale Arch-/Drone-Fallbacks. Vier neue GLBs sind bereit zum Einbau. Kollisionen, Ausrichtung, Platzierung und Animationen müssen in der Szene getestet werden.

## Billboards – assets/textures
Drei eigene 1024×512-PNGs: NEON CRASH / Night Racing, Ramen After Dark, Caution Checkpoint. Seitenverhältnis 2:1, passend zu bestehenden Meshes.

## Audio
- 6 SFX in assets/sfx, mono PCM16, 48 kHz, 0,145–0,480 s, ohne Clipping. scripts/sfx.gd lädt passende WAVs bereits automatisch.
- 4 eigenständige Synthwave-Tracks in assets/music, Stereo Ogg Vorbis, 44,1 kHz, 48 Takte je Track, 80–115,2 s. Loop-Enden geprüft; Importparameter loop=true, loop_offset=0.
- **Bestehender Bug:** In scripts/sfx.gd folgt nach dem bedingungslosen return fallback in _load_or() die Initialisierung von _music_player und _engine_player. Diese ist unerreichbar; beide bleiben null. Block ans Ende von _ready() verschieben und Wiedergabe im nicht-headless Spiel testen. Die Asset-Bereitstellung ändert keinen Gameplay-Code.

## Validierung
- Isoliertes Godot-4.7.2-Projekt: 23/23 Ressourcen erfolgreich geladen; alle 10 GLB-PackedScenes instanziert, 3 PNG-Abmessungen bestätigt, 6 WAVs und 4 OGGs dekodierbar, OGG-Loop aktiviert.
- Fahrzeug- und Prop-Vorschaurender sowie Billboardbilder auf sichtbare Form und Lesbarkeit geprüft. Kein vollständiger Gameplay-, Android-Performance- oder subjektiver Hörtest.
- Vorherige Assetdateien einschließlich Import-Metadaten und früherer Quellenangaben gesichert.
- Neue SHA256-Prüfsummen: ASSET-SHA256-2026-12-28.txt im docs-Ordner.
