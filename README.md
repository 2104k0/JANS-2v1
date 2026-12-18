# JANS 2v1

Three-player private matches for [Just Another Night Shift](https://store.steampowered.com/app/2331130/Just_Another_Night_Shift/).

The mod turns the host's 2v2 room into a three-player room. Two players form one team, and the remaining player forms the other. The game continues to use its normal 2v2 rules and alternates guard and thief roles between rounds.

**Only the Windows host needs the mod.** Guests can use the Steam version, including Steam Deck.

## Install (Windows host)

1. Close Just Another Night Shift.
2. Download and extract the installer from [Releases](https://github.com/2104k0/JANS-2v1/releases).
3. Run `Install.cmd` and follow the prompt if the game installation is not detected.
4. Launch the game, create a private room, enable **2v1**, and invite two friends.

For a custom Steam library, you can also run from PowerShell:

```powershell
.\Install.ps1 -GameDir 'E:\SteamLibrary\steamapps\common\JustAnotherNightShift'
```

Friends should leave any previous rooms before accepting a new invitation. The lobby uses a fixed team assignment (host + second guest vs. first guest). Team roles alternate between rounds, and the original shuffle control is disabled on the host.

## Compatibility and status

- Steam app ID: **2331130**
- Supported Steam build: **24818569**
- Windows host only; original guests on other supported platforms may connect.
- This is an unofficial, experimental mod for private rooms. The game update may require a new patch.
- The installer verifies the SHA-256 of the local base game archive and each reconstructed asset in the finished patch. Pak container byte order can vary between builds.
- Vanilla guests have been observed connecting to a patched host. Full-round testing is still in progress. Some remote-player UI elements or dog behavior may differ with an unpatched client.

## Uninstall

Close the game and run `Uninstall.cmd`, or delete only `JANS_2v1_P.pak` from:

```text
JustAnotherNightShift\JustAnotherNightShift2\Content\Paks\
```

The installer adds that separate archive. It does not replace the original game archive or executable.

## How it works

The repository contains a byte-level delta manifest and the installer. The installer reconstructs the modified assets from the user's own local game archive and builds an Unreal Engine patch archive with [repak](https://github.com/trumank/repak). The official Windows repak release is pinned and checked by SHA-256.

The changes cover the three-player room capacity, the authoritative match-start gate, the unused fourth pawn, solo-thief death handling, team selection, and guard dog targeting. The stock game assets and executable are not distributed here.

## Русский

Мод позволяет играть в **2 на 1** в закрытой комнате. Устанавливать его нужно только на компьютер хоста под Windows. Друзьям, в том числе владельцам Steam Deck, дополнительная установка не нужна.

1. Закройте игру и распакуйте архив с установщиком из раздела Releases.
2. Запустите `Install.cmd`.
3. Откройте игру, создайте приватную комнату, включите **2v1** и пригласите двух друзей.

Для удаления запустите `Uninstall.cmd` при закрытой игре. Поддерживается Steam-сборка **24818569**.
