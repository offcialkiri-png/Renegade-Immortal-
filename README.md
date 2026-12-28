# Jadefall: The Long Ascent (milestone 1)

An original 3D cultivation RPG for Android, built with Godot 4.8. You play Shen Yao.

**Status: this code has not been run in Godot yet.** It was checked by reading it and with a
simple consistency script. Expect to fix a few errors on first launch. The tests below are
there to find them.

## Try it on an Android phone
1. Install the Godot 4.8 editor for Android (from godotengine.org or the Play Store).
2. In the project list, choose **Import** and pick this zip. If it is not accepted,
   extract it first and pick `project.godot`.
3. Open the project, wait for the import to finish, then press **Play**.

## Try it on a computer
Open `project.godot` in Godot 4.8 (standard build, not .NET) and press F5.

## Build the APK
**With GitHub (runs the tests too)**
1. Put the contents of this folder at the root of a GitHub repository, including the
   hidden `.github` folder. This is easiest from a computer.
2. Open **Actions**, then **Test and build Android APK**, then **Run workflow**.
3. Download the `jadefall-apk` result, unzip it on the phone and install the APK.
   `screenshots-and-logs` shows test output and four views of the world.

**From the Godot editor**
1. Editor menu, **Manage Export Templates**, download.
2. Project menu, **Setup Android Build** (installs the Java and Android SDKs).
3. Project menu, **Export**, choose **Android**, then **Export Project**.

This makes a debug APK for testing. A store release needs your own signing key.

## Controls
| Action | Touch | Keyboard |
|---|---|---|
| Move | Left stick | W A S D |
| Look | Drag on the right side | Drag with the mouse |
| Sword strike | Strike | J |
| Jade Crescent (ranged, costs qi) | Crescent | K |
| Cloud Step (dodge) | Step | Shift |
| Jump, or rise when flying | Jump / Rise | Space |
| Descend when flying | Fall | C |
| Flying sword on and off | Sword / Land | F |
| Meditate and break through | Meditate | M |
| Talk or open | Appears when close | E |
| Heaven Drum (unlocks at Foundation) | Drum | L |

## What to do
1. Talk to Elder Tao in front of the pavilion.
2. Gather five spirit stones, then meditate to break through.
3. Hunt Mist Wolves along the roads.
4. Reach Foundation Establishment.
5. Defeat the Hollow General on the Broken Banner Field (north-east).
6. Fly to the floating isle and open its chest.

Side quest: Su Qinghe wants three spirit herbs from around the lake.
The Miasma Fen (west) hurts anyone below Foundation Establishment.

## What is in, and how far it goes
| Feature | State |
|---|---|
| Third-person camera, touch controls | In |
| Terrain | Perlin noise, streamed in 32 m chunks on worker threads |
| Roads | Catmull-Rom splines that flatten the ground |
| Splat mapping | Grass, rock, road and sand weights stored per vertex, not in a texture |
| Scattering | Poisson disk for trees and rocks; random placement for grass |
| Water, wind, sky | Shaders; scattering is a cheap approximation; day and night cycle |
| Regions | Valley, wilds, battlefield, forbidden fen, floating isle. About 640 m across |
| Cultivation | Six realms, insight and spirit stone costs |
| Combat | Four techniques, three enemy types, one boss |
| Saving | Automatic |
| Art | Low-poly shapes made in code. Not yet realistic donghua quality |
| Sects and ancient families | Not yet (one pavilion and two characters) |
| Secret realm interiors, inventory, alchemy, sound | Not yet |

## Where things are
- `scripts/world/` terrain, roads, scattering, chunks, sky, landmarks
- `scripts/actors/` player, enemies, villagers, pickups, camera
- `scripts/ui/` HUD and touch controls
- `scripts/game_state.gd` realms, quests, dialogue and saving. Start here to add content
- `shaders/` terrain, water, foliage, sky
- `tests/` gameplay tests and a screenshot renderer

Run the tests:

    godot --headless --path . --import
    godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn

## Suggested next milestones
1. Make this one run cleanly on your phone and tune speed and frame rate.
2. Sects and families: join a sect, earn standing, take its missions.
3. A secret realm with its own map and boss, plus inventory and alchemy.
4. Rigged character models, animation, sound and music.
