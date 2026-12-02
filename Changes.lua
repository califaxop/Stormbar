-- What's new (the Changelogs tab in the settings window, Suite.lua): the latest versions, newest
-- first, in players' words ("We've fixed...", "We've added..."). Updated with each release.
local _, ns = ...
ns.Suite.Changes("Stormbar", {
  { "1.7.0", {
    "We've made Edit Mode work like Hereabouts': Blizzard's own blue box (gold when selected), snapping to your unit frame, the action bars, the minimap and the screen's middle with gold guide lines, staying attached to the frame you place it against, arrow keys that keep moving while held, and Edit Mode's own dialog for the bar's options.",
  } },
  { "1.6.0", {
    "We've made casts stand out from swings: the bar turns blue while you cast (your choice: Cast colour and Channel colour in the settings), and the spell's icon and the weapon's icon each have their own switch (Spell icon while casting, Weapon icon).",
  } },
})
