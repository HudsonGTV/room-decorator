# Room Decorator — Architecture Guide

A Godot 4.7 game where you decorate a UTD dorm room. Two modes:

- **Room Design**: free decorating. Buy furniture and wallpaper with Comet Cash, save your room, toggle day/night.
- **Move-in Prep**: timed levels. Meet each student's objectives before Temoc arrives, or get eaten.

Every script starts with a `## PURPOSE / RESPONSIBILITIES / DEPENDENCIES / USED BY` header. Start there when opening a file.

## Folder layout

```
res://
├── ARCHITECTURE.md            this file
├── project.godot              main scene = Scenes/Main/title_screen.tscn
├── Assets/
│   ├── audio/                 music + sound effects (AudioManager)
│   ├── characters/            Temoc images (title screen, jumpscare)
│   ├── dorm_furniture_models/ furniture .glb files; the catalog scans this folder
│   ├── fonts/                 Fredoka
│   ├── icons/                 one .png per furniture .glb (same base name)
│   ├── intro/                 intro briefing art
│   ├── reference/             design references, not used in-game
│   ├── textures/              floor wood textures
│   └── ui/                    objective check/cross icons
├── Scenes/
│   ├── Main/                  title_screen.tscn, intro_sequence.tscn
│   ├── Rooms/                 dorm_room.tscn (all gameplay)
│   └── UI/                    fader (autoload), jumpscare, shop, objectives
├── Scripts/
│   ├── Items/                 what furniture is and how it's placed/drawn
│   ├── Levels/                Move-in Prep levels and objectives
│   ├── Room/                  the dorm room: controller, grid, camera, lighting, walls
│   ├── Systems/               cross-scene state: audio, money/inventory, saving, scene changes
│   └── UI/                    HUD, build menu, shop, overlays; Menus/ for title + intro
├── Shaders/                   lamp_shade_glow.gdshader
├── Tests/                     smoke_test.gd (headless regression test)
└── Themes/                    utd_theme.tres (objective panel theme)
```

Naming: folders under `res://` are PascalCase; files are `snake_case`; classes are `PascalCase`. The older asset folders (`dorm_furniture_models`, `icons`, `fonts`, `intro`) kept their names because their imported files and the furniture scanner depend on those paths.

## Scene flow

```
Title screen ── "Room Design" ──────────────────────────► Dorm room (free mode)
             └─ "Move-in Prep" ─► Intro briefing ───────► Dorm room (level mode)
Dorm room / end screens ── "Home" ──────────────────────► Title screen
```

All scene changes go through `SceneRouter` (`Scripts/Systems/scene_router.gd`). The mode travels as metadata on the SceneTree, and `RoomController` reads it when the room loads.

## The dorm room scene (`Scenes/Rooms/dorm_room.tscn`)

```
DormRoom            RoomController   mode setup, level flow, win/lose
├── Floor           GridManager      what is placed where; places/moves/rotates items
├── ItemPlacer      ItemPlacer       mouse/keyboard -> furniture edits
├── Camera3D        RoomCamera       pan / zoom / Home
├── DirectionalLight3D, FillLight, WorldEnvironment
├── RoomLighting    RoomLighting     day/night blend, lamps on at night
├── ObjectiveManager (scene)         objective rows + countdown
├── Rightwall, LeftWall (hidden), RWBase, LWBase (visible walls)
├── GameUI          GameUI           HUD; owns the ItemCatalog; creates BuildMenu
├── ShopLayer/ShopUI ShopUI          shop window (Room Design only)
└── FloorBase
```

Nodes find each other through Inspector exports (e.g. `GameUI.placer`, `ItemPlacer.camera`, `ShopUI.game_ui`, `ObjectiveManager.grid_manager`, `GridManager.wall_meshes`), not hardcoded paths.

### Who talks to whom

```
Mouse/keys ─► RoomCamera ──view_changed──► ItemPlacer (redraw preview)
          └─► ItemPlacer ─► GridManager ─► FurnitureRenderer (build 3D node)
                   │             └─grid_changed─► ObjectiveManager ─won/defeated─► RoomController
                   ├─state_changed / message_changed / selection_changed ─► GameUI, BuildMenu
                   └─► PlayerProperties (inventory)
BuildMenu ─► ItemPlacer (choose/rotate/delete/reset), GridManager (wallpaper)
ShopUI ─► GameUI.purchase_item ─► PlayerProperties
Fader buttons ─► current scene's restart_level() / finish_level()
```

## Key classes

| Class | File | Role |
|---|---|---|
| `Item` | Items/item.gd | Resource for one furniture piece or wallpaper. Placed items are `duplicate()`s of catalog templates. |
| `FurnitureSpecs` | Items/furniture_specs.gd | **All per-model tuning**: footprints, wall items, scale tweaks, lights, lamp fixtures, tabletop decor. |
| `ItemCatalog` | Items/item_catalog.gd | Scans the furniture folder, sorts models into categories, prices them, adds wallpapers. |
| `FurnitureRenderer` | Items/furniture_renderer.gd | Builds the 3D node for an Item: fits the model to its footprint, adds lamp light/glow. |
| `ItemPlacer` | Items/item_placer.gd | Selection, placing, dragging, rotating, deleting, reset. |
| `PlacementPreview` | Items/placement_preview.gd | Green/red footprint marker. |
| `RoomEditLog` | Items/room_edit_log.gd | `[ROOM_EDIT]` debug lines in the Output panel. |
| `GridManager` | Room/grid_manager.gd | Floor grid (8×8 cells of 2 m; rug, furniture, tabletop layers) and two wall grids (0.5 m cells). |
| `WallPainter` | Room/wall_painter.gd | Wallpaper colors on the wall meshes. |
| `RoomCamera` | Room/room_camera.gd | Orthographic camera controls. |
| `RoomLighting` | Room/room_lighting.gd | Day/night. |
| `RoomController` | Room/room_controller.gd | Scene root: mode setup, levels, default furniture, jumpscare. |
| `Levels` / `Requirement` | Levels/ | Level data and helpers for writing objective checks. |
| `ObjectiveManager` / `Objective` | Levels/ | Objectives panel, timer, won/defeated signals. |
| `GameUI` / `BuildMenu` / `UIStyle` | UI/ | HUD, bottom build menu, shared palette and style helpers. |
| `ShopUI` | UI/shop_ui.gd | Shop window. |
| `PlayerProperties` | Systems/ | Static: Comet Cash, inventory, current mode. |
| `RoomSave` | Systems/ | JSON save/load at `user://room_design_save.json`. |
| `SceneRouter` | Systems/ | Scene paths and scene changes. |

**Autoloads** (project.godot): `Fader` (Scenes/UI/fader.tscn: fades and end screens) and `AudioManager` (Scripts/Systems/audio_manager.gd: music and sound effects). Nothing else is global; `PlayerProperties` is a static class, not an autoload.

## Common tasks

**Add a furniture model.** Put `MyThing.glb` in `Assets/dorm_furniture_models/` and `MyThing.png` in `Assets/icons/`. It appears in the shop and build menu automatically, categorized by keywords in its name (`ItemCatalog.CATEGORY_KEYWORDS`). If it isn't 1×1 or needs scaling, wall placement, a light, or tabletop placement, add entries in `FurnitureSpecs`.

**Add a category or change prices.** `ItemCatalog.CATEGORY_KEYWORDS` and `CATEGORY_PRICES`.

**Add a wallpaper color.** Add an entry to `ItemCatalog.WALLPAPERS`.

**Add a level.** Add a `match` branch in `Levels.get_level` and bump `Levels.LEVEL_COUNT`. Write checks with `Requirement` helpers. The doc comment at the top of `requirement.gd` has an example.

**Change the level's starting furniture.** `RoomController.DEFAULT_FURNITURE` and `DEFAULT_WALL_ART`.

**Add a scene.** Add its path to `SceneRouter`, plus a function that opens it.

## Testing

`Tests/smoke_test.gd` runs the real scenes headless and prints a transcript (`T|` lines): every resource loads, title/intro build, shop purchases, placement through the click handlers, drag/rotate/delete, wallpaper, night mode, real input events (zoom, pan, Home, R, click), save/reset/reload, and the full level flow (win → next level, timeout → jumpscare → restart).

```bash
godot --headless --path . -s res://Tests/smoke_test.gd
```

It ends with `T|DONE failures=0`. To check a refactor for regressions, run it on the old and new code and diff the `T|` lines.

**It deletes and rewrites `user://room_design_save.json`.** Back up your own save first. On macOS it lives at `~/Library/Application Support/Godot/app_userdata/Room Decorator/`.

## Known quirks (kept as-is on purpose)

- The status message label in `GameUI` is never added to the screen (it wasn't in the original HUD either), so placement feedback such as "That cell is occupied." only shows in the Output panel.
- Furniture ids depend on file order in the furniture folder. Saves use names, so this is safe for saving, but don't store ids long-term.
- `DirAccess` scanning of `res://` folders behaves differently in exported builds (files appear as `.import`/`.remap`). Check `ItemCatalog.build()` before shipping an export.
- Moving a table drops any decor on it to the floor.
