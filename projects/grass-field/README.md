# Grass Field

A field of soft, ankle-high grass in a light breeze, with a playable character. Use the joystick at the bottom left to walk; the grass flattens under his feet and springs back.

Open this folder in Xogot (Godot 4.4 or newer, Mobile renderer).

## How it works

- `material_maker/*.ptex` are the Material Maker graphs. The PNGs in `assets/textures/` are exported from them.
  - `grass_blades.ptex`: the clump of blades on each grass card (colour, opacity, normal map).
  - `grass_ground.ptex`: the ground under the grass.
  - `wind_gusts.ptex`: tileable noise that the shader scrolls across the field as gusts.
- `shaders/grass_blades.gdshader` bends each card for wind and for up to 8 "pushers".
- `scripts/grass_field.gd` keeps a carpet of grass cards around the player and owns the wind and push settings. Select the `GrassField` node to change wind direction, strength and speed.
- Anything can flatten grass by calling `GrassField.push(position, radius)` each frame it touches the ground.
- `assets/characters/hero.glb` is the character, made with MakeHuman, with `walk` and `idle` animations. See `pipelines/hero/` at the top of the repo for how it was built.
- `scenes/player.tscn` + `scripts/player.gd` move him and play the animations. `ui/virtual_joystick.tscn` is the on-screen stick. `scripts/follow_camera.gd` trails him.

## Re-exporting the textures

Open a `.ptex` in Material Maker and export with the "Godot 4 Standard" target, or from the Material Maker project folder:

```
godot --export-material -o <output folder> --size 512 <path to .ptex>
```
