-- What's new (the Changelogs tab in the settings window, Suite.lua): the latest versions, newest
-- first, in players' words ("We've fixed...", "We've added..."). Updated with each release.
local _, ns = ...
ns.Suite.Changes("Stormbar", {
  { "1.5.2", {
    "We've fixed Blizzard's cast bar showing again alongside Stormbar's after a loading screen or Edit Mode, with \"Hide Blizzard's cast bar\" on: it now stays hidden.",
  } },
  { "1.5.1", {
    "We've added a Changelogs tab to the settings window (the note icon at the end of the icon row): the latest changes to each of our addons you have installed.",
  } },
})
