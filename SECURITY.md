# Security Policy

## Supported versions

Only the latest release gets security fixes. Nox offers each new version by itself, so staying current takes one click.

| Version | Supported |
|---|---|
| [Latest release](https://github.com/KayXDev/Nox/releases/latest) | Yes |
| Anything older | No, please update |

## Reporting a vulnerability

Please do not open a public issue for a security problem.

Report it privately instead: open the [Security tab](https://github.com/KayXDev/Nox/security), click **Report a vulnerability** and describe what you found. Only the maintainer can read it.

It helps to include:

- The Nox version (in Settings) and your macOS version.
- What an attacker could do, and what they would need to have first.
- The steps to reproduce it, or a small proof of concept.

Nox is maintained by one person in their spare time. Expect a first reply within about a week. If the report is confirmed, the fix ships in a new release and you are credited in its notes, unless you prefer not to be. If it is not treated as a vulnerability, you will get the reason.

## What is in scope

Nox runs entirely on your Mac and has no server of its own. Reports about these parts are especially welcome:

- **The hook and its local socket.** `nox-hook` carries events from your coding agents to Nox over a socket in `~/Library/Application Support/Nox` that only your user can open. Anything that lets another user or a remote party read it, inject events or answer a permission request.
- **Changes to agent settings.** Connecting an agent adds hooks to that agent's settings file and saves a copy first. Anything that corrupts those files or writes outside them.
- **Updates.** Nox only installs a `Nox.dmg` from this repository's releases that is signed like the copy you already have. Anything that gets a different file installed.
- **Secrets.** API keys and the Telegram token are kept in the Keychain. Anything that writes them to disk, to a log or to a request they do not belong in.
- **Data leaving the Mac.** What is sent, and to whom, is listed under [Privacy](README.md#privacy). Anything that sends more than that.

## What is out of scope

- Problems that need an attacker who already controls your user account or your Mac.
- What a coding agent does once you have approved its request. Nox shows the request; the agent runs it.
- Vulnerabilities in Claude Code, Codex or any other agent, in macOS, or in the model providers. Please report those to their own teams.
- The macOS warning shown the first time you open Nox. The app is signed with a local certificate and is not notarized by Apple; this is known and explained in the [installation steps](README.md#installation).
