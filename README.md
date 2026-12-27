# Treadful Magic

![The title screen, with the name in big cardboard letters](title.png)

Wizards in tanks. Win a point and you make a rule for everyone. Lose and you bolt something awful onto your tank.

For 2 to 4 players online, or play with bots. The game was called Hex Tanks before version 6.1.

- **Five modes:** free for all, 2v2 teams, Chaos, Boss Fight and Golden Hat
- **30 maps,** with toy trains, planets that bend shots, a haunted house and a fairground
- **58 upgrades, 31 house rules and 45 fusions** to find
- **Custom matches,** where the host changes the numbers and switches off any card, rule or map
- **Three themes:** Cardboard Craft, Midnight Magic and Living Manuscript

## [Download Treadful Magic for Windows](https://github.com/TheOnlyLaD/treadful-magic/raw/main/TreadfulMagic-Windows.zip)

Version 7.0, about 63 MB. That link always gets the newest version. See [what's new](WHATS-NEW.md).

![Four wizard tanks fighting around a toy train, with meteors falling and a hole pulling them in](screenshot.png)

## What it looks like

| | |
|---|---|
| ![A tank wearing the golden hat on a spinning carousel while the others chase it](pictures/golden-hat.jpg) | ![Tanks firing past two planets on a glowing purple arena](pictures/midnight-magic.jpg) |
| **Golden Hat:** wear the hat for 15 seconds to win the round. | **Midnight Magic,** on a space map where planets bend your shots. |
| ![Tanks fighting between slamming doors on the page of an old book](pictures/living-manuscript.jpg) | ![Tanks around open and closed trapdoors in the dark](pictures/trapdoor-hall.jpg) |
| **Living Manuscript,** in a haunted house with slamming doors. | **Trapdoor Hall:** mind the floor. |

Bolts take their shape, face and trail from the cards on your tank.

## Start playing

1. Download the zip, right-click it and choose **Extract All**.
2. Open **TreadfulMagic.exe**. You need 64-bit Windows.
3. Windows may say it doesn't recognise the app, because the game isn't signed by a company. If you trust whoever sent you here, click **More info**, then **Run anyway**.
4. If the firewall asks, allow it, or online play may not work.

New to the game? Click **New here? Learn in 30 seconds** on the title screen. **Play with bots** lets you try any mode on your own.

## Play online

1. One player clicks **Host a game** and shares the four-letter code.
2. Everyone else types the code and clicks **Join**.

If the code doesn't work:

- Check that everyone's version starts with 7. It's in the bottom right corner of the title screen. If someone's doesn't, they need to download the game again. From 7.0 on, the title screen shows a button when a newer version is out.
- Join by address instead. The host clicks **Copy** next to **Your address** and sends it to friends in a private message. It's the host's internet address, so don't post it publicly. Friends click **Join by address**, paste it in and click **Join**.
- Let someone else host. Some home networks won't connect to each other directly.

If you drop out in the middle of a match, join again with the same name to get your tank back. A bot drives it until then.

## Controls

| | |
|---|---|
| WASD | Drive |
| Mouse | Aim and cast |
| Space or right click | Ward shots back |
| Shift | Hop |
| Hold Tab | See what everyone's cards and the house rules do |
| 1 to 4 | Taunt |
| Esc | Menu |
| F11 | Fullscreen |

You can also use a controller. The game shows its buttons on screen. If the game runs slowly, choose **Graphics: Low** in **Settings**. Midnight Magic is the heaviest theme.

## The code

The whole game is in the [game](game) folder. To open it, import `game/project.godot` in Godot 4.8. Every version since 3.3 is a commit in the [history](https://github.com/TheOnlyLaD/treadful-magic/commits/main), so you can see exactly what changed.

Made with AI, in [Godot Engine](https://godotengine.org/license), which is free under the MIT license. The fonts, Lilita One and Nunito, are under the SIL Open Font License. Their license files are in [game/fonts](game/fonts).
