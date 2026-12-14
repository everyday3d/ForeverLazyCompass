<p align="center"><img src="docs/logo.png" width="260" alt="TrueNorth"></p>

# TrueNorth

*(formerly ForeverLazy Compass)*

A compass bar for WoW Forever. It shows:

- **Directions** (N, E, S, W) and the distance to each marker
- **Your quests:** the nearest place for each one, and where to hand it in
- **Your own map pins:** Alt + left-click the world map, or `/fc pin 45 60`. Right-click a pin on a map to remove it
- **Your group,** by initial and class colour (outdoors; the game gives addons no positions in dungeons)
- **Your body** when you are a ghost

Right-click the bar for a quick menu, and hover a marker to see what it is. Drag the bar to move it.

While you ride, it can wear your riding set and give your own gear back afterwards: your mount trinket (Carrot on a Stick, or another you choose), anything else with mount speed, and any item you pick for any slot. On to start with.

It flashes gold and gives a soft ding when you reach one of your pins or a guard's spot (you can switch that off).

## Thank-you

Right-click the bar and switch on **Thank people who buff me**. Choose `/thank`, your own emote or a whisper (`%n` is their name, `%s` the buff),
whether your group is thanked, and whether you are told who buffed you. It waits a minute before thanking the same person again, ignores buffs
shorter than a minute and stays quiet in combat and dungeons. `/fc thank test` shows what would be said.

## With Questie

Questie is optional.

- Its quest data is used once it has loaded. TrueNorth's own data fills any gaps.
- The quest you focus in Questie's tracker comes first.
- If TomTom is **not** installed, Questie's "Set TomTom Target" and Ctrl + click on its map icons put a pin on the compass.
  To do that, TrueNorth answers in TomTom's place, for Questie only. You can switch this off in the settings.
  With TomTom installed, those buttons go to TomTom as usual.

## With Forever Lazy

Sharing one bar needs a Forever Lazy version **newer than 0.35.1**. With 0.35.1 or older you will see two compasses: switch Forever Lazy's off with `/lazy compass`.

There is one bar, drawn by TrueNorth. Forever Lazy adds your next stop to it, and its own quest markers take the place of
TrueNorth's. The first time, the bar takes over Forever Lazy's compass settings and position.

## Commands

`/fc` (on or off), `/fc pin [x y] [name]`, `/fc pins [clear]`, `/fc lock`, `/fc options`, `/fc crafts` (or `/lazy crafts`), `/fc thank`, `/fc debug` (`/truenorth` works too)

## Install

Put the `TrueNorth` folder (and `ForeverLazyCompass`, if you are moving from ForeverLazy Compass) in `World of Warcraft\_forever_\Interface\AddOns` and fully restart the game.

## Something not working?

Type `/fc debug` in chat. It prints your version and any errors from this addon since you logged in. Do the thing that goes wrong, then type it. Screenshot the lines and send them with your report.

## Licence

GPL-3.0-or-later. Quest data comes from Questie (GPL-3.0); built on HereBeDragons, CallbackHandler and LibStub. See `media/CREDITS.txt`.
