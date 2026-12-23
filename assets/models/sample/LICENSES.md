# Art sample: where everything comes from

The game does not load this folder (`.gdignore` keeps it out of imports and builds). It holds the models of the sample
picture made by `tools/art_sample/make_picture.gd`.

| What | Made by | Licence |
|---|---|---|
| `people/*.glb`: bodies, clothes, colours, weights | Project Outpost, `tools/art_sample/make_people.py` | as the project |
| `people/*.glb`: skeleton and the 21 clips | copied unchanged out of `assets/models/characters/presets/*.glb`, which come from KayKit (Kay Lousberg, kaylousberg.com) | CC0 1.0, text in `assets/models/LICENSE_KayKit_CC0.txt` |
| `plants/*.glb` | Project Outpost, `tools/art_sample/make_plants.py` | as the project |
| Sawmill, House, palisade, gate, scrap heap, axe, logs | Project Outpost, `tools/art_sample/soft_buildings.gd` (drawn when the picture is made, no files) | as the project |

Looked at and not used (nothing of it is in the repository): Quaternius Universal Base Characters and Modular Character
Outfits (CC0; mirrors `Opsykmedia/krachtlog-assets` and `Dallolz/moorfall-assets` on GitHub): smooth, but 13,000 to 27,000
triangles a figure, slim and dark, hard to read from the game's camera, and on another skeleton. `mintdotgg/free-animated-3d-characters`
(CC0): 19,000 triangles.
