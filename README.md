# AutoResponder

A World of Warcraft: Forever addon that automatically replies to whispers and other chat messages, with rules you configure in game.

## Features

- **Rules**, checked top to bottom; the first match replies. Each rule has:
  - **Keywords** (comma separated, or empty for any message), matched as *contains*, *whole word*, *exact*, *starts with* or a *Lua pattern*.
  - **Only reply to**: a list of names (`Name`, `Name-Realm` or a BattleTag like `Name#1234`), or empty for everyone.
  - **Reply text** with placeholders: `%n` their name, `%N` full name with realm, `%p` your name, `%z` your zone, `%t` the time.
- **Filters:** ignore friends, Battle.net friends, guild members or group members; only reply while AFK/DND; don't reply in combat; a "never reply to" list.
- People named in a rule's *Only reply to* list are answered even when friends/guild/group are ignored. The never-reply list always wins.
- **Channels:** whispers (default), Battle.net whispers, say, yell, party, raid, guild and instance chat. Replies are always sent as private whispers.
- **Loop protection:** a per-person cooldown for each rule (minimum 10 seconds), a reply prefix (`[Auto] `) that is never answered, and no replies to GMs or yourself.

## Minimap button

A letter icon on the minimap edge: left-click opens the settings, right-click turns replies on or off, drag to move it. The icon turns grey while replies are off.

## Commands

| Command | What it does |
| --- | --- |
| `/ar` | Open the settings window (also in Options › AddOns and the addon compartment) |
| `/ar on`, `/ar off`, `/ar toggle` | Turn auto replies on or off |
| `/ar away` | Toggle "only reply while AFK/DND" |
| `/ar minimap` | Show or hide the minimap button |
| `/ar block <name>`, `/ar unblock <name>` | Edit the never-reply list |
| `/ar test <name> <message>` | Show what would be replied, without sending anything |
| `/ar status` | Show the current state |

## Installing

Copy the `AutoResponder` folder into your WoW Forever `Interface/AddOns` folder and enable it on the character screen.

## Releasing

Pushing a tag such as `v1.0.0` runs the [BigWigs packager](https://github.com/BigWigsMods/packager), which builds a zip, creates a GitHub release and uploads to Wago when `## X-Wago-ID` is set in the TOC and the `WAGO_API_TOKEN` repository secret exists.

## License

MIT
