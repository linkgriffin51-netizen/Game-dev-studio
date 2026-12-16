# Hero character pipeline

How `projects/grass-field/assets/characters/hero.glb` was made. Everything runs on a desktop or
in a cloud session, not in Xogot.

1. **MakeHuman builds the body.** `hero.mhm` is a MakeHuman save file: male, maximum muscle,
   the `game_engine` skeleton, brown eyes, short hair, jeans and shoes.
   `zz_autobuild.py` is a small MakeHuman plugin that pushes the pectoral, shoulder, arm, back
   and leg muscle sliders past their normal limit (pecs at 2.2x), exports a binary FBX and quits.
   Copy it into MakeHuman's `plugins/` folder and run:

   ```
   MH_AUTOBUILD_OUT=<output folder> python3 makehuman.py hero.mhm
   ```

2. **`make_jeans_asset.py`** creates the jeans-only clothing item that `hero.mhm` uses, by
   splitting MakeHuman's `male_casualsuit04` (shirt and jeans) in two. Run it once, first.

3. **Godot adds the animations.** `bake_animations.gd` loads the FBX, builds the `walk` and
   `idle` clips on the skeleton (legs are solved so the feet plant without sliding), and saves
   model, textures and animations as one GLB:

   ```
   godot --path <folder with hero.fbx and textures/> -s bake_animations.gd
   ```

   The walk covers 1.05 m per 1.1 s cycle; `player.gd` scales playback speed to match ground speed.

## Things that needed fixing to run MakeHuman 1.2 from source

- It needs the 1.2 asset pack (skins, clothes, hair, rigs) from
  `download.tuxfamily.org/makehuman/assets/1.2/base/`, copied into `makehuman/data/`.
- With NumPy 2, replace `np.fromstring(...)` with `np.frombuffer(...)` and `.tostring()` with
  `.tobytes()` across the MakeHuman source.
- The binary FBX exporter writes the normal index list with each polygon's last index negated
  (`plugins/9_export_fbx/fbx_binary.py`, the `NormalsIndex` line), which breaks shading in
  Godot. Use the plain face indices there instead.
- Textures were scaled down to 1024 px or smaller before baking, for phones.
