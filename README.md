<div align="center">

<img src="Assets/icon.png" width="128" alt="">

# Nox

**A small bat that lives in your Mac's notch and keeps an eye on your day and your coding agents.**

[![Release](https://img.shields.io/github/v/release/KayXDev/Nox?label=release&color=5B6CFF)](https://github.com/KayXDev/Nox/releases/latest)
![macOS 26+](https://img.shields.io/badge/macOS-26%2B-1C1D24)
![Apple silicon](https://img.shields.io/badge/Apple%20silicon-M1%20or%20later-1C1D24)
![Swift](https://img.shields.io/badge/Swift-native-FF8A3D)
![Dependencies](https://img.shields.io/badge/dependencies-none-5B6CFF)
[![License: MIT](https://img.shields.io/badge/license-MIT-1C1D24)](LICENSE)

[Website and video tour](https://kayxdev.github.io/Nox/) · [Download](https://github.com/KayXDev/Nox/releases/latest) · [Features](#features) · [Installation](#installation) · [Usage](#usage) · [FAQ](#faq)

<img src="Assets/overview.png" width="820" alt="Four views of Nox open below the notch: the home screen while Claude Code works on a project, with the next meeting, a Join button and counters for unread mail and pull requests, a permission request with Deny and Allow buttons, a live diff of the file an agent is editing, and the summary of the day with meetings, reminders and unread mail">


</div>

## Overview

Nox hides behind the notch while nothing is happening. Move the pointer up and it peeks out; click and it opens into a small panel with your agents, your chat with Claude, your calendar, your music and more. Move away and it closes by itself. On a Mac without a notch it sits in the middle of the menu bar instead.

While it is closed you choose what it shows on each side of the notch: the weather, the battery, the time, a running timer and more. And when something happens on your Mac (you plug it in, change the volume, an agent finishes, a new version arrives) a short scene plays right there.

It is a native Swift app with no dependencies, no account and no server of its own. The interface is available in English and Spanish, and the built-in commands understand both.

## Features

| | |
|---|---|
| **Home at a glance** | The first tab shows what Nox and your agents are up to, today's date and weather, what is next on your day, your Mac's load as three rings, and one-click focus sessions, a timer, keep awake, dark mode and mute. |
| **Coding agents** | Follow the steps, changes, plans and questions of your Claude Code, Codex, Gemini CLI, Cursor, Copilot CLI, Antigravity, Hermes, Muse Code, OpenCode and Amp sessions. Answer Claude Code and Codex permission requests without leaving what you are doing, and see how much of your Codex plan you have used. |
| **Live code** | While an agent edits, see the lines it adds and removes, whether it uses its own tools or a shell command. Pin the panel to keep it open. |
| **Reply and start tasks** | Reply to a Claude Code session or prepare a new task in one of your projects, in one of your GitHub repos, or on files you drop on the notch. A repo you already have on the Mac opens as it is; one you do not is cloned first, into the folder you choose. Nothing is sent until you press Return. |
| **Session search** | Search everything you have discussed with Claude Code, by words or with a question, and continue that session in Claude or VS Code. |
| **Chat** | Talk to Claude with your own plan through Claude Code or with an API key, or pick OpenAI, Gemini, DeepSeek or a local model in Ollama or LM Studio. Keys stay in the Keychain. It reads text, PDF, Word documents and images, and it can act for you: reminders, your day, music, volume, opening apps and pages, focus sessions. With Claude it also searches the web when a question needs something current, and lists the pages it used under the answer. |
| **A window as context** | Drag Nox from the home screen onto any window to attach a picture of it to the chat. |
| **Morning summary** | Your meetings, reminders, unread mail and what your agents did, the first time you use your Mac each morning. |
| **Dictation and call notes** | Dictate into any app, offline, in any language your Mac can transcribe, with your own dictionary of names and saved phrases. Paste it as is, polished, translated or turned into a prompt, and see your words, time saved and streak. Nox can also transcribe a call and summarize it. |
| **“Hey Nox”** | A wake word (“Oye Nox” in Spanish) for hands-free commands and questions, answered aloud. Off by default. |
| **Your day** | The whole month with your events and reminders, a reminder before each meeting, and quick notes such as `dentista a las 17:00`. |
| **Music** | Whatever is playing in any app, the browser included, with play, skip, seek and volume. |
| **Mail and GitHub** | Summaries of your Apple Mail inbox, reply drafts, and your own rules to mark messages as read or flag them, with undo. Your pull requests and review requests. Nox never sends, moves or deletes mail. |
| **Telegram** | Get a message from your own bot when an agent finishes, fails or is waiting for you. Notifications only: permissions are still approved on the Mac. |
| **Files** | Drop files on the notch to keep them at hand, ask about them or send them to the Trash, and tidy your Downloads folder, with undo. |
| **Any Mac, notch or not** | On a screen without a notch (an iMac, a Mac mini, an older MacBook, an external display) Nox sits in the middle of the menu bar as a small tab, the whole bar, or nothing until you move the pointer up. It notices by itself; with several screens you choose which one it lives on. |
| **A hello when you open the lid** | Open your MacBook (or wake your Mac) and Nox drops out of the notch, waves and tells you one useful thing: your next event today, how long you were away, or the battery level. A sun by day, a moon at night. In the morning it steps aside for the day summary. |
| **Plugging in** | Plug in your Mac and a bolt of lightning crosses the notch and strikes Nox while the battery level counts up, with the charger's wattage and the time left when macOS knows them. Prefer something else? Choose liquid energy, a quiet glow around the notch, or nothing at all in Settings. |
| **Small moments** | Seven more scenes play in the notch, each with a switch in Settings → Moments. Low battery: Nox droops and the bar drains to what is left. Headphones connect: a pair drops onto its ears and it dances over an equalizer. A display connects: a monitor draws itself and lights up with its name and resolution. An agent finishes: confetti, a tick, the project, the lines changed and its last words. A reminder comes due: a bell rings with what you wrote, then the notice with its button. A download finishes: the file lands with its name and size, and a tap shows it in Finder (off until you turn it on). The end of the day: the sun sets and Nox tells you what you got done. If something is already in front, you get the usual notice instead. |
| **Your week** | On Sunday evening Nox sums up the last seven days: agent tasks, focus time, chat questions, dictations, permissions and files, each with a bar per day and the change from the week before. Open it any time from the cave. It is built on your Mac from Nox's own counters, with no AI. |
| **Clipboard and screenshots** | In Files, **Copied** keeps the last 30 things you copied (text, images, files): one click puts one back on the clipboard, or drag it out. **Screenshots** shows your latest ones to copy, open or drag. The clipboard history is off until you turn it on and lives in memory only. |
| **Full-screen friendly** | Over a full-screen app or game, opening Nox and pressing its buttons does not take the keyboard away from it. |
| **Notch widgets** | Choose what sits on each side of the closed notch in Settings → Widgets: Nox, battery, time, date, weekday, weather, processor, memory, network speed, free space, volume, what is next today, reminders, unread mail, pull requests, keep-awake, a running timer or the music playing. Put two on one side and they take turns. Keep them always visible, or let them appear only when something is happening. |
| **Mac controls** | A Controls tab in the panel: volume and mute, where the sound plays (speakers, AirPods, a display), dark mode, keep the Mac awake and turn the display off. |
| **Volume in the notch** | Change the volume or mute and a bar drops out of the notch and follows each key press. Optionally, Nox handles the volume keys itself so the macOS overlay does not show on top. |
| **Quick timers** | One click in the Controls tab, or "timer 10 minutes" in the chat. The countdown stays in the notch, turns red in the last seconds and ends with a bell. |
| **Updates** | Nox tells you when there is a new version and installs it with one click. While it does, the notch shows the download filling up, megabyte by megabyte, then the install and a green check before Nox reopens. |
| **A pet, too** | Nox levels up, eats, hunts fireflies and brings things back. Dress it with 16 colors and 28 accessories, up to seven at a time. As an adult it wears an emblem on its forehead for what you do most with it; in the wardrobe you can pick another, or none. |

### See it in action

<table>
<tr>
<td width="50%"><img src="Assets/open.gif" alt="Nox peeks out of the notch and opens into its home screen"><br><b>Peek and open.</b> Hidden until you need it.</td>
<td width="50%"><img src="Assets/agents.gif" alt="An agent works step by step, asks for permission and its code changes appear line by line"><br><b>Agents.</b> Steps, permissions and live code.</td>
</tr>
<tr>
<td><img src="Assets/search-chat.gif" alt="Searching past Claude Code sessions with a question, then asking the chat how the Mac is doing"><br><b>Search and chat.</b> Past sessions and quick answers.</td>
<td><img src="Assets/day.gif" alt="The month view with events, a new reminder being typed and the morning summary"><br><b>Your day.</b> Calendar, reminders and the morning summary.</td>
</tr>
<tr>
<td><img src="Assets/music-voice.gif" alt="The music player, then dictation and the wake word shown on the closed notch"><br><b>Music and voice.</b> Playback, dictation and “Hey Nox”.</td>
<td><img src="Assets/pet.gif" alt="Nox in its cave, then trying on colors and accessories from its wardrobe"><br><b>The pet.</b> A cave, a wardrobe and 16 colors.</td>
</tr>
<tr>
<td><img src="Assets/charging.gif" alt="A bolt of lightning crosses the notch and strikes Nox, which shakes it off and smiles while the battery level counts up to 74 percent"><br><b>Plugging in.</b> Lightning, liquid energy or a quiet glow, your choice.</td>
<td><img src="Assets/hello.gif" alt="Nox drops out of the notch, bounces, waves its wings and says good morning with the next event of the day, next to a small sun"><br><b>Opening the lid.</b> A wave and the next thing on your day.</td>
</tr>
<tr>
<td><img src="Assets/done.gif" alt="Nox jumps under falling confetti while a green tick draws itself next to the project name, the lines changed and the agent's last message"><br><b>An agent finishes.</b> Confetti, the project and what it said.</td>
<td><img src="Assets/headphones.gif" alt="A pair of headphones drops onto Nox, which starts dancing next to the name AirPods Pro and a moving equalizer"><br><b>Headphones connect.</b> Nox puts them on and dances.</td>
</tr>
<tr>
<td><img src="Assets/widgets.gif" alt="The closed notch showing, in turn, the weather, the volume, the network speed, the date and free space, reminders, the battery and the processor load"><br><b>Notch widgets.</b> Pick what sits on each side of the notch.</td>
<td><img src="Assets/controls.gif" alt="The Controls tab: the volume slider moves, dark mode and keep awake turn on, and the sound output switches to AirPods Pro"><br><b>Mac controls.</b> Volume, sound output, dark mode and keep awake.</td>
</tr>
<tr>
<td><img src="Assets/volume.gif" alt="A volume bar drops out of the notch and follows each key press; muted, it turns red and Nox falls asleep"><br><b>Volume in the notch.</b> Up, down or mute, right where you look.</td>
<td><img src="Assets/timer.gif" alt="A countdown runs in the closed notch, turns red in the last seconds and ends with a ringing bell"><br><b>Quick timers.</b> A countdown in the notch and a bell at the end.</td>
</tr>
<tr>
<td><img src="Assets/update.gif" alt="Nox eats a new version while a bar fills with the megabytes downloaded, then installs it and shows a green tick"><br><b>Updates you can watch.</b> Download, install, done.</td>
<td><img src="Assets/emblem.gif" alt="Nox in its cave while the emblem on its forehead changes: a moon, a leaf, a star, nothing and a hammer"><br><b>The emblem.</b> Earned by what you do, or the one you pick.</td>
</tr>
<tr>
<td><img src="Assets/week.png" alt="The weekly summary: agent tasks, focus time, chat questions, dictations, permissions and files, each with a small bar chart of the last seven days"><br><b>Your week.</b> What you and your agents got done, day by day.</td>
<td><img src="Assets/clipboard.png" alt="The Copied list in Files: a terminal command, a link, an image, a PDF and an address, each with the app it came from and how long ago"><br><b>Copied.</b> The last things you copied, one click away.</td>
</tr>
</table>

<div align="center">
<img src="Assets/outfits.png" width="820" alt="Fourteen versions of Nox in different colors, moods and outfits: wizard, party, winter, cowboy, queen, beach, sleepy, dancing, thinking, baby, gentleman, pirate and king">
</div>

## Installation

1. Download `Nox.dmg` from the [latest release](https://github.com/KayXDev/Nox/releases/latest).
2. Open it and drag **Nox** onto **Applications**.
3. Open Nox. macOS blocks Nox the first time because it is not notarized by Apple. Go to **System Settings → Privacy & Security**, **scroll almost all the way to the bottom** and click **Open Anyway**. You only need to do this once.

Or with [Homebrew](https://brew.sh):

```bash
brew tap kayxdev/nox https://github.com/KayXDev/Nox
brew install --cask kayxdev/nox/nox
```

From then on Nox checks GitHub for new versions and offers to install them; you can turn that off in Settings.

**Requirements:** a Mac with Apple silicon and macOS 26 or later, with or without a notch.

The first time you open it, Nox introduces itself in six short steps: how it works, where it lives on your screen, connecting your agents, which permissions it uses and what for, what you want to see next to the closed notch, and its two shortcuts. You can skip it, and see it again from Settings.

<div align="center">
<img src="Assets/welcome.png" width="820" alt="Four of the welcome steps inside the notch: Nox says hello and explains how to open it, where it has settled on this Mac, a list of the agents found on the Mac with a Connect button each, and the optional permissions and what each one is for">
</div>

On a screen without a notch, the second step lets you choose how Nox shows up; you can change it later in Settings.

<div align="center">
<img src="Assets/no-notch.png" width="820" alt="Nox on a screen without a notch: a small tab with the bat in the middle of the menu bar, the wider bar it grows into while music plays, and the welcome step that offers three choices: Tab, Bar or Hidden">
</div>

## Usage

| Gesture | Result |
|---|---|
| Move the pointer to the notch | Nox peeks out. In Settings it can also open on hover. |
| Click the notch | Opens the panel |
| Move the pointer away | Closes it. A click anywhere else closes it at once. |
| Drag files onto the notch | Keep them at hand, ask about them in the chat, hand them to Claude Code or feed them to Nox (Trash) |

| Shortcut | Action |
|---|---|
| **Control + Option + N** | Open the chat |
| **Control + Option + D** | Dictate into the app in front: press, speak and press again, or hold it while you speak |

Both shortcuts can be changed in Settings, which you open from the gear in the panel. Settings is split into pages (General, Moments, Widgets, Tabs, Agents, Chat, Voice, Your day, Music and clipboard, Connections, Shortcuts, Permissions, and Version and data) with a search field that looks through all of them, a language picker (your Mac's language, English or Spanish) and an option to keep Nox in the Dock.

<div align="center">
<img src="Assets/settings.png" width="820" alt="Two pages of the Settings window: Widgets, with a preview of the notch, a picker for each side and the city for the weather, and Moments, with a switch for each scene">
</div>

### Widgets, controls and timers

| Where | What you can do |
|---|---|
| **Settings → Widgets** | Choose what sits on the left and on the right of the closed notch, optionally a second widget per side that takes turns with the first, and whether they stay visible or only show up when something is happening. Type your city here to get the weather. |
| **The Controls tab** (first on the right side of the panel) | Volume and mute, where the sound plays, dark mode, keep the Mac awake, turn the display off, and start a timer with one click. |
| **The volume keys** | A bar drops out of the notch and follows each press. In Settings → Moments you can also hide the macOS overlay, so only Nox shows it. |
| **The chat** | `timer 10 minutes`, `tell me in 5 minutes`, `stop the timer`, `keep awake`, `you can sleep`, `volume 40`, `dark mode`. |
| **The wardrobe** (Cave → Dress) | At the end, pick the emblem adult Nox wears on its forehead, or none. |
| **Settings → Tabs** | Hide the panel tabs you do not use, reorder them and move them from one side of the notch to the other. A hidden tab still opens when something needs it. |

With a widget pinned on the right, a working agent and a running timer take turns with it, so you never lose sight of them; a focus session or a recording always takes that side.

### Connecting your agents

Open Settings and click **Connect** next to an agent. Nox adds its hooks to that agent's settings and keeps a copy of the file as it was. Codex also asks you to trust the hooks with `/hooks`.

Permission requests can be answered from the notch for Claude Code and Codex. The other agents are watch-only: you see what they do and still approve in their own window. The OpenCode and Amp integrations are small plugins and are experimental.

### Commands without AI

Nox handles these itself, in the chat or by voice, without sending anything to a model. They work in English and in Spanish:

| Command | Result |
|---|---|
| `open Safari` · `abre Safari` | Opens an app |
| `remind me to call Ana at 5pm` · `recuérdame llamar a Ana a las 17:00` | Adds a reminder |
| `focus for 25 minutes` · `caza 25` | Starts a 25-minute focus session |
| `volume 40` · `dark mode` · `volumen 40` · `modo oscuro` | Changes the volume or the appearance |
| `keep awake` · `you can sleep` · `no te duermas` · `ya puedes dormir` | Keeps the Mac and its display from sleeping, or lets them sleep again |
| `timer 10 minutes` · `tell me in 5 minutes` · `stop the timer` · `temporizador 10 minutos` · `avísame en 5 minutos` | Starts a countdown in the notch, or stops it |
| `how is my Mac?` · `¿cómo está mi Mac?` | Battery, processor, memory and free space |
| `what's on tomorrow?` · `summary` · `¿qué tengo mañana?` · `resumen de hoy` | Your calendar, or the summary of the day |
| `sort my downloads` · `ordena mis descargas` | Proposes a plan for your Downloads folder and waits for your approval |
| `search my sessions for shipping` · `busca en mis sesiones envío` | Searches your Claude Code sessions |

### Asking in your own words

Anything else goes to the chat model, which can ask Nox to do things for you. You don't need a fixed phrase: “drop the Tebex reminder”, “move the dentist to Friday at ten and remind me to pay the domain tomorrow”, “do I have time for the gym tomorrow morning?”.

| It can | It cannot |
|---|---|
| Add, move and remove Nox reminders | Send messages or mail |
| Read your day: calendar events and reminders | Delete or move files |
| Check your Mac and what your agents are doing | See your screen |
| Play, pause and skip music; set the volume; dark or light mode | Change your calendar |
| Open an app, a web page or a web search | |
| With Claude, search the web for something current | Open links by itself after a search |
| Start a focus session, copy a text to the clipboard, open a Nox tab | |

Each thing it does shows up in the chat as a line starting with ✓. While files are attached to the conversation it will not open pages or searches, so nothing a file says can leave your Mac that way. After a web search it will only add a reminder you asked for: a page it read cannot make it open, copy or change anything.

### Permissions

All of them are optional: without one, only the feature next to it stops working.

| Permission | Used for |
|---|---|
| Microphone and Speech Recognition | Dictation, call notes and “Hey Nox” |
| Accessibility | Pasting what you dictate into the app in front, and handling the volume keys if you choose to hide the macOS volume overlay |
| Screen & System Audio Recording | Hearing the other people on a call, and taking a picture of the window you drag Nox onto. It takes no other pictures of your screen. |
| Calendar | Reminders before your meetings |
| Automation (Terminal, Mail, System Events) | Jumping to the tab of each session, reading your mail, and switching dark mode |

## Privacy

- Everything Nox stores is in `~/Library/Application Support/Nox`.
- Your voice is transcribed on your Mac and the audio is never saved. With “Hey Nox” on, what it hears is turned into text on the Mac and forgotten; only what you ask after calling it can leave.
- Session search and the morning summary read your Claude Code conversations in memory. Nox keeps no copy of them.
- To show what a shell command changed, the hook keeps a temporary copy of the project's text files (up to 4,000 files under 300 KB, no hidden files or keys) and deletes it when the session ends.
- The model you choose for the chat (Claude by default) receives what you write, the files and window pictures you attach, the emails you ask it to summarize or answer, the text of a call when you ask for its summary, and your dictation if you turn on polishing, translation or prompt mode. Saved words and phrases are masked first. With Ollama or LM Studio none of this leaves your Mac.
- So that it can act for you, each chat message also carries the current time, your Nox reminders and what is playing. Your calendar for a day, your Mac's status or what your agents are doing are only sent when your question needs them.
- When the chat searches the web, the search is run by Claude: through Claude Code with your plan, or through Anthropic's API if you use a key (there it is off until you turn it on, because each search is billed). Nox itself fetches no pages. You can turn it off in Settings, and it never runs while a file is attached.
- To notice headphones connecting, Nox reads the name of the current sound output from macOS. It does not open the microphone or talk to the device.
- The clipboard history is off until you turn it on. It is kept in memory only: never written to disk, never sent to a model, gone when Nox quits. Anything a password manager marks as concealed or transient is skipped.
- Screenshots are read from your screenshots folder only when you open that list; macOS asks for access to the folder the first time.
- The download scene is off by default. Turned on, Nox lists your Downloads folder every few seconds to see new files; it reads names and sizes, never contents.
- Mail rules only mark messages as read or flag them. Nox never sends, moves or deletes mail.
- With Telegram connected, your bot receives the project name, the agent and what happened (finished, failed, waiting), never code or what the agent wrote. The token is kept in the Keychain.
- The Mac controls use what macOS offers for each thing: CoreAudio for volume and sound output, a power assertion to stay awake (released when you turn it off or quit Nox), and System Events for dark mode, which macOS asks you to allow the first time.
- Showing the volume in the notch only reads the volume from CoreAudio. Hiding the macOS volume overlay is a separate switch, off by default: turned on, Nox listens for the three volume keys (and nothing else) and changes the volume itself, which needs the Accessibility permission.
- The weather widget is off until you type a city. Nox then asks Open-Meteo, a free service with no account, for that city's current weather every 15 minutes, and only while the widget is on the notch or you are looking at the Home tab. It sends the city's coordinates rounded to about a kilometre, never your location.
- To look for new versions, Nox asks GitHub for the latest release of this repository. It only installs a `Nox.dmg` from these releases that is signed like the copy you already have.
- GitHub is read through your own `gh` session: your pull requests and, for new tasks, the names of your repos. A repo is cloned only when you pick it, with `gh`, into the folder you chose.

## FAQ

<details>
<summary><b>I can't see Nox</b></summary>
<br>
It hides behind the notch while nothing is happening. Move the pointer to the notch, or turn off <b>Hide when nothing's going on</b> in Settings to keep it visible. On a screen without a notch, look for the small tab in the middle of the menu bar; if you chose <b>Hidden</b>, move the pointer there.
</details>

<details>
<summary><b>What is the symbol on Nox's forehead?</b></summary>
<br>
From level 6 Nox is an adult and wears an emblem for what you do most with it: a hammer (maker) for agent tasks and call notes, a moon (night owl) for using it late, a leaf (calm) for focus sessions, a star (playful) for petting it and playing. It changes by itself with your habits. At the end of the wardrobe you can pick another one, or none.
</details>

<details>
<summary><b>The macOS volume overlay still shows next to Nox's</b></summary>
<br>
By default Nox only shows the volume; macOS keeps showing its own overlay. Turn on <b>Hide the macOS volume overlay</b> in Settings → Moments and give Nox the Accessibility permission: it then handles the volume keys itself and macOS stays quiet. If you would rather not see the volume in the notch at all, turn off <b>The volume, when you change it</b>.
</details>

<details>
<summary><b>The weather widget shows a grey cloud</b></summary>
<br>
It has no city yet. Open Settings → Widgets, type your city and press Search. Nox uses Open-Meteo, which needs no account, and never your location.
</details>

<details>
<summary><b>Which languages does it speak?</b></summary>
<br>
The interface is in English and Spanish: it follows your Mac's language, and you can change it in Settings. The built-in commands and the wake word work in both. Dictation works in every language your Mac can transcribe on-device; choose it in Settings. The model answers in whatever language you write to it.
</details>

<details>
<summary><b>The voice sounds robotic</b></summary>
<br>
Nox uses the best voice installed on your Mac for the interface language, and a new Mac only has the basic ones. Go to System Settings → Accessibility → Spoken Content, open the system voice list and download an <b>enhanced</b> or <b>premium</b> voice in that language. Nox picks it up by itself. Siri voices are not available to other apps.
</details>

<details>
<summary><b>My full-screen game hides when I type in Nox</b></summary>
<br>
Opening Nox and pressing its buttons leaves the keyboard with the game. Typing needs the keyboard, so clicking a text field or using the chat shortcut takes it, as switching apps would.
</details>

<details>
<summary><b>Why isn't it on the App Store?</b></summary>
<br>
macOS has no public API for what is playing in other apps. Nox relies on a private Apple interface, which the App Store does not allow and which a future macOS update could change.
</details>

## Building from source

This builds Nox on your Mac and opens it. It takes about a minute and needs only Apple's command line developer tools, not Xcode:

```bash
git clone https://github.com/KayXDev/Nox.git
cd Nox
./firma.sh    # once: creates a local signing certificate
./build.sh    # creates build/Nox.app
open build/Nox.app
```

`firma.sh` creates a self-signed certificate called “Nox (firma local)” in your login keychain. With it, macOS recognizes every build as the same app and keeps the permissions you have granted. It does not change the system's trust settings. Without it the build still works, but macOS asks for the permissions again after each build.

| Command | Result |
|---|---|
| `./firma.sh` | Creates the local signing certificate. Run it once. |
| `./build.sh` | Builds `build/Nox.app`, including its icon, and signs it |
| `./dmg.sh` | Wraps the built app in `Nox.dmg` and updates the Homebrew cask in `Casks/nox.rb` |
| `python3 Lang/strings.py` | Regenerates the English strings from `Lang/en.json` after you add or change a text |

The tests are built into the app. Always point them at temporary folders so they never touch your own data:

```bash
D=$(mktemp -d); mkdir "$D/dl"
N=build/Nox.app/Contents/MacOS/Nox
NOX_HOME=$D NOX_DOWNLOADS=$D/dl NOX_CLAUDE_SETTINGS=$D/s.json $N --selftest    # logic
NOX_HOME=$D NOX_CLAUDE_SETTINGS=$D/s.json $N --hooktest                        # agent hooks
NOX_HOME=$D NOX_CLAUDE_SETTINGS=$D/s.json $N --clicktest                       # clicks and typing on the real window
NOX_HOME=$D NOX_CLAUDE_SETTINGS=$D/s.json $N --snapshot "$D/shots"             # a picture of every screen
NOX_HOME=$D $N --film "$D/frames" --medir                                      # frame times of every transition
NOX_HOME=$D NOX_CLAUDE_SETTINGS=$D/s.json $N --tour "$D/tour.mp4"              # records the video tour, with sample data
```

### Project structure

| Path | Contents |
|---|---|
| `App/Island.swift`, `Views.swift`, `Welcome.swift`, `Motion.swift`, `Charge.swift` | The notch window, its screens, the first-launch welcome, its transitions, and the scenes that play in the notch (plugging in, the hello, the small moments) |
| `App/Character.swift`, `Closet.swift`, `Loop.swift` | Nox itself, drawn in code with no image files, and its wardrobe |
| `App/Agents.swift`, `Diff.swift`, `Talk.swift`, `Terminal.swift`, `Codex.swift` | Agent sessions, live code changes, replies, new tasks and plan usage |
| `App/Chat.swift`, `Skills.swift`, `Llm.swift`, `Carry.swift`, `Memory.swift`, `Morning.swift` | Chat with Claude and other models, what the chat can do for you, a window as context, session search, and the morning and weekly summaries |
| `App/Voice.swift`, `Ear.swift`, `Words.swift` | Dictation, call notes, the wake word and the dictionary |
| `App/Mac.swift`, `Month.swift`, `Music.swift`, `Services.swift`, `Telegram.swift` | System, calendar, files, music, Mail, GitHub and Telegram |
| `App/Model.swift`, `Settings.swift`, `Permits.swift`, `Keys.swift`, `Widgets.swift`, `Controls.swift` | State, settings, permissions, shortcuts, the notch widgets and the Mac controls |
| `App/Main.swift`, `Update.swift` | Startup, menu, updates and the built-in test modes |
| `App/Lang.swift`, `Lang/` | The interface language: Spanish lives in the code, English in `Lang/en.json` |
| `Hook/` | `nox-hook`, which carries agent events to Nox over a local socket |

The code and its comments are in Spanish. A text shown on screen is written in Spanish in the code and looked up in `Lang/en.json`; a text missing there is simply shown in Spanish.

## Feedback

Found a bug or have an idea? [Open an issue](https://github.com/KayXDev/Nox/issues) and include your Mac model and macOS version.

## License

[MIT](LICENSE). Use it, change it, share it.
