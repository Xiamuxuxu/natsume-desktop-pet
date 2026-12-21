# Natsume Desktop Pet · 夏目桌宠

[English](README.md) | [简体中文](README.zh-CN.md)

Natsume and Nyanko-sensei live in a corner of your Mac. They watch cherry blossoms, share watermelon, chase maple leaves and build a snow cat. Click either character to interact, or leave them to enjoy the season.

![Four winter scenes with Natsume and Nyanko-sensei](动作试片/冬季四款-0.87.png)

## Features

- **Four seasons.** Follow the date on your Mac or pick a season. Each season remembers your last choice of four outfits.
- **Seasonal stories.** Play a numbered action on demand. Idle playback also includes special scenes, like giving a little snow spirit a scarf.
- **Desktop controls.** Drag either character, move them to a corner, or choose a size from 75% to 125%. Click Natsume to change outfits or wake him up. Click Nyanko-sensei to pet him.
- **Chinese voice commands.** Ask for the time, move the pet, or open apps and desktop files. The microphone starts off. You can use a single command or keep listening across several turns.

## Requirements

- macOS with Swift, Clang and the macOS SDK from Xcode or Command Line Tools. Tested on Apple silicon with macOS 27.
- Git and [Git LFS](https://git-lfs.com/), plus access to this private repository.

## Quick start

Download the runtime assets first. The original videos and animation experiments can wait.

```sh
git lfs install
GIT_LFS_SKIP_SMUDGE=1 git clone https://github.com/Xiamuxuxu/natsume-desktop-pet.git
cd natsume-desktop-pet
git lfs pull --include="Assets/**"
./build.sh
open 夏目桌宠.app
```

The build creates the pet, the voice launcher (`呼叫夏目.app`) and the uninstaller (`卸载夏目桌宠.app`) in the project directory. Keep them together. Run `git lfs pull` to fetch the rest of the media.

## Configuration

Right-click Natsume or open **夏目** in the menu bar. Choose **选择季节 → 冬** and then **冬季动作** to try the four winter scenes. **立即随机一次** draws from the seasonal pool, which also includes the snow spirit.

Choose **打开连续语音** to start listening. Pause briefly between commands. Say **结束** or select **现在关麦** to stop. In single-command mode (**听我说一句**), saying **打开** on its own starts continuous listening. Once the microphone is off, use the menu or launcher to start again.

The interface and commands are in Chinese. Responses cover supported commands and short greetings. The optional Paraformer model is installed separately. See the [usage guide](docs/usage.md) for voice settings and permissions.

## Development

```sh
./build.sh --pet-only
bash scripts/TestSeasonalActions.sh
bash scripts/TestVoiceSession.sh
```

Run the tests after building the pet. Each test uses a separate app bundle. The voice test simulates input without recording audio.

## Repository layout

| Path | Contents |
| --- | --- |
| [Sources/](Sources/) | Swift app, voice controls and C rendering code |
| [Assets/](Assets/) | Outfits, scenery, motion data and sprites |
| [Tools/](Tools/) | Asset preparation, previews and helper apps |
| [scripts/](scripts/) | Build and test scripts |
| [tests/](tests/) | Swift tests for animation and voice sessions |
| [docs/](docs/) | [Usage](docs/usage.md), [animation notes](docs/animations.md) and [design notes](docs/产品定位.md) in Chinese |
| [动作试片/](动作试片/) | Source clips, previews and earlier animation studies |

## Technology

The app uses Swift and AppKit for the desktop window and menus, C for pixel processing, and LZFSE for compressed animation data. Voice recognition uses macOS dictation or an optional local Paraformer model.

## License

This is an unofficial fan project for personal learning. No license is included for redistribution of the code or artwork.
