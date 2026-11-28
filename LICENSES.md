# Licenses and attributions

## What is in this project

- **All game code, scenes, text and the manuals** (`scripts/`, `scenes/`, `tests/`, `data/`, `docs/`) were written for this project. The station, textures and sound effects are built or synthesised in code from Godot primitives, standard materials and Godot's built-in default font.
- **One optional third-party asset pack** is included in `assets/`: the Kenney Space Station Kit (see below). The game runs without it: if the files are missing, the station falls back to its plain primitive look.
- The project's own files can be released under any licence the authors choose (none has been selected yet).

## Kenney Space Station Kit (optional 3D props)

- **What:** about 97 low-poly space-station models (`assets/kenney_space-station-kit/models/*.glb`). The game uses a few of them as props (barrels, a screen, a chair, a locker).
- **Author and source:** Kenney (https://www.kenney.nl), pack page https://kenney.nl/assets/space-station-kit (version 1.0).
- **Licence:** Creative Commons Zero (CC0 1.0), https://creativecommons.org/publicdomain/zero/1.0/ . No attribution is required; credit is given here anyway. The licence file from the pack is kept in `assets/kenney_space-station-kit/License.txt`.

## Godot Engine

The game runs on the **Godot Engine** (https://godotengine.org), which is released under the **MIT License** (Copyright (c) 2014-present Godot Engine contributors; Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur).
When you distribute an exported build, include Godot's licence text and third-party notices. They are available in the editor under **Help → About Godot → License / Third-party Licenses**, and at https://godotengine.org/license . Godot's default UI font and other bundled third-party components are covered by those notices.

## Optional, not bundled

- **Ollama** (https://ollama.com) and the **qwen2.5:1.5b** model are *not* included or redistributed. If you install them, their own licences apply (see https://ollama.com/library/qwen2.5:1.5b ). The game only talks to a local Ollama server if you run one.


## Optional textures (`assets/textures/`)

The game draws its own textures when a file is missing, so these images are optional.

| File | Texture | Author | Source | Licence |
| --- | --- | --- | --- | --- |
| `wall.jpg` | Metal Plate (diffuse, 1k) | Rob Tuytel | https://polyhaven.com/a/metal_plate | CC0 |
| `floor.jpg` | Metal Plate 02 (diffuse, 1k) | Rob Tuytel | https://polyhaven.com/a/metal_plate_02 | CC0 |
| `ceiling.jpg` | Corrugated Iron (diffuse, 1k) | Jenelle van Heerden, Dimitrios Savva | https://polyhaven.com/a/corrugated_iron | CC0 |

Poly Haven publishes all of its assets under CC0 (https://polyhaven.com/license).
Add a row here for any new image.

## Optional character model (`assets/characters/`)

| File | Model | Author | Source | Licence |
| --- | --- | --- | --- | --- |
| `astronaut.glb` (and its extracted texture `astronaut_astronaut.png`) | Astronaut (low-poly, rigged) | Teh_Bucket | https://opengameart.org/content/astronaut-1 | CC0 |

The original `astronaut.blend` was converted to `.glb` with Blender 5.3.0 (`tools/blend_to_glb.py`), which only
adds a material for the model's own texture. The game poses it from code (`scripts/character_rig.gd`) and
draws its own astronaut from simple shapes when the file is missing.

## Optional voice questions (not included)

Voice questions use [whisper.cpp](https://github.com/ggml-org/whisper.cpp) (MIT licence) and an OpenAI Whisper model converted for it (the Whisper models are MIT licensed). Neither is shipped with the game: the player installs them (see `docs/OFFLINE_AI_SETUP.md`), and the game runs them as a separate program. If you ever bundle them in a build, include their MIT licence texts.

