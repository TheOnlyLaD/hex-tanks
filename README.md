# Treadful Magic

![The title screen, with the name in big cardboard letters](title.png)

Wizards in tanks. Win a point and you make a rule for everyone. Lose and you bolt something awful onto your tank.

For 2 to 4 players online, or practise against bots. The game was called Hex Tanks before version 6.1.

## [Download Treadful Magic for Windows](https://github.com/TheOnlyLaD/treadful-magic/raw/main/TreadfulMagic-Windows.zip)

Version 6.1, about 53 MB. That link always gets the newest version. See [what's new](WHATS-NEW.md).

![Four wizard tanks fighting on a cardboard arena](screenshot.png)

## Start playing

1. Download the zip, right-click it and choose **Extract All**.
2. Open **TreadfulMagic.exe**. You need 64-bit Windows.
3. Windows may say it doesn't recognise the app, because the game isn't signed by a company. If you trust whoever sent you here, click **More info**, then **Run anyway**.
4. If the firewall asks, allow it, or online play may not work.

New to the game? Click **New here? Learn in 30 seconds** on the title screen.

## Play online

1. One player clicks **Host a game** and shares the four-letter code.
2. Everyone else types the code and clicks **Join**.

If the code doesn't work:

- Check that everyone's version starts with 6. It's in the bottom right corner of the title screen. If someone's doesn't, they need to download the game again.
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
| 1 to 4 | Taunt |
| Esc | Menu |
| F11 | Fullscreen |

You can also use a controller. The game shows its buttons on screen. If the game runs slowly, choose lower graphics in **Settings**.

## The code

The whole game is in the [game](game) folder. To open it, import `game/project.godot` in Godot 4.8. Every version since 3.3 is a commit in the [history](https://github.com/TheOnlyLaD/treadful-magic/commits/main), so you can see exactly what changed.

Made with AI, in [Godot Engine](https://godotengine.org/license), which is free under the MIT license. The fonts, Lilita One and Nunito, are under the SIL Open Font License. Their license files are in [game/fonts](game/fonts).
