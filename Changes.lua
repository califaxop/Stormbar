-- What's new (the Changelogs tab in the settings window, Suite.lua): the latest versions, newest
-- first, in players' words ("We've fixed...", "We've added..."). Updated with each release.
local _, ns = ...
ns.Suite.Changes("Stormbar", {
  { "1.7.1", {
    "We've made the bar wait for the game to confirm a cast according to your latency, so a cast that goes off while you move at the last moment flashes green instead of showing \"Interrupted\", even on a slow connection.",
  } },
  { "1.7.0", {
    "We've made Edit Mode work like Hereabouts': Blizzard's own blue box (gold when selected), snapping to your unit frame, the action bars, the minimap and the screen's middle with gold guide lines, staying attached to the frame you place it against, arrow keys that keep moving while held, and Edit Mode's own dialog for the bar's options.",
  } },
})
