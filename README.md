# ChatterNatter

ChatterNatter tidies up World of Warcraft's chat and lets you decide how it looks and behaves. Type `/cn` to open the settings. The first page is an overview of every feature, showing whether each one is on or off. Click a line to jump straight to its settings.

It runs on Retail, WoW Forever and the Classic versions (Classic Era, TBC, Wrath, Cataclysm and Mists). A few features depend on what the game allows: on Retail and Forever, chat text can only be restyled while ChatterNatter's own chat display is drawing the chat, and the settings tell you when that isn't the case.

## Chat

- Timestamps, with your choice of format. They can be made clickable to copy a line.
- Chat history that comes back after a reload or relog, kept per chat window.
- Player names coloured by class.
- Shorter channel names, such as G for Guild and 1 for General. You can edit every abbreviation and choose how zone channels are shown.
- Cleaner loot, money, currency, reputation and experience lines, with a few styles to pick from.
- Tooltips when you hover over item, spell and achievement links.
- Web links you can click and copy.
- Sticky channels, so the input box remembers where you last typed.
- Shorter wording if you want it, so "[Name] says: hi" becomes "[Name]: hi".
- Smooth scrolling.

## Filters and tools

- A spam filter with your own blocked words, a throttle for repeated messages, and an option to hide system noise such as channel joins and leaves.
- Repeated lines collapsed into one, with a count.
- A search button for the current chat tab.
- A separate Trade / LFG tab.
- An option to hide the "addon loaded" lines that fill chat at login.
- A longer scrollback, if you want more than the game keeps.
- `/clear` to empty the current tab, or `/clear all` for every tab.

## Text extras

- Realm names shown in full, shortened or hidden.
- Icons and item levels added to item links.
- Invite words: when someone writes "inv", you can click it to invite them. You choose the words.
- A [Grats] link after achievement announcements that sends your own message: to guild chat for guild members, to group chat for your group, and by whisper for anyone else.
- The date you earned an achievement, shown next to its link.
- Game icons next to Battle.net friends.
- Wrapped lines indented, so long messages are easier to read.
- Alt names: your guildmates' alts can show their main's name. The list builds itself from the guild roster, and you can edit it.

## Look

- Skins for the chat frame, plus font, size, style and background opacity.
- Old messages that fade after a time you set, chat that fades when you're idle, and an option to hide chat in combat.
- A styled input box with adjustable padding.
- ChatterNatter's own tab style, with unread counts, flashing, a colour per tab, and an option to show tabs only on mouseover.
- An option to hide Blizzard's chat buttons.

## Whispers and alerts

- A whisper window that keeps each conversation in its own tab.
- Pop-ups for new whispers and for when someone mentions your name.
- Sounds for whispers, mentions, guild, party and raid chat, each of which can be turned on or off.
- Keyword highlighting, with an optional sound for each word.

## Windows and loot

- A marker when new messages arrive while you're scrolled up, and a button to jump back to the bottom.
- Chat windows you can resize and lock in place.
- A loot window that lists what you loot, with icons and vendor value, and keeps a running total of the session: time played, item value, money looted and gold per hour. You can filter it by quality and switch between your own loot and everyone's.

## Profiles and sharing

You can save your settings as named profiles and switch between them. You can also export all your settings as a code that someone else can import.

## Slash commands

| Command | What it does |
|---|---|
| `/cn` | Open the settings |
| `/cn help` | List every command |
| `/cn whispers` | Open or close the whisper window |
| `/cn search words` | Search the current chat tab |
| `/cn loot` | Open or close the loot window |
| `/cn export`, `/cn import` | Share your settings as a code |
| `/cn profile list`, `save NAME`, `load NAME`, `delete NAME` | Manage profiles |
| `/clear`, `/clear all` | Clear the current tab, or every tab |
| `/cnkeyword` | Manage highlighted keywords |
| `/cnaltscan` | Rescan the guild roster for alts |
| `/cnresetwindows` | Put the chat windows back to their default layout |
| `/rl` | Reload the interface |

## Key bindings

Under Options, Keybindings, ChatterNatter you can bind keys to search the current tab, copy it, open the whisper window, open the loot window, scroll to the bottom, and open the settings. Next and previous chat tab bindings are there too, on Classic only.

## Installing

Download the latest release and unzip it into your `Interface\AddOns` folder, so that you end up with `Interface\AddOns\ChatterNatter`. Then restart the game or type `/reload`.

## Licence

All rights reserved. You are welcome to download and use the addon, but please do not copy, change or re-upload it without permission. See the LICENSE file for the details.
