# Pig Farm Simulator · 养猪场模拟器

**[中文说明](README.zh-CN.md)** · **[Play in your browser](https://yilinzhang130.github.io/pig-farm-simulator/)** · **[Download](#download)** · **[Trailer](https://github.com/yilinzhang130/pig-farm-simulator/raw/main/press/trailer.mp4)**

<h2 align="center"><a href="https://yilinzhang130.github.io/pig-farm-simulator/">🐖 Play now in your browser</a></h2>
<p align="center">Nothing to install. For a computer with Chrome, Edge or Safari. The first visit loads 22 MB.</p>

<p align="center"><a href="https://github.com/yilinzhang130/pig-farm-simulator/raw/main/press/trailer.mp4"><img src="press/trailer-poster.jpg" alt="Ten pigs in front of a farm, with a play button" width="720"></a></p>
<p align="center"><b><a href="https://github.com/yilinzhang130/pig-farm-simulator/raw/main/press/trailer.mp4">▶ Get the trailer: 28 seconds, 6 MB</a></b></p>

Start with one pig barn. End with six-storey pig buildings, your own meat factory and thousands of employees. A free, open-source management game seen from above, in English and Chinese.

## What is in the game

- **24 real pig breeds.** Meishan, Jinhua, Duroc, Mangalica, Iberian and more, each with its own strength and its own farm plan.
- **Real farm work.** Feed, clean, vaccinate, help a birth, treat real diseases with real medicine, and call the surgeon.
- **Showers.** People shower and change at every barn door. Skip it, and one sick pig becomes a barn full of them.
- **Illness you can watch.** Real diseases travel from pig to pig, on boots, on lorries and through the air. See who can catch it, shut it in, and read afterwards how it got in.
- **Feed is a strategy.** Maize, soybean meal, wheat and local feeds each have a moving price. Choose a recipe for every age, buy ahead, and keep it dry.
- **A modern AI farm.** Microphones that hear coughs, cameras that weigh pigs, inspection robots and a control room.
- **Your own meat factory.** Fresh cuts, sausage, bacon, and hams that gain value as they age.
- **A pig company.** Six-storey buildings, sites in eight regions, managers and contract farmers. Walk onto any floor, choose how every group of 1,000 pigs is raised, take big orders, and sell pork across the sea.
- **Buildings that move.** Move, turn or resize a pen or a barn with the pigs inside.
- **Always a next step.** Rent or buy more land, grow your own feed, raise pigs for other companies, and collect four permits in any order. The telephone rings every few minutes.
- **Six rivals.** They compete for your orders, your land and your people. Fight them, befriend them or buy them.
- **Autopilot.** Hand over one part of the farm, or all of it, and watch.

Pigs grow in real time, about 15 minutes from birth to market. They keep growing while you are away, and none die in that time.

| | |
|---|---|
| ![The modern AI farm](press/screenshots/01-ai-farm.jpg) | ![A shower at every barn](press/screenshots/02-shower.jpg) |
| ![Six-storey pig buildings](press/screenshots/07-six-storey-buildings.jpg) | ![The meat factory](press/screenshots/05-meat-factory.jpg) |
| ![Breeds on straw](press/screenshots/11-breeds-on-straw.jpg) | ![Winter on the farm](press/screenshots/12-snow.jpg) |

The pictures show the Chinese version. The game opens in your computer's language, and a button on the first screen switches it.

## Play in your browser

**[Open the game](https://yilinzhang130.github.io/pig-farm-simulator/)**. Your farm is saved in that browser on that computer, so clearing the browser's data deletes it. Safari may also delete it when you have not opened the game for a week. The program below has finer light and shadows and is smoother on very big farms.

## Download

| Computer | File |
|---|---|
| Windows | [pig-farm-simulator-windows.zip](https://github.com/yilinzhang130/pig-farm-simulator/releases/latest/download/pig-farm-simulator-windows.zip) |
| Mac | [pig-farm-simulator-mac.zip](https://github.com/yilinzhang130/pig-farm-simulator/releases/latest/download/pig-farm-simulator-mac.zip) |
| Linux | [pig-farm-simulator-linux.tar.gz](https://github.com/yilinzhang130/pig-farm-simulator/releases/latest/download/pig-farm-simulator-linux.tar.gz) |

Unpack the file and open the game. There is nothing to install.

**Your computer will warn you the first time,** because the game does not carry a paid developer signature.

- **Windows:** choose *More info*, then *Run anyway*.
- **Mac:** try to open it once, then go to *System Settings › Privacy & Security* and choose *Open Anyway*.
- **Linux:** Chinese text needs a Chinese font on the computer, such as Noto Sans CJK.

It needs a graphics card with Vulkan, Direct3D 12 or Metal. Smooth play has only been measured on an Apple M4 Mac, at 61 pictures a second with 538 pigs. Reports from other computers are very welcome.

## How to play

Click a sign over a pen to have that job done first. Pick anyone up with the mouse and drop them where you need them.

| Key | What it does |
|---|---|
| W A S D, or drag the land | Move the view |
| Mouse wheel | Zoom |
| Q, E | Turn the view |
| R | Turn a gate while building, or a building while you move it |
| G | Put the gate on another side while moving or resizing a building |
| Shift | Build another |
| Space | Pause |

Not sure what to do? The card **What can I do now?** always shows the next step, its cost and the wait. Too much to do? Open **Autopilot**.

## Good to know

- [Every sound is a real recording](SOUNDS.md) of a pig, a bird or a tool. Piglets and coughs are silent until somebody shares a good one.
- [A country tune](SOUNDS.md#music) on guitar and harmonica, and a slower version of it on the farm. Both were written by an AI and are played with recordings of real instruments. One button turns only the music off.
- This is an early version. Automatic players have tested it far more than real people have.
- The Chinese text has not been checked by a native reader yet. Corrections are welcome.
- [What is real, and what is game](docs/what-is-real.md) lists the facts, the shortcuts and the sources. The game is not veterinary advice.

Found a problem or have an idea? [Open an issue](https://github.com/yilinzhang130/pig-farm-simulator/issues).

## Run it from the source

Get [Godot 4.8](https://godotengine.org/download), import this folder and press play. All pig bodies, buildings and textures are made by code in this project, and the [real recordings](SOUNDS.md) are included, so there is nothing else to fetch.

| Folder | What it holds |
|---|---|
| `scripts` | The game. Rules and graphics are kept apart, so the farm can run without a screen |
| `assets` | Baked models, textures, sounds and music |
| `tools` | The scripts that made the assets |
| `tests` | 132 groups of rule tests, a robot that plays with real clicks, and the picture taker |
| `press` | Pictures you may use to write about the game |

Run every rule test with `tests/all.sh <path to Godot>`.

## Licence

[MIT](LICENSE). You may use, change and share it, and even sell your own version, as long as you keep the licence note. The recordings of sounds and instruments are in the public domain. The browser version carries letters from Noto Sans SC under the [Open Font Licence](assets/font/OFL.txt). The game runs on [Godot Engine](https://godotengine.org/license), also MIT.
