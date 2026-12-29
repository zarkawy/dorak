<div align="center">
<img src="docs/icon.png" width="110" alt="Dorak icon">

# Dorak (دورك, "your turn")

**A Mac menu bar app that tells you which of your Claude chats is waiting for you.**

[Download](https://github.com/zarkawy/dorak/releases/latest) · [العربية](README.md)

<img src="docs/cards-dark.png" width="420" alt="The Dorak panel: a card per waiting chat, then YouTube, prayer times and running chats">
</div>

## What it does

When you run several Claude Code chats at once, it is easy to forget one that finished or stopped for your approval. Dorak reads the sessions on your Mac and shows how many are waiting in the menu bar. Click it and each chat is a card that says what Claude needs from you, with a button that opens it.

## Features

**Claude chats**
- A card for every chat waiting for your answer, approval or review, with what it needs and since when.
- Open the chat in the Claude app in one click.
- Snooze for an hour, until tonight or until tomorrow; it comes back with a notification. Dragging a card aside snoozes it until tomorrow.
- Mark as done. If Claude needs you again in the same chat, it reappears.
- A notification when a chat starts needing you, with Open and "in an hour" buttons.
- Chats Claude is working on right now, and scheduled tasks with their runs over the last 24 hours.
- Chats waiting for more than a week are kept in their own section.
- Cards or list, light and dark.

**YouTube without a browser**
- Search or paste a link and it plays inside the panel.
- Close the panel mid-video and it moves to a small floating window and keeps playing.
- Pop it out into its own window, or reopen the last video.

**Prayer times and dhikr**
- Prayer times worked out on your Mac, offline, for 9 Saudi cities, Cairo and Alexandria.
- An alert at prayer time and one 10 minutes before.
- A silent dhikr reminder every 15, 30 or 60 minutes, only while you are at the Mac.
- A tasbih counter (33, 33, 33, 1).

## Pictures

| Snooze | List |
|:---:|:---:|
| <img src="docs/snooze.png" width="380" alt="Choosing a snooze time"> | <img src="docs/list.png" width="380" alt="List view"> |
| **Prayer times and tasbih** | **YouTube in the panel** |
| <img src="docs/prayer.png" width="380" alt="Prayer times and tasbih counter"> | <img src="docs/youtube.png" width="380" alt="A video playing in the panel"> |

The tasks shown are made up. Video: Big Buck Bunny by the Blender Foundation, CC BY 3.0.

## Install

Needs macOS 14 or later and the Claude app.

1. Download `Dorak.dmg` from [Releases](https://github.com/zarkawy/dorak/releases/latest), open it and drag Dorak to Applications.
2. Open it. macOS blocks it the first time because it is not notarized by Apple. Click Done.
3. In System Settings → Privacy & Security, scroll down and click **Open Anyway**.
4. Allow notifications.

City, reminders and opening at login are under the ⋯ button.

## Privacy

- Claude's session files are only read, never written.
- Nothing is sent from your Mac. The only network use is YouTube, when you open it.
- Snoozed and done marks are kept in `~/Library/Application Support/Dorak/marks.json`.

## Build it yourself

Only the Xcode Command Line Tools are needed.

```bash
git clone https://github.com/zarkawy/dorak.git
cd dorak
./build.sh          # build/Dorak.app
./dmg.sh            # out/Dorak.dmg
```

To give your projects their own pictures, put an image in `Resources` and add a line to `Project.all` in `Sources/Model.swift`; there is an example there.

## Good to know

- The interface is in Egyptian Arabic only for now.
- Tested on an Intel Mac. The download also contains an Apple silicon build, which has not been tried on a real machine yet.
- Claude's session files are not a documented format, so a Claude update may need an update here.
- An independent project, not affiliated with Anthropic or YouTube.
