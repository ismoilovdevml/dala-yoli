# Dala Yo'li

**A calm off-road trip through wild nature.** No races, no timers: pick a car, pick the weather and drive
through four worlds joined by a sea bridge and a glass tunnel under the sea. Built with [Godot 4.8](https://godotengine.org).

![A red Hilux on a forest trail among lupines](docs/lupines.jpg)

| ![Lupine meadow above the glacier lake](docs/lakeday.jpg) | ![Sunrise through the stone gate](docs/sunrise.jpg) |
|:--:|:--:|
| Lupine meadow above the glacier lake | Sunrise through the stone gate |

| ![Early light on the black sand](docs/blacksand.jpg) | ![The waterfall](docs/waterfall.jpg) |
|:--:|:--:|
| Early light on the black sand | The waterfall |

| ![The fjord](docs/fjordview.jpg) | ![The basalt wall](docs/columns.jpg) |
|:--:|:--:|
| The fjord | The basalt wall |

| ![Evening in the bay](docs/sunset.jpg) | ![Palm bay](docs/palmsea.jpg) |
|:--:|:--:|
| Evening in the bay | Palm bay |

| ![Basalt stacks by the sea](docs/stacks.jpg) | ![Autumn](docs/autumn.jpg) |
|:--:|:--:|
| Basalt stacks by the sea | Autumn |

| ![Winter](docs/snow.jpg) | ![Night drive](docs/night.jpg) |
|:--:|:--:|
| Winter | Night drive |

| ![A tornado bends the trees around it](docs/tornado.jpg) | ![A foggy day](docs/fog.jpg) |
|:--:|:--:|
| A tornado bends the trees around it | A foggy day |

| ![A sandstone arch over the road](docs/arch.jpg) | ![The coast road at evening](docs/bigsur.jpg) |
|:--:|:--:|
| America: a sandstone arch over the road | America: the coast road at evening |

| ![A desert butte](docs/butte.jpg) | ![Among the redwoods](docs/redwoods.jpg) |
|:--:|:--:|
| America: a desert butte | America: among the redwoods |

| ![A lighthouse](docs/lighthouse.jpg) | ![A village below the hills](docs/village.jpg) |
|:--:|:--:|
| Ireland and Scotland: a lighthouse | Ireland and Scotland: a village below the hills |

| ![The bridge between two maps](docs/bridge.jpg) | ![The glass tunnel under the sea](docs/tunnel.jpg) |
|:--:|:--:|
| The bridge between two maps | The glass tunnel under the sea |

| ![The cabin](docs/cabin.jpg) | ![A road car in the desert](docs/huracan.jpg) |
|:--:|:--:|
| From the driver's seat | A road car in the desert |

All pictures are taken in the game.

| ![The ring road and the ice cap](docs/iceroad.jpg) | ![Granite towers over the glacier lake](docs/towers.jpg) |
|:--:|:--:|
| The ring road and the ice cap | Granite towers over the glacier lake |

| ![The volcano at night](docs/volcano.jpg) | ![Inside the glacier](docs/icecave.jpg) |
|:--:|:--:|
| The volcano at night | Inside the glacier |

| ![Hot springs](docs/springs.jpg) | ![Lavender](docs/lavender.jpg) |
|:--:|:--:|
| Hot springs | Lavender |

## What is in it

- A 4 x 4 km map with 50 trails: Iceland (lava, basalt, glacier, icebergs, waterfall), Alaska (spruce forest,
  snowy ranges), Patagonian granite towers, a fjord and a palm beach
- A second 4 x 4 km map, a tropical island after Hawaii and Bali: a palm avenue, a hairpin road over a 277 m pass in
  the clouds, a shelf road in a sea cliff, a stream to drive up, jungle, rice terraces, a lake temple, a lava field
  and a volcano (Esc, then the map section)
- A third map after the American West: desert buttes, a red canyon with an arch over the road, a high plateau, giant
  redwoods and a coast road
- A fourth map after Ireland and Scotland: sea cliffs, three lighthouses, a castle by a loch, a glen, stone walls,
  cottages, sheep and Highland cattle
- The maps form a ring. You drive from one to the next over a cable-stayed sea bridge or through a glass tunnel with
  fish, sharks and a whale around it; the menu can also take you straight there
- An asphalt road to the ice cap, a serpentine up to a 520 m pass, a passage through a glacier, a volcano with a
  lava lake, hot springs with an erupting geyser, lavender and tulip fields, a golden birch grove
- 15 off-road vehicles, one of them a tuned Rubicon, each with its own engine and gearbox character, simulated suspension and tyres,
  2H / 4H / 4L, a differential lock, tyre pressure and a winch
- Two road cars, a Dodge Challenger and a Lamborghini Huracán, with sport tyres, traction and stability control, and a
  drift mode that switches them off
- A modelled cabin in every car: working dials, a map screen, seats and doors, and mirrors that show the road behind on the glass of the car's own housings.
  The driver's head soaks up the knocks, so the view stays calm
- A garage for paint, lift, dampers, tyres and engine power
- Wheels press real ruts into soft ground and throw mud, sand, snow and water; the car gets dirty from the
  sills up and rivers wash it clean; currents and surf push it
- Mud and rain land on the windscreen and the wipers clear the arcs they sweep; springs, dampers and axles
  visibly follow the wheels; trees break if they are hit hard enough for their thickness
- A navigator: minimap, route along the trails and turn hints, a liquid compass that swings with the car, a drum
  odometer, and wooden signs at every crossing that name the places down each road and how far they are
- Four seasons, any time of day, and eight kinds of weather: clear, cloudy, rain, thunderstorm, fog, gale,
  tornado, blizzard; or let time, weather and seasons run by themselves (a new season about every ten minutes)
- Northern lights, the Milky Way and shooting stars, rainbows after rain, fog in the valleys and low clouds
  below you when you are high up at dawn
- Grass and trees that bend with the wind, surf that breaks on the shore, deer and birds
- A brown bear with her cub, a fox that comes closer when you stand still, white-headed eagles, and a humpback whale that breaches in the fjord
- Recorded sounds of wind, sea, rain, thunder, birds and night

The game speaks Uzbek, Russian and English (Esc, settings). Esc pauses it.

## Install

A ready game, no Godot needed: a download of about 900 MB, 1.5 GB on disk. When a new version is out the game says so and updates
itself (key U); the same command does it too. Saved games stay.

**Mac** (macOS 13 or newer), in Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/ismoilovdevml/dala-yoli/main/install.sh | sh
```

Remove it with `curl -fsSL https://raw.githubusercontent.com/ismoilovdevml/dala-yoli/main/install.sh | sh -s -- --uninstall`.

**Windows** 10 or 11 (64-bit), in PowerShell:

```powershell
irm https://raw.githubusercontent.com/ismoilovdevml/dala-yoli/main/install.ps1 | iex
```

Remove it under Settings > Apps. The Windows version has not been tried on a real PC yet: please open an issue if something is wrong.

Both scripts check the download against its SHA-256 sum. The game is not signed with a paid Apple or Microsoft certificate, so
the system may warn about it if you download the zip files from the [releases page](https://github.com/ismoilovdevml/dala-yoli/releases) by hand.

## Run it from the source on a Mac

Developed on an Apple Silicon Mac (M4 Pro, macOS), the only machine it has been tested on. Other
systems that run Godot 4.8 with Forward+ may work. The download is large: the files take about 1.3 GB on disk.

1. Install Godot 4.8 with [Homebrew](https://brew.sh), or get it from [godotengine.org](https://godotengine.org/download/macos/):

   ```bash
   brew install --cask godot
   ```

2. Get the game and let Godot prepare the files (needed once, takes about 5 to 10 minutes; the progress line may stand still for a while):

   ```bash
   git clone --depth 1 https://github.com/ismoilovdevml/dala-yoli.git
   cd dala-yoli
   godot --path . --import
   ```

3. Play:

   ```bash
   godot --path .
   ```

If the picture is not smooth, press **Esc** and choose a lower graphics level.
To open the project in the editor: `godot -e --path .`

## Browser build

The Web preset in `export_presets.cfg` uses the Compatibility renderer and lighter settings. Install the Web export
templates, then:

```bash
godot --headless --path . --import
mkdir -p build/web && godot --headless --path . --export-release Web build/web/index.html
```

Serve `build/web` over HTTPS. The download is about 480 MB compressed, and it runs much slower than the desktop game.

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Throttle / brake, reverse | W / S or arrows | RT / LT |
| Steer | A / D or arrows | Left stick |
| Handbrake | Space | A |
| Look around | Mouse | Right stick |
| Camera (far, near, bonnet, wheel, cinematic, cabin) | C | Y |
| Low range (below 30 km/h); drift mode in the road cars | Q | LB |
| Differential lock | E | RB |
| Two or four driven wheels (2H / 4H) | G | |
| Tyre pressure, 35 or 15 psi (when stopped) | P | |
| Winch to a tree, rock or ground anchor | F | |
| Wash the windscreen (wipers start by themselves in rain) | V | |
| Headlights | L | D-pad up |
| Back to the nearest trail | R | X |
| Move time forward (it stands still otherwise; the menu can let it run) | T (hold) | |
| Map: click sets a route, double click on a discovered place travels there, right click clears | M | Back |
| Garage, season, weather, time, graphics | Esc | Start |
| Hide HUD / FPS counter / photo | H / F3 / F12 | |

Progress is saved to `user://save.json`.

## Layout

- `scripts/` - `main` (input, cameras, saving), `vehicle` (suspension, tyres, drivetrain), `cockpit`, `passage` (bridge and tunnel), `windscreen`, `running_gear`, `navigator`, `world` (terrain,
  streaming, collision, tyre tracks), `weather`, `fx`, `sound`, `wildlife`, `hud`
- `shaders/` - terrain, sea, rivers, sky with ray-marched clouds, grass, foliage, rock, ice, tornado
- `tools/` - generators for the files in `assets/`. The world and the vehicles can be built on a Linux server:
  `tools/gen_world_remote.sh root@<server>` and `tools/build_cars_remote.sh`. The island comes from
  `tools/gen_tropics.py`, its plants from `tools/gen_leaves.py` and `tools/gen_jungle.py`; America from
  `tools/gen_america.py` and `tools/gen_west.py`, the isles from `tools/gen_isles.py`. Cabins: `tools/build_cabin.py`
  and `tools/gen_dials.py`; `tools/split_inside.py` sets the interior of a car model apart, so the cabin can replace it
- `tests/` - each file starts with a line that explains it. Run one with `OFFROAD_TEST=<name> godot --path .`, for example:

```bash
OFFROAD_TEST=keys godot --headless --path .                                             # every key does its job
OFFROAD_TEST=drive CASE=trail TRAIL=4 CAR=hilux godot --headless --path . --fixed-fps 120   # drive a trail
OFFROAD_TEST=cross godot --headless --path . --fixed-fps 120                            # over every bridge and tunnel
OFFROAD_TEST=arrive PLACE=isles godot --headless --path . --fixed-fps 120               # stand at every place of a map
OUT=/tmp OFFROAD_TEST=gallery godot --path .                                            # the pictures above
```

Issues and pull requests are welcome.

## Licence and credits

The code is under the [MIT licence](LICENSE). **Assets keep their own licences:**

| Asset | Author | Licence |
|---|---|---|
| Ground textures, rocks, cliffs, fern, log, stump | [Poly Haven](https://polyhaven.com) | CC0 |
| Leaf and bark textures | [ez-tree](https://github.com/dgreenheck/ez-tree) | [MIT](licenses/ez-tree-MIT.txt) |
| Recorded sounds | Joseph Sardin, [BigSoundBank](https://bigsoundbank.com) | CC0 |
| Deer ("Old Deer Male") | [OpenGameArt](https://opengameart.org) | CC0 |
| Bear, fox, eagle, whale, sheep, cattle and their calls | made for this game by `tools/build_animals.py`, `tools/gen_fx_sounds.py` and `tools/gen_farm_sounds.py` | as the code |
| Wheels, rock crawler, desert prerunner | Vinish.Dev, off-road 4x4 set | CC BY 4.0 |
| [Hilux](https://sketchfab.com/3d-models/toyota-hilux-srx-2019-62355d6e59954b18b2670719bf09f9bf) | David_Holiday, Sketchfab | CC BY 4.0 |
| [Land Cruiser 200](https://sketchfab.com/3d-models/toyota-land-cruiser-j200-2017-374e85a6e18743429f6d9c0e7bbffb3c) | David_Holiday, Sketchfab | CC BY 4.0 |
| [Land Cruiser 300 (source model titled "Prado 2022")](https://sketchfab.com/3d-models/toyota-land-cruiser-prado-2022-0790bb931fda440da8404c9d6ec97f9a) | Raed Almaharmah, Sketchfab | CC BY 4.0 |
| [Land Cruiser 70](https://sketchfab.com/3d-models/limited-time-offertoyota-land-cruiser-lj70-b2df8ec40fa54a9c932f576761ef85de) | AFX/CGMotion, Sketchfab | CC BY 4.0 |
| [4Runner](https://sketchfab.com/3d-models/2015-toyota-4runner-ba1216e61c974d0195143edaaab274fd) | David_Holiday, Sketchfab | CC BY 4.0 |
| [Tacoma](https://sketchfab.com/3d-models/2019-toyota-tacoma-8bb91f037ec64151ba72279c50ce5c20) | David_Holiday, Sketchfab | CC BY 4.0 |
| [F-150 Raptor](https://sketchfab.com/3d-models/ford-f150-raptor-c640e4e7c68545e09a9348494c2c13a1) | David_Holiday, Sketchfab | CC BY 4.0 |
| [Ranger Raptor](https://sketchfab.com/3d-models/ford-ranger-raptor-fffd6f07668a467095718c5e062348e2) | haraldina, Sketchfab | CC BY 4.0 |
| [Bronco](https://sketchfab.com/3d-models/2021-ford-bronco-wildtrak-0876db48ce354f3a81f6cbd307b0324e) | David_Holiday, Sketchfab | CC BY 4.0 |
| [Wrangler, also the base of the tuned Rubicon](https://sketchfab.com/3d-models/jeep-wrangler-3d-model-531f120594d946be8cd9d87b5095f856) | Suyog modak, Sketchfab | CC BY 4.0 |
| [4Runner V8 ("Toyota OffRoad")](https://sketchfab.com/3d-models/toyota-offroad-0f896bd1ebe9486984ec6468bea4eb11) | Sadiq khan, Sketchfab | CC BY 4.0 |
| [Defender 2021](https://sketchfab.com/3d-models/2021-land-rover-defender-110-26f042fcf1594890a529bfb41f0fae0d) | David_Holiday, Sketchfab | CC BY 4.0 |
| [Defender 110 classic](https://sketchfab.com/3d-models/land-rover-defender-110-5773ec04488b46148816b5f7a9f3f44f) | meeww, Sketchfab | CC BY 4.0 |
| [Dodge Challenger ("( FREE ) Dodge Challenger SRT")](https://sketchfab.com/3d-models/free-dodge-challenger-srt-38a1fd572beb433fa2d26d8c1070c8fa) | [SDC PERFORMANCE](https://sketchfab.com/3Duae), Sketchfab | CC BY 4.0 |
| [Lamborghini Huracán ("Huracan Black-Panther")](https://sketchfab.com/3d-models/huracan-black-panthertm-f61f211f21c442e68fb4a1fc0cc0d6ea) | [SDC PERFORMANCE](https://sketchfab.com/3Duae), Sketchfab | CC BY 4.0 |

The code also knows some cars whose models are not in this repository, because their licences do not allow passing them on. They
show up in the garage only where the model file is present; `tools/build_full.py` prepares one from a download of your own.

[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) models were changed: rescaled, repainted and fitted
with wheels and gear. Terrain, plants, engine, wiper and tree-fall sounds and music were generated for this project.

This is a non-commercial fan project. It is not affiliated with or endorsed by Toyota, Ford, Jeep, Land Rover,
Dodge, Lamborghini or any other manufacturer; names and designs belong to their owners. The licence labels of the models are their
uploaders' own claims, so clear the rights yourself before any commercial use.
