# DateBar 📅

A small calendar that lives in your Mac menu bar, with a world clock on top and a day counter underneath. Click the icon, see the month, click away.

If you've come from Windows, it's the calendar you get by clicking the clock in the taskbar, plus a couple of tricks: what time is it in Sydney right now, and how many working days until that deadline? 🪟

<a href="https://apps.apple.com/app/id6836826594"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/badges/mac-app-store-white.svg"><img src="docs/badges/mac-app-store-black.svg" alt="Download on the Mac App Store" height="40"></picture></a>

It's free. Or build it yourself (see below).

| Counting days | Adding a city |
| --- | --- |
| ![Two dates picked, with the day count underneath](docs/screenshots/day-count-light.png) | ![The world clock being edited, with a city suggested](docs/screenshots/world-clock-dark.png) |

## ✨ What it does

- Shows a calendar-page icon in the menu bar: <picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-bar-icon-dark.png"><img src="docs/screenshots/menu-bar-icon-light.png" alt="the menu bar icon" height="16"></picture>
- Click it for a popover with the world clock and the current month. Today is highlighted in blue.

### 🧮 Counting days

- Click a date, then another. The range lights up and the line under the calendar says how many days it covers, how many nights that is, and how many of the days are weekdays, both ends included. "17 days · 16 nights · 13 weekdays". Planning a trip? The nights are right there 🛏️
- If a public holiday lands on one of those weekdays, a fourth count shows the work days left once the holidays are off, "· 11 work days". It goes by the holidays of the city picked for the menu bar, or where you are if that's your current location. No holidays in the way, no extra count.
- It works across months and years, so page forward as far as you like before the second click.
- The weekend comes from your region, so it's Saturday and Sunday in the UK and Friday and Saturday where that's the norm.
- A third click starts a new range. The arrow keys let go of it.

### 🌍 World clock

- Starts with Sydney, Singapore, Berlin, London, New York, São Paulo and San Francisco.
- Your own time is in there too, in bold, as **Current location**, slotted in wherever it falls.
- Earliest time first, so it reads west to east and follows the sun. A city that's already in tomorrow (or still in yesterday) shows its weekday next to the time.
- Every city wears its flag 🇦🇺, and a ☀️ or 🌙 says whether it's day or night there (6am to 6pm counts as day, since the clock knows time zones, not sunrises).
- After the name comes the zone, like Perth (AWST) or London (BST). Zones without letters of their own show their offset instead, like Hanoi (GMT+7). The popover stays narrow until a row needs more room, then widens to fit it with a little to spare, so even Washington, D.C. never gets cut short.
- When it's a public holiday in a city (their today, not yours), the holiday's name sits under the city in a soft red, like "Boxing Day" 🎉
- Click a day in the calendar and the clocks jump to it, at the time it is now: daylight saving, zone letters and holidays as they'll be on that day. The date sits at the top, in blue when it isn't today, and the copy button puts it in front of the times 🗓️
- Drag the slider under the clocks to move them all up to 12 hours forwards or back, in quarter hours. Great for "when's a good time to call Sydney?". The button next to it says how far you've gone and snaps back to now.
- Hit the copy button beside the slider and every clock lands on your clipboard in 24 hour time with its zone code, like `London 15:00 GMT · New York 10:00 EST · Tokyo 00:00 JST (Fri)`. Paste it straight into a chat 📋
- Click the ⚙️ to edit: type in the field to find a city by its name, its country or its zone letters, so "Australia" or "AWST" finds Perth too (suggestions say the country, so you know which Perth you're getting), use the arrow keys or the mouse to pick one and press Return to add it. The red minus buttons remove cities. Your list is remembered, and holds up to seven, so eight clocks counting yours.
- Pick the radio button next to a city and its time sits in the menu bar beside the icon, like `Sydney (AEST) 03:00`. **Current location** is picked to start with, and leaves just the icon, since macOS already shows your own time up there. A countdown takes the city's place while it runs, and the city comes back when it's done 🕰️
- It knows a few hundred cities: big ones by name, plus the city behind every time zone on your Mac.
- Times follow your 12 or 24 hour setting and tick over on the minute.

### 📅 The calendar

- Click **November** to see the twelve months of the year. Click **2026** to see twelve years: five before, the current one and six after. Pick a year to see its months, and a month to get back to its days. Wandered off? **Today** pops up next to the arrows to bring you home, or press `T`.
- Every time you open it, it starts on this month with today selected, wherever you left it.
- Follows the system light or dark theme, always. No setting for it.
- Starts the week on whatever day your macOS region settings say.
- Week numbers run down the left, counted your region's way: ISO weeks in the UK and most of Europe, the week with 1 January in it as week 1 in the US.
- Public holidays where you are get a red dot under the day, with the holiday's name when you hover. Australia goes by state and the UK by nation, since their holidays differ.
- Right-click a day and pick "Count Down to 25 December". The menu bar shows how many nights are left, "15 nights", and the line under the calendar spells it out, "15 nights until 25 December", ticking down each day until it says "Today". With no countdown running, that line reminds you how to start one. Right-click any day again to stop it ⏳
- The app icon is the same calendar on a blue tile, drawn from the same vector shape at every size when you build.
- The first time it starts, it asks whether to open at login (yes, please 🙋). Right-click the icon to change your mind later, or to quit.
- Available in English, German, French, Spanish, Dutch and Danish. Month and day names follow your Mac's language and region.

| Months | Months, after dark |
| --- | --- |
| ![The month picker](docs/screenshots/months-light.png) | ![The month picker in dark mode](docs/screenshots/months-dark.png) |

### ⌨️ Getting around

| Action | How |
| --- | --- |
| Back / forward | `‹` `›` buttons, scroll wheel, Page Up / Page Down. A month at a time on days, a year on months, six years on years |
| Move the selected day | Arrow keys |
| Back to this month | **Today**, or `T` |
| Count days | Click one date, then another |
| Count down to a day | Right-click it |
| Add a city | ⚙️, type, Return |
| Check another time | Drag the slider under the clocks |
| Share the times | The copy button beside the slider |
| Close | `Esc` or click anywhere else |

## 💡 Tip

If your menu bar is crowded, a notched MacBook can hide new icons behind the notch. Cmd-drag icons around to make room.

## 📥 Install

Get it free from the [Mac App Store](https://apps.apple.com/app/id6836826594). It needs macOS 13 or later.

## 🛠️ Build

Rather build it yourself? You need macOS 13 or later. Full Xcode is not required, just the Command Line Tools.

```sh
xcode-select --install  # Command Line Tools; says "already installed" if you have them
./build.sh --install    # builds the app, copies it to /Applications and launches it
```

Run `./build.sh` on its own to build `build/DateBar.app` without installing.

The app is ad-hoc signed, which is fine for running on your own Mac.

The public holidays come from [python-holidays](https://github.com/vacanza/holidays) (MIT), baked into `Sources/CalendarCore/HolidayData.swift` so the app never goes online for them. To roll the years on or pick up fixes, regenerate it:

```sh
python3 -m venv .venv && .venv/bin/pip install -r scripts/requirements-holidays.txt
.venv/bin/python scripts/generate-holidays.py
```

`swift build` prints a couple of `search path ... not found` linker warnings with the Command Line Tools. They're harmless, and `build.sh` hides them.

Heading for the Mac App Store? `scripts/app-store.sh` makes a universal, sandboxed build and has Xcode sign it. That one needs full Xcode. The listing, screenshots and steps live in [appstore/](appstore/README.md). 🛍️

## 🎨 Credits

The calendar icon, in the menu bar and as the app icon, is adapted from `calendar3` in [Bootstrap Icons](https://icons.getbootstrap.com/), used under the MIT licence. A copy of that licence is in [Support/Licenses/bootstrap-icons.txt](Support/Licenses/bootstrap-icons.txt) and ships inside the app.

The public holidays come from [python-holidays](https://github.com/vacanza/holidays), used under the MIT licence. Its licence is in [Support/Licenses/python-holidays.txt](Support/Licenses/python-holidays.txt) and ships inside the app too.

## 🤝 Contributing

Keep it small. If a feature needs a preferences window, it probably doesn't belong here.

Changes go in through pull requests. CI runs `./scripts/coverage.sh`, which needs 100% unit test coverage before anything can merge, so run it locally first.
