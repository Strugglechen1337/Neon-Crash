# Asset-Wunschliste für Neon-Crash (Drop-In-fähig)

Alles, was du hier hineinlegst, wird von **Neon-Crash automatisch erkannt und genutzt** – ohne Code-Änderungen. Die aktuell eingebauten Blender-Modelle, CC0-Texturen und Musikstücke dienen als sofort spielbare Basis und können 1:1 überschrieben werden.

> **Lizenz-Regel:** Bitte nur eigene Assets oder freie Assets unter **CC0** / **CC BY 4.0** ablegen und neue Fremdquellen in `QUELLEN.md` eintragen.

---

## 1. Fahrzeuge (3D-Modelle im `.glb`-Format)
**Zielordner:** `assets/models/vehicles/`

**Technische Anforderungen:**
- Format: **glTF Binary (`.glb`)** mit eingebetteten Texturen
- Ausrichtung: **Front zeigt nach `-Z`** (in Blender `-Y`), **Boden auf `Y = 0`**
- Maßstab: ca. **2,5 – 3,5 m lang** (1 Blender-Einheit = 1 Meter), unter ~15.000 Tris für flüssige 60–120 FPS auf Android/AYN Thor

| Dateiname | Fahrzeug | Stil / Wunsch | Status |
|---|---|---|---|
| `assets/models/vehicles/kusanagi.glb` | **Kusanagi-X** | Rotes Cyber-Superbike mit Fahrer & leuchtenden Cyan-Felgen | Blender-Basis drin (ersetzbar) |
| `assets/models/vehicles/hazard.glb` | **Hazard-99** | Gelbes Retro-NYC Cyber Hover-Taxi mit 4 Hover-Triebwerken & Turbo-Haube | Blender-Basis drin (ersetzbar) |
| `assets/models/vehicles/rambot.glb` | **Ram-Bot** | Schwerer gelb/schwarzer Industrie-Gabelstapler mit Mast & Stahl-Gabeln | Blender-Basis drin (ersetzbar) |
| `assets/models/vehicles/prowler.glb` | **Night-Prowler** | Dunkler Cyber-Chopper mit Magenta-Felgen & Twin-Auspuff | Blender-Basis drin (ersetzbar) |
| `assets/models/vehicles/express.glb` | **Express-44** | Türkises Rocket-Delivery-Trike mit Paketbox & 2 Raketen-Düsen | Blender-Basis drin (ersetzbar) |
| `assets/models/vehicles/rebel.glb` | **Neon-Rebel** | Cyber-Buggy / Kart mit Neon-Überrollkäfig, Spoiler & Nitro-Tanks | Blender-Basis drin (ersetzbar) |

---

## 2. Megacity- & Strecken-Props (`.glb`)
**Zielordner:** `assets/models/props/`

| Dateiname | Verwendung | Status |
|---|---|---|
| `assets/models/props/streetlamp.glb` | Cyberpunk-Straßenlaternen | CC0 drin |
| `assets/models/props/barrier.glb` | Beton-/Warn-Barrikaden | CC0 drin |
| `assets/models/props/crate.glb` | Industrie-/Frachtkisten | CC0 drin |
| `assets/models/props/barrel.glb` | Fässer am Streckenrand | CC0 drin |
| `assets/models/props/hvac.glb` | Dach-/Wand-Klimageräte | CC0 drin |
| `assets/models/props/generator.glb` | Strom-Generatoren | CC0 drin |
| `assets/models/props/market_stall.glb` | **Wunsch:** Verregnete Neon-Nudelbar / Marktstand für *Neon-Markt* | Offen |
| `assets/models/props/monorail.glb` | **Wunsch:** Hochbahn-Brücke / Überführung mit Zuschauern | Offen |
| `assets/models/props/transport_drone.glb` | **Wunsch:** Detaillierte Industrie-Transportdrohne (kreuzt die Straße) | Offen |
| `assets/models/props/checkpoint_arch.glb` | **Wunsch:** Holo-Checkpoint-Torbogen (`CHECKPOINT 01`) | Offen |

---

## 3. Cyberpunk-Billboards & PBR-Texturen (`.png` / `.jpg`)
**Zielordner:** `assets/textures/`

| Dateiname | Verwendung | Empfohlene Größe | Status |
|---|---|---|---|
| `assets/textures/billboard_racing.png`, `billboard_1.png` und `billboard_2.png` | Leuchtende Neon-Werbetafeln (z. B. `NEON CRASH`, Ramen-Shop, Warn-Schilder, japanische/cyberpunk Schriftzüge) | `512×1024` oder `1024×512` PNG | Basis drin (gern mit eigenen Cyberpunk-Motiven ersetzen!) |
| `assets/textures/asphalt_{albedo,arm,normal}.jpg` | Regenfeuchter Asphalt | `1024×1024` JPG | CC0 Poly Haven drin |
| `assets/textures/concrete_wall_{albedo,arm,normal}.jpg` | Hochhaus-Beton & Leitplanken | `1024×1024` JPG | CC0 Poly Haven drin |
| `assets/textures/corrugated_{albedo,arm,normal}.jpg` | Wellblech / Werkshallen | `1024×1024` JPG | CC0 Poly Haven drin |
| `assets/textures/metal_plate_{albedo,arm,normal}.jpg` | Scrap-Arena & Industrie-Boden | `1024×1024` JPG | CC0 Poly Haven drin |
| `assets/textures/night_sky.hdr` | Nachthimmel / Reflexionen | 1K–2K HDR | CC0 Poly Haven drin |

---

## 4. Sound-Effekte & Synthwave-Musik (`.wav` / `.ogg`)
**Zielordner Musik:** `assets/music/` · **Zielordner SFX:** `assets/sfx/`

| Datei | Verwendung | Status |
|---|---|---|
| `assets/music/menue.ogg` | Menü- / Garage-Synthwave (Loop) | CC0 drin |
| `assets/music/match1.ogg` .. `match3.ogg` | Schnelle Synthwave- / Darksynth-Renntracks (Loop) | CC0 drin |
| `assets/sfx/boost.wav` (oder `.ogg`) | **Wunsch:** Nachbrenner-Zündung / Plasma-Turbo | Synth-Basis drin (Drop-In bereit!) |
| `assets/sfx/crash.wav` | **Wunsch:** Schwerer Metall-Rammstoß | Synth-Basis drin (Drop-In bereit!) |
| `assets/sfx/hack.wav` | **Wunsch:** Cyberpunk-EMP / Quick-Hack-Impuls | Synth-Basis drin (Drop-In bereit!) |
| `assets/sfx/shield.wav` | **Wunsch:** Firewall-Schild aktivieren | Synth-Basis drin (Drop-In bereit!) |
| `assets/sfx/beep.wav` / `go.wav` | **Wunsch:** Renn-Startampel (3-2-1-GO) | Synth-Basis drin (Drop-In bereit!) |

---

## Gute kostenlose Quellen (CC0 / CC BY 4.0)
- **PBR-Texturen & HDRIs:** [Poly Haven](https://polyhaven.com/) (alles CC0)
- **3D-Modelle (Fahrzeuge & Cyberpunk-Props):** [Sketchfab (Filter: Downloadable + CC0/CC-BY)](https://sketchfab.com/), [Quaternius](https://quaternius.com/) (CC0), [Kenney](https://kenney.nl/assets) (CC0)
- **Synthwave-Musik & SFX:** [OpenGameArt](https://opengameart.org/) (CC0 / CC-BY), [Freesound](https://freesound.org/) (CC0)
