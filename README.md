# HerbMineralSwap

A World of Warcraft addon for the **3.3.5a** client (Wrath of the Lich King, Interface 30300) that switches the minimap tracking between **Find Herbs** and **Find Minerals** for you, so you see both kinds of node while you travel.

The 3.3.5a client only tracks one thing at a time. This addon alternates the two every few seconds.

## Install

1. Download this repository (Code → Download ZIP) and unzip it.
2. Copy the inner `HerbMineralSwap` folder (the one that contains `HerbMineralSwap.toc`) into `Interface\AddOns` in your WoW folder.
3. Start the game and make sure HerbMineralSwap is ticked in the AddOns list on the character screen.

It is on as soon as you log in. A character that does not have both Find Herbs and Find Minerals is left alone.

## Commands

| Command | What it does |
| --- | --- |
| `/hms` | Turns switching on or off. |
| `/hms on`, `/hms off` | Turns switching on or off explicitly. |
| `/hms 5` | Sets the seconds between switches, from 2 to 60. The default is 4. |
| `/hms moving` | Switches only while you move (the default), or also while you stand still. |
| `/hms status` | Shows the settings and, if it is paused, why. |

`/herbmineralswap` works in place of `/hms`. Settings are saved for the whole account.

## When it pauses

- in combat
- while you cast or channel, which includes gathering and fishing
- while a loot window is open
- while a spell is waiting for you to pick a target
- on a flight path, in a vehicle, or dead
- in dungeons, raids, battlegrounds and arenas
- while you stand still, unless you turn that off with `/hms moving`

## Good to know

- While it is on, it replaces any other tracking, such as Find Fish. Turn it off with `/hms` when you want something else tracked.
- In 3.3.5a the two tracking spells are off the global cooldown, so switching does not delay your abilities. They share a 1.5 second cooldown with each other, which is why the shortest interval is 2 seconds.
- Switching tracking does not break stealth and works mounted and in druid forms.
- If you play on a private server, check that its rules allow addons that change tracking automatically.

## Tests

`tests/run.lua` runs the addon against a small mock of the 3.3.5a addon API:

```
lua5.1 tests/run.lua
```

## Reporting a problem

Type `/console scriptErrors 1`, then `/reload`, and open an issue with the error text.
