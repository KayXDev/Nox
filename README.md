<div align="center">

<img src="Assets/icon.png" width="128" alt="">

# Nox

**A small bat that lives in your Mac's notch and keeps an eye on your day and your coding agents.**

[![Release](https://img.shields.io/github/v/release/KayXDev/Nox?label=release&color=5B6CFF)](https://github.com/KayXDev/Nox/releases/latest)
![macOS 26+](https://img.shields.io/badge/macOS-26%2B-1C1D24)
![Apple silicon](https://img.shields.io/badge/Apple%20silicon-M1%20or%20later-1C1D24)
![Swift](https://img.shields.io/badge/Swift-native-FF8A3D)
![Dependencies](https://img.shields.io/badge/dependencies-none-5B6CFF)

[Download](https://github.com/KayXDev/Nox/releases/latest) · [Features](#features) · [Installation](#installation) · [Usage](#usage) · [FAQ](#faq)

<img src="Assets/overview.png" width="820" alt="Four views of Nox open below the notch: the home screen while Claude Code works on a project, a permission request with Deny and Allow buttons, a live diff of the file an agent is editing, and the summary of the day with meetings, reminders and unread mail">

**[Download the full video tour](https://github.com/KayXDev/Nox/raw/main/Assets/tour.mp4)** (1:51, 9 MB)

</div>

## Overview

Nox hides behind the notch while nothing is happening. Move the pointer up and it peeks out; click and it opens into a small panel with your agents, your chat with Claude, your calendar, your music and more. Move away and it closes by itself.

It is a native Swift app with no dependencies, no account and no server of its own. The interface and the voice commands are in Spanish for now.

## Features

| | |
|---|---|
| **Coding agents** | Follow the steps, changes, plans and questions of your Claude Code, Codex and Gemini CLI sessions, and answer Claude Code and Codex permission requests without leaving what you are doing. |
| **Live code** | While an agent edits, see the lines it adds and removes, whether it uses its own tools or a shell command. Pin the panel to keep it open. |
| **Reply and start tasks** | Reply to a Claude Code session or prepare a new task in one of your projects, or on files you drop on the notch. Nothing is sent until you press Return. |
| **Session search** | Search everything you have discussed with Claude Code, by words or with a question, and continue that session in Claude or VS Code. |
| **Chat** | Talk to Claude with your own plan through Claude Code, or with an API key kept in the Keychain. It reads text, PDF, Word documents and images. |
| **Morning summary** | Your meetings, reminders, unread mail and what your agents did, the first time you use your Mac each morning. |
| **Dictation and call notes** | Dictate into any app, with your own dictionary of names and saved phrases. Nox can also transcribe a call and summarize it. |
| **“Oye Nox”** | A wake word for hands-free commands and questions, answered aloud. Off by default. |
| **Your day** | The whole month with your events and reminders, a reminder before each meeting, and quick notes such as `dentista a las 17:00`. |
| **Music** | Whatever is playing in any app, the browser included, with play, skip, seek and volume. |
| **Mail and GitHub** | Summaries of your Apple Mail inbox and reply drafts, and your pull requests and review requests. Nox never sends or changes anything by itself. |
| **Files** | Drop files on the notch to keep them at hand, ask about them or send them to the Trash, and tidy your Downloads folder, with undo. |
| **Full-screen friendly** | Over a full-screen app or game, opening Nox and pressing its buttons does not take the keyboard away from it. |
| **A pet, too** | Nox levels up, eats, hunts fireflies and brings things back. Dress it with 16 colors and 28 accessories, up to seven at a time. |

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
<td><img src="Assets/music-voice.gif" alt="The music player, then dictation and the wake word shown on the closed notch"><br><b>Music and voice.</b> Playback, dictation and “Oye Nox”.</td>
<td><img src="Assets/pet.gif" alt="Nox in its cave, then trying on colors and accessories from its wardrobe"><br><b>The pet.</b> A cave, a wardrobe and 16 colors.</td>
</tr>
</table>

<div align="center">
<img src="Assets/outfits.png" width="820" alt="Fourteen versions of Nox in different colors, moods and outfits: wizard, party, winter, cowboy, queen, beach, sleepy, dancing, thinking, baby, gentleman, pirate and king">
</div>

## Installation

1. Download `Nox.dmg` from the [latest release](https://github.com/KayXDev/Nox/releases/latest).
2. Open it and drag **Nox** onto **Applications**.
3. Open Nox. macOS blocks Nox the first time because it is not notarized by Apple. Go to **System Settings → Privacy & Security**, **scroll almost all the way to the bottom** and click **Open Anyway**. You only need to do this once.

**Requirements:** a Mac with Apple silicon and macOS 26 or later.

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

Both shortcuts can be changed in Settings, which you open from the gear in the panel.

### Connecting your agents

Open Settings and click **Conectar** next to Claude Code, Codex or Gemini. Nox adds its hooks to that agent's settings and keeps a copy of the file as it was. Codex also asks you to trust the hooks with `/hooks`.

### Commands without AI

Nox handles these itself, in the chat or by voice, without sending anything to Claude:

| Command | Result |
|---|---|
| `abre Safari` | Opens an app |
| `recuérdame llamar a Ana a las 17:00` | Adds a reminder |
| `caza 25` | Starts a 25-minute focus session |
| `volumen 40` · `modo oscuro` | Changes the volume or the appearance |
| `¿cómo está mi Mac?` | Battery, processor, memory and free space |
| `¿qué tengo mañana?` · `resumen de hoy` | Your calendar, or the summary of the day |
| `ordena mis descargas` | Proposes a plan for your Downloads folder and waits for your approval |
| `busca en mis sesiones envío` | Searches your Claude Code sessions |

### Permissions

All of them are optional: without one, only the feature next to it stops working.

| Permission | Used for |
|---|---|
| Microphone and Speech Recognition | Dictation, call notes and “Oye Nox” |
| Accessibility | Pasting what you dictate into the app in front |
| Screen & System Audio Recording | Hearing the other people on a call. Nox saves no images of your screen. |
| Calendar | Reminders before your meetings |
| Automation (Terminal, Mail) | Jumping to the tab of each session, and reading your mail |

## Privacy

- Everything Nox stores is in `~/Library/Application Support/Nox`.
- Your voice is transcribed on your Mac and the audio is never saved. With “Oye Nox” on, what it hears is turned into text on the Mac and forgotten; only what you ask after calling it can leave.
- Session search and the morning summary read your Claude Code conversations in memory. Nox keeps no copy of them.
- To show what a shell command changed, the hook keeps a temporary copy of the project's text files (up to 4,000 files under 300 KB, no hidden files or keys) and deletes it when the session ends.
- Anthropic receives what you write to Claude, the files you attach, the emails you ask it to summarize or answer, the text of a call when you ask for its summary, and your dictation if you turn on polishing. Saved words and phrases are masked first.
- GitHub is read through your own `gh` session.

## FAQ

<details>
<summary><b>I can't see Nox</b></summary>
<br>
It hides behind the notch while nothing is happening. Move the pointer to the notch, or turn off <b>Esconderse cuando no pasa nada</b> in Settings to keep it visible.
</details>

<details>
<summary><b>Is it available in English?</b></summary>
<br>
Not yet. The interface, the built-in commands and the wake word are in Spanish. Claude answers in whatever language you write to it.
</details>

<details>
<summary><b>The voice sounds robotic</b></summary>
<br>
Nox uses the best Spanish voice installed on your Mac, and a new Mac only has the basic ones. Go to System Settings → Accessibility → Spoken Content, open the system voice list and download an <b>enhanced</b> or <b>premium</b> Spanish voice. Nox picks it up by itself. Siri voices are not available to other apps.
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
| `./dmg.sh` | Wraps the built app in `Nox.dmg` |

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
| `App/Island.swift`, `Views.swift`, `Motion.swift` | The notch window, its screens and its transitions |
| `App/Character.swift`, `Closet.swift`, `Loop.swift` | Nox itself, drawn in code with no image files, and its wardrobe |
| `App/Agents.swift`, `Diff.swift`, `Talk.swift`, `Terminal.swift` | Agent sessions, live code changes, replies and new tasks |
| `App/Chat.swift`, `Memory.swift`, `Morning.swift` | Chat with Claude, session search and the morning summary |
| `App/Voice.swift`, `Ear.swift`, `Words.swift` | Dictation, call notes, the wake word and the dictionary |
| `App/Mac.swift`, `Month.swift`, `Music.swift`, `Services.swift` | System, calendar, files, music, Mail and GitHub |
| `App/Model.swift`, `Settings.swift`, `Permits.swift`, `Keys.swift` | State, settings, permissions and shortcuts |
| `App/Main.swift` | Startup, menu and the built-in test modes |
| `Hook/` | `nox-hook`, which carries agent events to Nox over a local socket |

The code and its comments are in Spanish.

## Feedback

Found a bug or have an idea? [Open an issue](https://github.com/KayXDev/Nox/issues) and include your Mac model and macOS version.
