# Fel Covenant

A compact Warlock utility bar for World of Warcraft: Forever. It tracks Soul Shards, Healthstones, Soulstones, weapon stones, Demon Armor, and Unending Breath. It also includes a summon roster and an optional standalone demon button.

The settings window has **Spells** and **Demons** tabs. In **Demons**, drag a demon name or handle to set the flyout order, choose one of five icons for each demon, and hide demons you do not want in the flyout. The standalone button follows the chosen demon icon. Learned demons appear in your chosen order. Eye of Kilrogg is available as an optional scout row, hidden by default. Casting the Eye does not change your preferred demon or the main button's spell.

**Summon Desk V1:** Click the Summon icon to open a movable request queue. Exact phrases from current group members in party, raid, instance, or group-member whispers are added once. Defaults include `1`, `123`, `sum`, `summ`, `summon`, `summon pls`, and `summon please`; edit them in the **Summons** settings tab. The icon shows the number waiting. Click **Summon** on a row to start a Ritual of Summoning. A completed ritual moves the person to **Awaiting arrival**, where **Retry** appears after the configured timeout; **Done** removes them manually. Two valid nearby readings after they were previously far away clear the request, including when another Warlock summoned them. **+ Target** adds a current group member manually, and **All group** opens the existing roster. The queue is for the current play session; settings persist per character. During combat, the Desk shows counts and the next name while actions wait for combat to end.

The settings include large on-screen warnings for Soul Shards below your configured reserve and missing Demon Armor (or Demon Skin before Armor is learned), plus an optional warning when you have no Healthstone. The visible warnings form one compact stack that grows downward as more appear. In **Screen alerts**, use **Alert size** to scale the entire stack from 65% to 160%. Click **Move stack**, drag any warning to position the whole stack, then click **Lock stack**. The size and position are saved for your character. Earlier individual warning positions migrate to a single stack position.

Click a warning to act: low shards casts Drain Soul on your target, no Healthstone casts Create Healthstone, and missing armor casts your highest learned Demon Armor or Demon Skin. Spell actions use secure buttons. Alerts that appear for the first time during combat remain visual reminders until combat ends; an action button already active when combat begins stays available until combat ends.

The armor reminder reads the player's active aura through the supported Forever aura APIs and checks all Demon Armor ranks. When aura data is unavailable, it shows "Check buff" instead of claiming the buff is missing.

Copy this folder to `World of Warcraft/_forever_/Interface/AddOns/FelCovenant`, then restart the game or reload the UI. Open settings with `/fel settings` or the minimap button.

The Lua files listed in `FelCovenant.toc` and the `Art` folder are the addon. `Desktop.lua`, `FelCovenant.lua`, and `Theme.lua` are older local files and are excluded from this repository.
