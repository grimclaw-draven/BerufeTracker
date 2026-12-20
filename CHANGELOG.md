# Changelog

## 1.8.5

- Route: recipes a guide spells differently from the game (e.g. “Double-stitched Woolen Shoulders”) now show the game's name, and clicking them opens the profession window again

## 1.8.4

- World map and minimap: only Herbalism and Mining are shown now, Skinning is gone from the map; clicking a Skinning area in the route just opens the map
- Filter “Learned professions (best character)”: the note now says that your current character comes first and the best one only counts if yours lacks the profession

## 1.8.3

- Route: with several characters selected (e.g. “All characters (learned professions)”), skill and steps now come from the character you are playing if they have the profession, instead of the character with the highest skill; professions only another character has still show that character's route

## 1.8.2

- World map: where several ore types share a spawn spot, the most useful color is now drawn on top (orange copper is no longer hidden under red tin)

## 1.8.1

- Updated for WoW Forever 1.60.2 (also listed for 1.60.2 on CurseForge)
- Bank: items taken out for another character are no longer offered again and again; taken items fill up existing stacks in your bags instead of starting new ones
- Mail: bars and other intermediate products are now suggested for characters who cannot make them themselves (e.g. copper bars for a character without Mining)
- Mining: clicking a bar in the route or material list opens smelting
- "Cheapest calculated route": leftover materials that no route needs any more are used for a few extra crafts when it is worth it ("Try with stock"); the tooltip shows the chance of a skill point and the values
- Discolored healing potions are not taught by the trainer: marked as "Recipe missing", the tooltip and a click show who teaches them

## 1.8.0

- Characters tab grouped by faction: your faction on top ("count"), then the other faction under its own heading; characters sorted by level, then the guild banks of each faction
- Each character has a background in faction color and the faction banner (guild banks: a guild tabard)
- Selection menus (guide, filter) use the game's frame and the window background, with alternating rows

## 1.7.1

- Mail: the recipient is now filled in with the full name including surname, so the letter reaches your character
- The subject no longer becomes empty when you click again
- Sending automatically is now optional ("Mail automatically" in the Settings tab, off by default); otherwise "Attach for …" only attaches and you send it with "Send"

## 1.7.0

- Bank and mail help (Settings tab, off by default): at the bank, a window lists what this character needs for their professions and what your other characters need from your bank; "Take everything needed" moves it into your bags
- At the mailbox: what your other characters still need and you have to spare in your bags; one click attaches and sends it ("Send to …"), everything at once or a single material; sent materials count for the recipient right away
- While taking or sending, the button turns into "Stop"

## 1.6.0

- New "Settings" tab: filter, "Open only", which stock counts, leaving out gathering professions, highlight and sound; the header of route and materials is slimmer
- Choose which materials count as available: all characters of your faction, only the current character (bags, bank, mail) or only its bags
- Calculated routes update a few seconds after looting, a skill-up or a new recipe, in the background without lag (waiting during combat); button "Recalculate routes" in the route
- Purchase cost now sits fixed at the bottom of route and materials
- Shift-click on a material searches it in the auction house or links it in chat, like in your bags
- Calculated routes use your stock more sensibly: materials that would run out anyway no longer count as free, so cheaper recipes are chosen
- Trainer recipes are only suggested from the skill at which WoW Forever teaches them (e.g. Simple Poultice from 90, Healing Potion from 110); taken-over guide sections respect this too
- Fixed: a recipe learnable just below your skill (e.g. Red Woolen Bag at 91) was suggested as if its pattern were free
- Fixed: the combined loop route on the map did not update after newly learned spawn points
- Selection buttons now always look highlighted

## 1.5.1

- "Open only" now hides professions at skill 300 completely
- Missing recipes show where to get them: nearest vendor, quest with quest giver, or the enemies and areas that drop them
- Click on a missing recipe: waypoint to the vendor, otherwise to the quest giver or an enemy that drops it; each further click goes to the next one ("quest giver 1 of 2")
- Many more WoW Forever vendor recipes have a price and are now considered by the calculated routes, so their recommendations can change
- Recipes and reagents updated to the current WoW Forever game data; locations, vendors and gathering areas updated too
- If no exact location is known, the name and, if available, the area are shown without a waypoint

## 1.5.0

- Gathering areas: under Herbalism, Mining, Skinning and Fishing the route lists the best maps for your current skill, by density and distance, with the skill range in which each pays off and colored by difficulty. Click opens the map, right-click hides everything again
- World map: spawn points and a loop route for your gathering professions on every zone map and on the minimap; herbs as squares, ore as diamonds
- World map panel (button at the bottom left): turn Herbalism and Mining on or off, a combined route for both, single materials with their icon, and skill colors (gray to red)
- Hovering a zone on the world map shows the skill range of your gathering professions there
- Spawn points missing from the data are learned when you gather there
- Fishing: skill range per zone and recommendation of the most demanding zone where you still catch reliably
- Trainers: many missing trainers added (other titles, WoW Forever trainers); trainers teach one rank higher than in Classic, as seen in game
- Click on a trainer or material: waypoint and map open at the nearest one, each further click goes to the next one ("trainer 1 of 18")
- BerufeTracker tab at the profession window (next to the ATT tab): docks the route of the open profession beside it
- Highlight and sound only for gathering professions the character has learned; skinnable corpses that still have loot are recognized; works together with PÄNIK's NPC pause
- Enemy tooltip: "Skinning" in the skill color for this beast; beasts that cannot be skinned no longer show leather
- Herb and ore tooltip shows the current chance of a skill point
- Waypoint bar now sits next to the minimap
- Click on a route step or a craftable material: the profession window opens with the recipe selected and the amount filled in (at most what you can craft now); recipe missing: waypoint to the recipe vendor or trainer
- Tooltips of route steps and craftable materials show the current chance of a skill point when crafting
- Right-click on the minimap button, the map button or a gathering area shows or hides spawn points and routes; your selection is kept

## 1.4.0

- "Highlight gatherables" (formerly "Highlight ore/herbs") is on automatically when the character has Herbalism, Mining or Skinning, with a much bigger sparkle effect: pulsing glow, light beam and twinkling stars circling the object
- Skinning: skinnable beasts glow too (light beige), gray if your skill is too low
- New option "Sound" next to it (or /berufe glitzern ton): a quiet ping as soon as something you can gather is nearby, once per object; works with or without the glow
- Works together with PÄNIK Gildentools instead of staying off; turn off ore and herbs there, otherwise both glow
- Herb and ore tooltip ends with an empty line, so lines of other addons below are set apart

## 1.3.2

- Minimap button: tooltip with a short description and what clicking and dragging do
- Minimap button uses LibDBIcon when another addon provides it, so minimap button collectors (e.g. Leatrix Plus) show it with its own tooltip
- The addon list shows the version number instead of "@project-version@"

## 1.3.1

- New option "Highlight ore/herbs" (Materials tab or /berufe glitzern): herbs and ore veins nearby glow, bright when you need the material or gathering still gives skill points; stays off while PÄNIK Gildentools or another addon already does this
- Calculated routes use materials you already have first while they still give skill points (e.g. Anti-Venom before Wool Bandage, Mud Snapper before Catfish); the fastest route only if it costs no extra time
- Recipes count as learned only for the character of the route if that character has the profession; otherwise recipes of your other characters count
- Herb and ore tooltip: about how often you still need to gather, until gray and for your professions
- Tooltip: "Still missing" is red

## 1.3.0

- New own guide "Fastest calculated route": the recipes with the shortest crafting time, including cooldowns of materials such as Mooncloth
- Crafting time and cost from now under every profession, for every guide
- "Cheapest guide route" is now calculated skill point by skill point like "Cheapest calculated route"; neither of them is ever more expensive than one of the other guides
- Own routes count the skill-up chance of every point and use your materials only as long as they last
- No more lag after crafting: own routes are calculated in the background when the window opens
- New default filter "Current character"; filters renamed to "All characters (learned professions)", "Learned professions (best character)" and "All professions (also unlearned)". The route shows only the professions of the selection, unlearned ones only with their first trainer
- Materials and route show the same purchase cost, including trainers, recipes and an estimate for materials without a price
- Profession window of the game: the recipe your route recommends next has a fine frame and a tinted background; hovering it shows which guide recommends it, the materials and which characters hold them
- Herbs and ore: the tooltip shows whether gathering still gives skill points
- Characters tab: level, guild, gold, professions and materials of every character; guild banks follow the characters of their guild
- Gold amounts with coin icons
- Window: minimum size, clearer indentation; expanded professions are remembered per character
- Fixed: bags, skills and recipes of a character could be lost on logout

## 1.2.0

- Two own guides: "Cheapest calculated route" (from all recipes of the profession in the Forever game data: for every skill point the cheapest recipe by color and skill-up chance) and "Cheapest guide route" (from the steps of the other guides)
- Cost from now on for every guide in the guide menus and next to "Guide for all:", including trainer and recipe costs; materials you already have count as free
- Vendor goods with limited stock only count if they are on the auction house; the price scan now also covers recipe items
- Intermediate products (bolts, bars …) are bought on the auction house when that is cheaper than crafting them
- Route follows the character chosen in the filter; main professions first, then First Aid and Cooking, Fishing last
- Steps with a long cooldown or only available through a quest are marked
- The window can be resized
- Enemy tooltips show which needed materials they drop, with chance and amount (data: cMaNGOS)
- Disenchanting: the item tooltip shows the possible results with chance and amount
- Trade goods that no route needs say "Not needed by any route"

## 1.1.1

- The need at ore veins and herbs now shows reliably, also when moving straight from one node to the next
- Portuguese: button "Escanear preços" instead of "Varrer preços"
- READMEs in all game languages

## 1.1.0

- All game languages: English, German, French, Spanish, Portuguese, Italian, Russian, Korean and Chinese (simplified and traditional)
- Names of items, recipes, trainers, vendors and nodes in the language of the game
- Professions, items and recipes are recognized regardless of the game language

## 1.0.1

- Trainer rank Apprentice (1-75) added to the route
- All ranks show their range, e.g. "Journeyman (75-150)"
- Completed ranks still name their trainer
- The current rank stays colored and visible with "Open only"

## 1.0.0 – first release

- Material need of all professions 1–300, broken down to base materials, across all characters and banks
- Filter "All professions" adds up every character with their own professions and skill; also "Learned professions", "Each profession once" (including unlearned ones) and single characters; gathering professions can be left out
- Need and stock only count for characters of the current faction
- Routes from six guides to choose from, with recipe status and trainer visits
- Auction House scan with cost display
- Sources per material: nodes, mobs, nearest vendors
- Waypoints to trainers and vendors with direction arrow, map label and description in the chat link
- Need in item tooltips and at ore veins and herbs in the world
- Professions, categories and materials sorted alphabetically
