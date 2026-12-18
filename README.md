# JANS 2v1

Three-player private matches and team selection for [Just Another Night Shift](https://store.steampowered.com/app/2331130/Just_Another_Night_Shift/).

The Windows listen-server host gets a third mode alongside the original 1v1 and 2v2. In 2v1, two players form one team and the remaining player forms the other. Before starting, the host can cycle who plays together. The game's normal coin toss still randomly chooses which team starts as guards or thieves.

**The mod is installed on the Windows host.** Guests can join using the Steam game. This host-only setup was playtested with the first 2v1 build, including an unmodified Steam Deck guest.

## Install (Windows host)

1. Close Just Another Night Shift.
2. Download and extract the installer from [Releases](https://github.com/2104k0/JANS-2v1/releases).
3. Run `Install.cmd` and follow the prompt if the game installation is not detected.
4. Launch the game, open **Create a room**, and find **Players**.
5. Click the mode selector to cycle **1v1 → 2v2 → 2v1**. Keep the room private and invite your friends.
6. In 2v1, use the existing Shuffle control to cycle through the three possible team compositions before pressing Start. The coin toss determines roles as usual.

For a custom Steam library, you can also run from PowerShell:

```powershell
.\Install.ps1 -GameDir 'E:\SteamLibrary\steamapps\common\JustAnotherNightShift'
```

If another release is installed, uninstall it with the installer from that release before upgrading. Friends should leave any previous rooms before accepting a new invitation. The original waiting screen may still show four placeholder slots in 2v1; the mode starts when three players have joined.

## Compatibility and status

- Steam app ID: **2331130**
- Supported Steam build: **24818569**
- Windows host; guests use the stock game.
- This is an unofficial, experimental mod for private rooms. A game update may require a new patch.
- The installer verifies the SHA-256 of the local base game archive and each reconstructed asset in the finished patch. Pak container byte order can vary between builds.
- Version 0.1.0 was playtested with three players, including vanilla guests. Full completion of the configured round sequence was not verified.
- Version 0.2.0 restores both stock modes and adds the mode selector and team choices. The selector and creation of a private 2v1 room were checked in-game. All three team configurations and a complete match still need multiplayer validation.
- Some vanilla spectator HUD behavior remains unchanged. Teammate stamina is not a replicated pawn property in the inspected game build, so a host-only mod cannot reliably display it for all guests.

## Uninstall

Close the game and run `Uninstall.cmd`, or delete only `JANS_2v1_P.pak` from:

```text
JustAnotherNightShift\JustAnotherNightShift2\Content\Paks\
```

The installer adds that separate archive. It does not replace the original game archive or executable.

## How it works

The repository contains a byte-level delta manifest and the installer. The installer reconstructs the modified assets from the user's own local game archive and builds an Unreal Engine patch archive with [repak](https://github.com/trumank/repak). The official Windows repak release is pinned and checked by SHA-256.

The changes cover mode selection, room capacity, authoritative match start, team assignments, unused pawns, solo-thief death handling, and dog targeting. The game assets and executable are not distributed here.

## Русский

Мод добавляет режим **2 на 1** в закрытые комнаты рядом со штатными 1 на 1 и 2 на 2. Патч нужен только хосту под Windows. Друзьям, включая владельцев Steam Deck, установка не требуется для подключения к протестированному первому варианту.

1. Закройте игру, распакуйте архив с установщиком из раздела Releases и запустите `Install.cmd`.
2. Откройте игру, создайте приватную комнату. В блоке **Players** переключите режим на **2v1**.
3. Пригласите двух друзей. Перед началом используйте Shuffle для выбора состава команд. Стороны выбираются штатной монеткой.

Для удаления запустите `Uninstall.cmd` при закрытой игре. Поддерживается Steam-сборка **24818569**. Новые командные комбинации версии 0.2.0 ещё требуют полного сетевого теста.
