# War Commander: Panmunjom 1976

Command the engineer convoy sent to remove the poplar tree at Panmunjom in August 1976. In this four-chapter strategy game, the historical operation gives way to an alternate timeline when two couriers miss their evening radio check. Move battlegroups on the campaign map, then command their units in real-time battles where their direction of arrival determines where they deploy.

[Play in a desktop browser or download the Windows edition on itch.io](https://wdweer123.itch.io/panmunjom-1976).

## Run from source

1. Open Godot **4.7.2** (standard edition). The project uses GDScript and the GL Compatibility renderer.
2. In the project manager, choose **Import** and select `project.godot`. Let Godot finish importing the assets.
3. Press **F5** to start the game. Godot opens the main menu from `scenes/main.tscn`.

Choose **New operation** to start the campaign. In battle, left-click to select, right-click to give an order and press **Space** to pause. The main menu includes a tutorial and a language switch for English and Korean.

## Project layout

| Path | Contents |
| --- | --- |
| `scenes/` and `scripts/` | Game entry point, campaign state, map UI and battle simulation |
| `assets/` | Campaign maps, field audio, music, cinematics, artwork and translations |
| `shaders/` | Terrain and battlefield rendering |
| `web/` | Browser loading screen and custom HTML export shell |

## Credits

The historical photographs, map data, typefaces, building textures and score have individual credits and usage terms. See the [release credits](assets/distribution/RELEASE-CREDITS.txt) and [font notices](assets/distribution/fonts). The prologue also identifies its archival sources on screen.
