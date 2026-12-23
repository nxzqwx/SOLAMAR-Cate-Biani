# SOLAMAR: Cate Biani

A **vertical slice (golden slice)** of the graphics technology behind the **SOLAMAR '99** anthology. It is not a full game. It contains a single room, the atrium, and it exists to prove the visual pipeline end to end: first-person, late-90s "Neo-PSX", built in Godot 4.7 (Forward+) with Blender-made assets.

A lot of effort went into the graphics, and this room is the proof that they work.

## The look
- Sharp native 4:3 rendering (1280×960) with nearest-filtered, chunky low-res albedo textures.
- Smooth normal and roughness maps for 3D relief on top of the pixel-art albedo.
- Real global illumination and shadow-casting lights (no fake fill lights).
- VHS/camcorder on-screen display with a subtle CRT bezel.
- Mid-poly architecture and densely dressed props instead of primitive boxes.

## Project layout
| Path | Contents |
|---|---|
| `scenes/`, `scripts/`, `shaders/` | Godot project content |
| `assets/` | models, textures and audio |

## Running
Install Godot 4.7, open `project.godot`, and press Play.
