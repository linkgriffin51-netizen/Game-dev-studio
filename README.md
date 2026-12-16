# Game dev studio

A toolbox of open-source game development libraries, tools and Godot plugins, gathered in one place so Claude Code can read, learn from and use them when making games.

Each project is linked in as a **git submodule**: a pointer to a specific commit of the original project. That keeps this repo small, keeps every project's own history and license intact, and makes it easy to update each one later.

## Getting everything

```bash
git clone --recurse-submodules https://github.com/linkgriffin51-netizen/Game-dev-studio.git
```

Already cloned without the submodules? Run this inside the repo:

```bash
git submodule update --init --recursive
```

Want just one project? Fetch only that folder, for example:

```bash
git submodule update --init godot/Terrain3D
```

Update every project to its newest commit:

```bash
git submodule update --remote
```

## What's inside

| Folder | Project | What it's for | License |
|---|---|---|---|
| `libraries/JoltPhysics` | [Jolt Physics](https://github.com/jrouwe/JoltPhysics) | Fast multi-threaded rigid body physics and collision detection (used in Horizon Forbidden West; Godot has a Jolt option too) | MIT |
| `libraries/recastnavigation` | [Recast & Detour](https://github.com/recastnavigation/recastnavigation) | Navigation mesh building and AI pathfinding | zlib |
| `libraries/meshoptimizer` | [meshoptimizer](https://github.com/zeux/meshoptimizer) | Shrinks and speeds up 3D meshes (simplification, LODs, compression, gltfpack) | MIT |
| `libraries/FastNoiseLite` | [FastNoise Lite](https://github.com/Auburn/FastNoiseLite) | Procedural noise (Perlin, Simplex, Cellular and more) for terrain, textures and worlds | MIT |
| `godot/Terrain3D` | [Terrain3D](https://github.com/TokisanGames/Terrain3D) | Godot plugin for large, editable, high-performance 3D terrain | MIT |
| `godot/godot_voxel` | [Voxel Tools](https://github.com/Zylann/godot_voxel) | Godot module for voxel worlds: blocky or smooth, editable and procedurally generated | MIT |
| `godot/material-maker` | [Material Maker](https://github.com/RodZill4/material-maker) | Node-based procedural texture and material creator, built in Godot | MIT |
| `tools/makehuman` | [MakeHuman](https://github.com/makehumancommunity/makehuman) | Standalone desktop app (Python) for creating humanoid characters, with export to formats Godot can import | AGPL-3.0 code, CC0 assets |

## Notes for Claude Code

- Treat everything under `libraries/`, `tools/` and `godot/` as third-party reference code. Don't edit it in place; copy what you need into a game project, or contribute changes upstream.
- Keep each project's license file with any code copied out of it.
- Some projects (Material Maker, Voxel Tools, Terrain3D) take a while to download, so fetch only the submodules a task needs.
- `godot_voxel` is a C++ engine module, so using it means building Godot from source with the module (or using a prebuilt Godot build that includes it). Terrain3D and Material Maker work with regular Godot.
