# Stormbar

**Your swing timer and cast bar, merged into one clean bar.**

Swing timer while you fight, cast bar while you cast, then right back to the swing. One bar, no clutter.

## Highlights
- **Swing timer:** Main Hand, Off Hand or Ranged, with your weapon's icon.
- **Cast bar:** spell icon, name and time left; channels included.
- **Clear feedback:** flashes your success color when a cast goes off, red when it's interrupted.
- **FlareUI style:** matches FlareUI's borders and bars when installed.
- **Replaces clutter:** can hide Blizzard's and FlareUI's cast and swing bars.
- **Edit Mode:** works like Blizzard's own frames and Hereabouts: drag it, snap it to your unit frame, the action bars, the minimap or Edit Mode's grid (it stays attached to the frame you place it against; hold Shift to place it freely), nudge it with the arrow keys, click it for its options.

## Quick start
1. Type `/stormbar` (or `/stb`) and pick your weapon.
2. Open Edit Mode to move the bar.

## Commands
| Command | Does |
|---|---|
| `/stb` | Open settings |
| `/stb unlock` / `lock` | Move the bar without Edit Mode |
| `/stb editmode` | What Edit Mode offers on this client (for bug reports) |
| `/stb reset` | Reset its position |
| `/stb debug` | Show what the bar sees |
| `/stb report` | Bugs & Feedback: the form's link and a line to paste into it |

## Good to know
- The swing timer needs WoW: Forever's swing event; without it, only the cast bar works.
- Positions aren't saved per Edit Mode layout.

## Updates
New versions come out every **Wednesday at 12:00 UTC** (8 PM Philippine time, 8 AM US Eastern). Urgent fixes ship sooner.

## Feedback
Found a bug, have feedback or want a feature? Click **Bugs & Feedback** at the top right of the settings window (or type `/stb report`): it gives you the form's link and, for a bug, a line to paste into it with everything we need. Or [open an issue](https://github.com/califaxop/stormbar/issues/new/choose) directly: there's a short form for each.

## Recent changes
- **1.7.1:** The bar now waits for the game to confirm a cast according to your latency, so a cast that goes off while you move at the last moment flashes green instead of showing "Interrupted", even on a slow connection.
- **1.7.0:** We've made Edit Mode work like Hereabouts': Blizzard's own blue box (gold when selected), snapping to your unit frame, the action bars, the minimap and the screen's middle with gold guide lines, staying attached to the frame you place it against, arrow keys that keep moving while held, and Edit Mode's own dialog for the bar's options.
- **1.6.0:** We've made casts stand out from swings: the bar turns blue while you cast (choose your own in Cast colour and Channel colour), and the spell's icon and the weapon's icon each have their own switch (Spell icon while casting, Weapon icon).
- **1.5.2:** We've fixed Blizzard's cast bar showing again alongside Stormbar's after a loading screen or Edit Mode, with "Hide Blizzard's cast bar" on: it now stays hidden.
- **1.5.1:** We've added a Changelogs tab to the settings window (the note icon at the end of the icon row): the latest changes to each of our addons you have installed.
- **1.5.0:** A new settings window in the game's own Settings design (the same with any UI installed): pages down the left (Bar, Moving, Other Cast Bars, Status), the game's checkboxes, sliders and buttons, and a search box that jumps to any setting. The Status page shows what the bar is doing. The Edit Mode dialog and Bugs & Feedback window match. The bar itself still follows FlareUI and EllesmereUI. With several of the author's addons installed, each settings window shows them all as icon tabs at its top left: click one for its settings, in the same place.
- **1.4.0:** "Bugs & Feedback" now sits at the top right of the settings window, next to the ×. It opens a window (like Questie's trace export) with the form's link to copy at the top, for bug reports, feedback and feature requests, and for a bug, one line to paste into the form with your version, the game client, the bar's state, its settings and the cast bars it replaces; never your name, realm or guild. Also `/stb report`. The settings window is now solid and comes to the front when opened or clicked: with several addons' settings open, they no longer show through each other.
- **1.3.1:** Fixed: the settings window's text is readable with EllesmereUI installed (EllesmereUI's quest tracker shrinks the game's tracker fonts to 1 px, and the window used them). No style settings any more: the look follows EllesmereUI or FlareUI on its own whenever one is installed.
- **1.3.0:** EllesmereUI style when EllesmereUI is installed: flat bars with a thin black border in its font, and the settings window painted by EllesmereUI's own skinning API (its theme and accent colour). EllesmereUI style can be turned off under Look.
- **1.2.6:** Native look: the bar, its icon and the settings use the game's own tooltip border in bronze (without FlareUI style).
- **1.2.5:** Lighter: the time on the bar is redrawn only when it changes (10 times a second instead of every frame).
- **1.2.4:** The "Report a bug / suggest" link box is solid now and stays put over the settings window until you close it.
- **1.2.3:** New "Report a bug / suggest" button in the settings, linking to a short feedback form.
- **1.2.2:** No more "- No Text" after some object casts (e.g. "Opening").
- **1.2.1:** No more red flash for casts that go through at the last moment.
- **1.2.0:** New settings style; success flash with your own color.
- **1.1.0:** Choose which weapon's swing to track.
