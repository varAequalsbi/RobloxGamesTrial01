# Gameplay flow

Read the server files in this order. Each module name below is a file in src/server unless marked client or shared. Search for the function name to jump to the handoff.

| Step | Owner and entry point | What happens next |
| --- | --- | --- |
| Boot | init.server.luau → startMechanics | Validates models, sites and remotes. Starts ExpeditionProgress, ArenaEncounter with Expedition.fightFinished as callback, Expedition and Training. PrototypeStatus wakes client/init.client.luau → tryStart. |
| Spawn | ExpeditionProgress.start → beginSession → assign | One session per player owns plot, unique finds, issued collectible Tools, display and coins. Four plots. CombatTools.start → join → supply issues Sword, Gun and Bow into the native Backpack. |
| Dig | Expedition.start → addPatch → onHold | shared/ExpeditionSites maps patch to arena and find. Server checks plot, distance, access and availability. Prompt confirmation plus the Heartbeat deadline in updateBrush triggers reveal. Starter takes 2 seconds, Brush II takes 1.65. |
| Encounter | Expedition.start Heartbeat → ArenaEncounter.tryBegin → enter | After the 1-second reveal, validate the character and arena. The single encounter holds player, guardian, HP, phase, timing and combo. stepGuardian cycles Awake → Approach → Windup → Recovery → Approach. |
| Attack | client/CombatController.start → selectTool → activate | Tool activation, bow release or dodge sends shared/CombatAction. ArenaEncounter.start checks owner, character, arena and action. CombatTools.equipped checks exact server-issued Tool identity. Reload can run outside a fight. |
| Damage | ArenaEncounter.applyGuardianDamage | Sword, gun and arrow paths below converge here. Updates guardian HP and publishes feedback. No damage handler grants items. |
| Victory | ArenaEncounter.start Heartbeat → finish → Expedition.fightFinished | Zero HP resolves Won. Clear encounter, projectiles and guardian, then call the registered callback. Only a matching Fighting attempt with Won calls ExpeditionProgress.grant. Loss or exit releases the patch without a grant. |
| Collect | ExpeditionProgress.grant → issueCollectibleTool → ExpeditionWorld.createFindTool | Record the find once, update attributes and equip the Tool through Humanoid. Duplicate IDs return false. A replacement Backpack restores owned, undisplayed Tools. Expedition.release resets the patch and cooldown. |
| Display | ExpeditionProgress.addPlot → permit → replaceDisplay | PlaceFind checks owner, proximity, equipped Tool identity and ownership. Create the display before consuming the Tool. Swapping returns the prior find to the Backpack. RemoveFind stores it and stops income. |
| Income | ExpeditionProgress.start Heartbeat → payDueIncome | A displayed find schedules the next tick. Credit elapsed whole ticks every 2 seconds using Expedition.Finds income. Coins and other player attributes mirror server state to client/ExpeditionController. |

## Combat and tuning

- **Sword** uses ArenaEncounter.swingSword → BasicMelee.ready, inArc and hit. shared/CombatTimeline sets the 0.25-second cooldown. PrototypeConfig.Player sets 10 studs, 160 degrees, five hits of 1 then 10. Only confirmed melee hits advance the count. The legacy SwordDamage attribute shows swordStat from levels and training. It does not scale the fixed combo.
- **Gun** uses CombatTools.fire and cast. PrototypeConfig.Gun sets range 90, damage 4, capacity 3, interval 0.4 and reload 2 seconds. The player loadout retains ammo and reload deadlines across swaps.
- **Bow** uses CombatTools.draw → fire → step → ArenaEncounter.resolveArrowImpact. PrototypeConfig.Bow sets 1 second to full charge, 3–6 damage, 1 second between releases and 55 studs of travel. Each arrow stores its release distance. Only a hit on the active anchor scales from 1× at 15 studs to 2× at 30. updateWeakSpot holds the point during aim and flight. client/BowDisplay reads the tagged part for UI only. No interrupt.
- **Guardian rules** live in PrototypeConfig.Guardians. Moss is Stone (105 HP, five chest points). Upper is Frost (150 HP, no weak spot, safe center on the area attack). StudioHealthMultipliers applies only under RunService:IsStudio(). GuardianVisual owns poses and warning geometry. PresentationSignals forwards effects to clients.

## Add a guardian

1. Add a Guardians entry keyed by arena ID. Provide its Workspace path, floor, spawn, style, HP, movement and move order. Use existing Close and Area definitions. Specify a direct body part and local Spots, or an empty list. Keep test overrides separate.
2. Add a shared/ExpeditionSites row. Match its Find to Expedition.Finds and an ExpeditionFinds model. Update the capacity list in ExpeditionProgress for a new find. Export changed Studio assets and update the standalone mapping.
3. Currently Upper routes to UpperRuinsRoute and requires Brush II plus a Moss find. Other sites use PrototypeExpedition. Review init.server, Expedition.addPatch and client/ExpeditionController for a new site container or access gate. Extend stepGuardian and GuardianVisual only for new move types. Reuse finish and grant.

## Manual checks

1. **Stone** — Brush Moss gravel, check 63 Studio HP, sword crit on hit six, gun reload across a swap and the bow circle. Win, inspect one equipped reward, place it on your plot and confirm +1 coin every 2 seconds. Store and confirm income stops. Re-place and repeat the same find to check deduplication.
2. **Frost** — Buy Brush II for 20 coins after a Moss find. Use Upper gravel. Check 150 HP, no bow circle and the safe center during the ring. Win and swap in the new collectible. Confirm the previous Tool returns and only the new rate pays. Lose a repeat fight and check that no Tool is added.
