# JANS 2v1

![JANS 2v1 banner — two thieves versus one guard](assets/banner.png)

*Original game artwork by JANS, arranged for this mod.*

Three-player private matches and team selection for [Just Another Night Shift](https://store.steampowered.com/app/2331130/Just_Another_Night_Shift/).

## Features

- **Three game modes:** 1v1, 2v1 and 2v2.
- **Team selection:** choose which two players team up in a 2v1 match before starting.
- **Random starting roles:** the game's coin toss chooses the guard and thief teams as usual.
- **Host-only installation:** guests can join using the stock Steam game, including Steam Deck.

## Install (Windows host)

1. Close Just Another Night Shift.
2. Download and extract the installer from [Releases](https://github.com/2104k0/JANS-2v1/releases).
3. Run `Install.cmd` and follow the prompt if the game installation is not detected.
4. Launch the game, open **Create a room**, and find **Players**.
5. Click the mode selector to cycle **1v1 → 2v2 → 2v1**. Keep the room private and invite your friends.
6. In 2v1, use **Shuffle** to cycle through the three possible team compositions before pressing Start.

For a custom Steam library, you can also run from PowerShell:

```powershell
.\Install.ps1 -GameDir 'E:\SteamLibrary\steamapps\common\JustAnotherNightShift'
```

If another version of the mod is installed, uninstall it using the installer from that release before upgrading. Friends should leave any previous rooms before accepting a new invitation. The waiting screen may show four placeholder slots in 2v1; the mode starts when three players have joined.

## Compatibility

- Steam app ID: **2331130**
- Supported Steam build: **24818569**
- Windows host; guests use the stock game.
- An unofficial mod for private rooms. A game update may require a new patch.

## Uninstall

Close the game and run `Uninstall.cmd`, or delete only `JANS_2v1_P.pak` from:

```text
JustAnotherNightShift\JustAnotherNightShift2\Content\Paks\
```

## How it works

The installer reconstructs a separate Unreal Engine patch archive from your local game files using a byte-level delta manifest and [repak](https://github.com/trumank/repak). It checks the SHA-256 hashes of the base archive and every reconstructed asset. The original game archive and executable remain intact.
