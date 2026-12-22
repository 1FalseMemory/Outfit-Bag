<p align="center">
  <img src="docs/logo.jpg" width="100%" alt="Outfit-Bag in gold letters over a Vice City sunset, with the four designer bags on a wet street">
</p>
<h1 align="center">Outfit-Bag</h1>
<p align="center"><strong>Pack three complete outfits, hair included, in a designer bag and change anywhere in Story Mode.</strong></p>
<p align="center">1.0.1 · VISE 0.9.5 · by 1FalseMemory</p>
<p align="center">
  <a href="#installation">Installation</a> ·
  <a href="#features">Features</a> ·
  <a href="#save-your-hair-with-the-outfit">Hair</a> ·
  <a href="#your-first-outfit">First outfit</a> ·
  <a href="#the-bags">The bags</a> ·
  <a href="#controls">Controls</a> ·
  <a href="#troubleshooting">Help</a>
</p>

https://github.com/user-attachments/assets/cbc0f1cd-adea-4f55-be28-e4ed7c30928a

![Jason with the red leather backpack and Lucia beside him on a bridge over the river](docs/screens/hero.jpg)

The job went loud and every witness saw the black jacket. Your car is round the corner. Pop the trunk, sling the bag over your shoulder, and the person who walks out of the alley is dressed for the club.

**Outfit-Bag** gives Jason and Lucia their own outfit bag. It waits in the trunk of your car, sits on your back when you take it out, and holds three complete outfits for each of them. Pack a look once, then put it back on in a street, on a rooftop or in the middle of nowhere. No wardrobe, no drive home.

## Features

| | |
| --- | --- |
| **Three outfits each** | Jason and Lucia have separate bags with three places each. |
| **The complete look** | An outfit is everything you have on: clothes, shoes, hats, glasses, jewelry and hair. |
| **[Hair saved with it](#save-your-hair-with-the-outfit)** | Bring back the hair you packed, or keep the hair you have now. One key switches between them. |
| **Change anywhere** | Outdoors too, with a short fade to black. |
| **A bag you really carry** | You take it out of an open trunk, and it stays on your back while you play. |
| **[Four original bags](#the-bags)** | Two for Lucia and two for Jason, each in five colors. |
| **17 outfit names** | From Smart and Clubbing to Robbery and Stealth. |
| **[Bag on bikes](#bag-on-bikes)** | Optional: keep it on while you ride. |
| **Everything is saved** | Outfits, names, bag, color and settings are still there next time you play. |

![Lucia changing into her Clubbing, Bandit and Casual outfits on a helipad](docs/screens/change.jpg)

*Three packed outfits, one bag, no wardrobe.*

## Save your hair with the outfit

> [!TIP]
> **Every outfit is packed together with the hair you had at that moment.** Press **3** in the F2 panel to get it back whenever you put that outfit on.

![Lucia in three packed outfits, each with its own hairstyle: pink with a headband, long braids, and blonde and pink waves](docs/screens/hair.jpg)

*Three outfits, three hairstyles, one bag.*

Give each outfit its own hair: one cut for the club, another for the robbery. Pack them once, and the whole look changes with a single press of Enter.

| Setting (key 3) | What happens when you change |
| --- | --- |
| **Keep the hair you have now** (default) | Only the clothes change. A fresh haircut is safe. |
| **The hair you packed it with** | The clothes *and* the hair change to the look you saved. |

- **To save a look with new hair:** get the haircut, put the outfit on, and pack it.
- **You never lose the packed hair.** It is stored with the outfit whichever setting is on, so you can switch at any time.
- **The setting covers all your outfits** and is remembered.
- **Stubble counts as hair**, so it follows the same setting.

![Jason in two complete outfits on the same rooftop](docs/screens/outfits.jpg)

*Two complete looks, down to the cap and shoes.*

## Installation

[Download the latest release](../../releases/latest) · [Changelog](CHANGELOG.md)

You need **VISE 0.9.5 for Windows x64**, already working in your runner, and game version **1.0.2.1**. VISE is not included.

1. Close the game. Extract the entire ZIP.
2. Run `Install.cmd` and choose your runner folder: the one with the runner's `.exe`, `plugins` and `scripts`. For LarpMoreBetter, that is its `bin` folder.
3. If the installer asks for it, choose your GTA VI game folder as well.
4. Start the game. `vise.log` in the runner folder should say `Outfit-Bag 1.0.1 loaded`.

The installer works offline and needs no admin rights. It never changes a game file. If you have an older version of the script, it is kept as `outfit_bag.luau.old`.

**Why it may ask for the game folder:** VISE's texture plugin only looks for the game beside the runner's `.exe`, or in a folder called `game` next to the runner folder. If your game is somewhere else, the installer creates a folder link with that name. Without it, the bags are completely black.

<details>
<summary><strong>Manual installation</strong></summary>

1. Copy `mods` and `scripts` from the ZIP into your runner folder and merge them with the folders there.
2. If your game is not beside the runner's `.exe`, open Command Prompt and create the link yourself. Replace both paths with your own:

```bat
mklink /J "C:\Path\To\Launcher\game" "C:\Path\To\GTA VI"
```

The link belongs **next to** the runner folder, not inside it. For LarpMoreBetter, that is beside `bin`.
</details>

### Compatibility

| Runner | Status |
| --- | --- |
| [Larp More Better](https://github.com/larp-more-better/larp-more-better) 0.8.1 with VISE 0.9.5 | Tested in Story Mode |
| Other Windows runners with VISE 0.9.5 | Should work, not tested |
| Runners without `plugins/vise-textures.asi` | Not supported. The bags would have no colors |

Tested on one PC with frame generation on. If it works on your runner, open an issue and tell us, so it can be added to the table.

## Your first outfit

### 1 · Take the bag

Drive to a quiet spot, get out and open the trunk. Stand still right at the trunk and **Take outfit bag** appears. It has its own button, separate from the game's trunk storage. Cars with the trunk in front work too.

![The Take outfit bag prompt at an open trunk](docs/screens/trunk.jpg)

Press **B** and the bag goes on your back. A small card at the bottom right shows which bag you have, its color and how many outfits are packed.

![Lucia with the red backpack and the card showing three packed outfits](docs/screens/card.jpg)

Press **B** at an open trunk again to put it back. While the bag is in the trunk, you can still choose its style and color, but the outfits stay locked.

### 2 · Pack what you're wearing

Dress your character the way you want, hair included. Then go indoors, press **F2**, choose an empty place and press **Enter**.

![Lucia's outfit bag with Clubbing, Bandit and Casual packed, set to bring back the packed hair](docs/screens/panel.jpg)

- **Name it** with **Left / Right**: Casual, Smart, Work, Suit, Night Out, Clubbing, Beach, Gym, Heist, Robbery, Bandit, Stealth, Disguise, Biker, Winter, Lucky or Spare.
- **Replace it** with what you're wearing now: press **Space** twice.
- **Take it out** for good: press **Delete** twice.

Both need a second press within three seconds, so one wrong key never costs you an outfit.

### 3 · Change anywhere

Press **F2**, choose a packed outfit and press **Enter**. The screen fades to black and you come back changed.

![Lucia in her Bandit outfit with the red quilted backpack, talking to Jason by the river](docs/screens/lucia-city.jpg)

*Lucia in her Bandit outfit, changed in the middle of town.*

You can't change while driving, swimming or falling, or within 8 seconds of shooting or getting hurt.

## The bags

Every bag is an original model with its own leather, stitching and metalwork, by the fictional label *Casa Vice*. Choose **Style** and **Color** in the F2 panel. The bag changes on your character straight away.

![All four bags in all five colors](docs/screens/bags.jpg)

*Rendered preview. Colors shift slightly with the game's lighting.*

| Character | Styles | Colors |
| --- | --- | --- |
| **Lucia** | Quilted backpack · Weekend bag | White · Pink · Red · Yellow · Army green |
| **Jason** | Leather backpack · Travel holdall | White · Black · Red · Army green · Yellow |

### Lucia

A quilted backpack with chain straps, and a weekend bag with a strap across the body.

![Lucia with the quilted backpack in white from behind and in front, and in red](docs/screens/lucia-backpack.jpg)

![Lucia with the pink quilted backpack, the yellow weekend bag and the red weekend bag](docs/screens/lucia.jpg)

### Jason

A leather backpack with buckled straps, and a long travel holdall worn low across the back.

![Jason with the red travel holdall and the black leather backpack](docs/screens/jason.jpg)

The bags are fitted to each character's body and follow the spine as they move. They don't bend like cloth, so a strap can still clip slightly through bulky jackets or hoods, or when the arms are crossed or the body leans far forward.

The bags stay put, whatever the moves. We asked Jason to check:

https://github.com/user-attachments/assets/1b3610b3-542a-4e66-81d4-dbba7ad6b8ee

*That brown weekender isn't out yet. More bags are coming in a later update.*

### Bag on bikes

The bag comes off when you get into a vehicle and returns when you get out. Press **4** in the panel to keep it on while you ride a motorbike, bicycle or quad. This is off by default.

![Lucia pulling a wheelie with the red quilted backpack on and Jason riding behind her](docs/screens/bike.jpg)

![Lucia riding with the quilted backpack, Jason with the travel holdall, and Jason pulling a wheelie with the leather backpack](docs/screens/bikes.jpg)

*Works with backpacks and shoulder bags, wheelies included.*

## Controls

| Where | Action | Key |
| --- | --- | --- |
| Open trunk | Take the bag out / put it back | B |
| Anywhere | Open the bag | F2 |
| Panel | Choose an outfit, style or color | ↑ ↓ |
| Panel | Pack into an empty place / put the outfit on | Enter |
| Panel | Change the name, style or color | ← → |
| Panel | Replace an outfit with what you're wearing | Space, twice |
| Panel | Take an outfit out for good | Delete, twice |
| Panel | Hair: keep yours / use the packed hair | 3 |
| Panel | Bag on bikes: on / off | 4 |
| Panel | Close | Backspace |

You need a keyboard: F2, B, 3, 4 and Delete have no controller buttons yet.

**Change the keys.** Close the game and open `scripts\.data\outfit_bag.json` in the runner folder. Add `"key":"F3"` for the panel or `"trunk_key":"G"` for the trunk, using the keys you want. Keep the commas between entries intact.

## Troubleshooting

- **The bag is completely black?** The texture plugin can't find your game. Look in `vise.log` for `[vise-textures] game folder was not found`, then run the installer again.
- **You carry a plain backpack?** The new models only load when the game starts. Restart it once.
- **No option at the trunk?** The trunk has to be open. Stand close to it, within about a metre of the bumper, and wait a second, or drive the car briefly and try again.
- **Your hair didn't change with the outfit?** Press **3** in the panel until it says *The hair you packed it with*, then put the outfit on again.
- **An outfit says "Not loaded yet"?** The game hasn't loaded those clothes. Visit a wardrobe, then try again.
- **"Go indoors to pack an outfit"?** Packing works inside buildings. Changing works anywhere.
- **The bag appears a few seconds late?** That is on purpose. The mod waits until you have been playing for 5 seconds, so it can't disturb loading.
- **B or F2 does something else too?** Another mod uses the same key. [Choose a different one](#controls).

If you report a problem, include your runner and version, and the lines in `vise.log` that contain `outfit_bag` or `vise-textures`. Remove personal folder names first.

## Uninstalling

Close the game and delete these from the runner folder:

- `scripts\outfit_bag.luau` and the folder `scripts\outfit_bag`
- `mods\textures\outfit_bag`
- the files in `mods\stream\addon` that start with `obag_`
- `scripts\.data\outfit_bag.json`, if you also want to delete your packed outfits

If the installer made the `game` link and no other mod needs it, delete **the link itself**. Don't open it and delete what is inside: those are your real game files.

## Credits

Built on [VISE](https://github.com/letilav0/VISE) by letilav0, using its UI kit, body prop library and model and texture tools. Created by **1FalseMemory**. Mod and bag designs made with Claude Code. This is an independent Story Mode mod.

## License

The original script, installer and bag designs are available under the [MIT License](LICENSE). The packed models use a material setup from the game. Grand Theft Auto VI and its assets belong to their owners. Outfit-Bag is not affiliated with or endorsed by Rockstar Games or Take-Two Interactive.
