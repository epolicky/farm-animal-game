# Game Farm

A 3D poultry breeding game made with Godot 4.8: 24 US chicken breeds, plus ducks, guineas, turkeys and goats. Double-click `Play.bat` to play, or import `game/project.godot` in the Godot editor to change it.

Press **H** in the game for the full guide.

| Key | Farmer | Chicken |
|---|---|---|
| WASD, mouse, Shift | Walk, look, run | Walk, look, sprint |
| Space / C | Jump / crouch | Flutter |
| Left click | Use tool (pet, toss grain, feed grain to a goat, give mealworm, throw ball) | Peck |
| E | Use, gather, open details | Peck, eat, drink, lay, roost |
| Q | Pick up a bird, or set a nest to hatch | Cluck, crow, quack or gobble |
| V | Become a chicken | Become the farmer |
| Tab / G / B | Flock / eggs / breed and bug book | Same |

One day lasts 10 minutes. The farm saves each morning and when you quit.

- **Property:** buy land, upgrade coops and build new ones in the market, or build at a signposted coop site.
- **Predators:** they prowl on some nights from day 2. One grown rooster per ten birds always drives them off.
- **Goats:** buy does and bucks at the market and keep the hay rack by the goat shed filled. A well-fed doe has kids three days after a buck courts her.
- **Pecking order:** roosters spar for rank. Click a rooster and press E to see where he stands.
- **Rooster and hens:** a rooster stays with his hens, herds back strays, and clucks to call them over when he finds a bug.

## Playing on other computers

The Games tab of policky-hq links to a [download page](https://claude.ai/artifact/XHRLNtFHs8Q3QJr2DXgGJ9) (Windows only). The zip leaves out the Godot engine, so `Play.bat` downloads it from Godot's GitHub page on first run. After changing the game, run `python policky-hq/build.py` and republish `policky-hq/site` to that artifact.

To stay up to date without downloading again, clone the Git repository instead and play from the clone. Each time `Play.bat` runs there, it pulls any updates (fast-forward only) and, if there were some, refreshes Godot's cache before starting the game. It skips the pull when the folder has uncommitted changes to tracked files, and plays the version already there when it is offline or the pull fails. It never asks for a password: it needs an SSH key that works without one, or one loaded in ssh-agent.

## Files

- `game/scripts/breeds.gd`: breeds, colours, genetics and cross recipes
- `game/scripts/bug_types.gd`: bugs
- `game/scripts/game.gd`: prices, clock, saving
- `game/scripts/chicken.gd`: behaviour; `chicken_model.gd`: looks and animation
- `game/scripts/goat.gd`: goat behaviour and pregnancy; `goat_model.gd`: looks; `goat_breeds.gd`: breeds and genetics
- `game/scripts/world.gd`: land and coop sites; `coop.gd`: one coop; `flora.gd`: trees, bushes and plants
- `game/scripts/predator.gd`: night raiders
- `game/shaders/sky.gdshader`: sunrise, sunset, stars and clouds
- `game/tests/run.sh <godot console exe>`: gameplay tests. Exits 1 if any part fails. GitHub Actions runs them on Linux on every push (`.github/workflows/tests.yml`)

## Sound credits

The rooster crows in `game/sounds` are trimmed from public domain recordings: "Medium rooster crowing" by alys, from [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Medium_rooster_crowing.ogg) (`crow0.wav`), "Rooster Crowing_27112016 [Processed]" by cabled_mess, from [Freesound](https://freesound.org/people/cabled_mess/sounds/391313/) (`crow2.wav`), "Farm Rooster Crows once V1" by GameBoy, from [Freesound](https://freesound.org/people/GameBoy/sounds/648908/) (`crow3.wav`), and "Rooster - Crow 3" by JarredGibb, from [Freesound](https://freesound.org/people/JarredGibb/sounds/233167/) (`crow4.wav`).

The other animal and predator calls are trimmed, filtered and levelled from CC0 (public domain) recordings on Freesound:

| File | Recording |
|---|---|
| `cluck.wav`, `cluck2.wav` | ["chicken sound - clucking.wav"](https://freesound.org/people/chanyatenn/sounds/424076/) by chanyatenn |
| `cackle.wav` | ["chicken clucking.mp3"](https://freesound.org/people/RG2Cents/sounds/536501/) by RG2Cents |
| `squawk.wav` | ["Chicken Single Alarm Call"](https://freesound.org/people/Rudmer_Rotteveel/sounds/316920/) by Rudmer_Rotteveel |
| `peep.wav` | ["Fowl - Chicken; Baby Chick, Peep"](https://freesound.org/people/TheKingOfGeeks360/sounds/826677/) by TheKingOfGeeks360 |
| `purr.wav` | ["Chicken hen ambience .m4a"](https://freesound.org/people/skyfoogle/sounds/549927/) by skyfoogle |
| `tidbit.wav` | ["Clucking Chickens"](https://freesound.org/people/flumpytripod/sounds/830091/) by flumpytripod |
| `quack.wav`, `quack2.wav` | ["Duck quacking.mp3"](https://freesound.org/people/DigPro120/sounds/558858/) by DigPro120 |
| `gobble.wav` | ["Turkey - Gobble - 96kHz.wav"](https://freesound.org/people/JarredGibb/sounds/233123/) by JarredGibb |
| `turkey.wav` | ["Turkey - Gobble 3 - 96kHz.wav"](https://freesound.org/people/JarredGibb/sounds/233125/) by JarredGibb |
| `guinea.wav`, `guinea2.wav` | ["Fowl - Guineafowl, Domestic Guineafowl; Two Vocalizations"](https://freesound.org/people/TheKingOfGeeks360/sounds/777761/) by TheKingOfGeeks360 |
| `bleat.wav` | ["Single Goat Bleating 2x"](https://freesound.org/people/Kinoton/sounds/581240/) by Kinoton |
| `growl_fox.wav`, `yelp_fox.wav` | ["Fox Screams"](https://freesound.org/people/Soundburst/sounds/634005/) by Soundburst |
| `growl_coyote.wav` | ["Coyote_03"](https://freesound.org/people/darcydunes/sounds/833773/) by darcydunes |
| `yelp_coyote.wav` | ["Coyote_02"](https://freesound.org/people/darcydunes/sounds/833772/) by darcydunes |
| `growl_raccoon.wav` | ["Angry Raccoon"](https://freesound.org/people/flumpytripod/sounds/828793/) by flumpytripod |
| `yelp_raccoon.wav` | ["120827 Raccoon, bark, screech, yelp, squeal, backyard, Toronto.wav"](https://freesound.org/people/TRP/sounds/616622/) by TRP |
| `growl_bobcat.wav` | ["Wild Cats - Siberian Lynx, Huff"](https://freesound.org/people/TheKingOfGeeks360/sounds/844316/) by TheKingOfGeeks360 (a lynx, the bobcat's close relative) |
| `yelp_bobcat.wav` | ["Angry Cat"](https://freesound.org/people/Kinoton/sounds/656619/) by Kinoton (a house cat) |

A bird or goat of its kind's usual size plays its calls at the recorded pitch; bigger breeds sound lower and young animals higher. Each predator growls as it arrives and while fighting, and yelps as it runs off. Footsteps, coins and the background birds and crickets are still generated by the game.
