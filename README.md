NOTICE: Mud and Gore is a violent mod, even so for Mud and Blood. Gone are the ham-esque meat chunks: soldiers will writhe in pain, throw up from being near blasts due to brain injuries, get dynamically shot or blown to pieces, and rot or freeze depending on the environment. I am surprised codex even worked on this, the amount of variations, sprites, and complex animations covered with a minimal impact (at least for me) on performance is really crazy. This and RealUniform were the first mods I had codex churn out for MnB 1.0's Quartermaster. For me, the game feels a lot more immersive with this and RealUniform. This was originally based off artwork I made in 2023

# Mud and Gore 0.4.0
Experimental QuarterMaster mod for Mud and Blood 1.0. Contains graphic combat effects.

## Try it
1. Use QuarterMaster 3.2.0 or newer and a separate test profile. Disable Quiet Gore first. Drop the complete ZIP into the launcher and enable Mud and Gore. German Side is optional. If used, load it first.
2. Launch a fresh battle. Press **Ctrl+F8** to toggle the preview. It runs on loaded game sprites and cycles every five seconds. The second pair shows burning. It does not spawn units, change the save or pause play. The shortcut is rebindable in Controls.
3. In Mod Settings, toggle wounds, blast replacement, burning or movement independently. The distance setting changes new fragment spreads. Disable the mod and restart to revert.

## Effects
- Ten simulated wound layouts on ordinary deaths. A known killer's position determines the spray direction. Locations are visual variations, not actual hit detection. Small pools grow over several seconds.
- Three blast layouts cut a unit's current casualty image into pieces. Clothing, equipment, darkened edges and the original silhouette travel with the fragments. The game still processes its own gib call. The mod filters newly appended, recognizable gore effects only after preparing a replacement. Unknown names, delayed effects or another mod's particles may remain. A missing source image leaves the original effect intact.
- Ignition, burning, full blaze, charring and a charred body. A flamethrower ignition identified by CampaignMemorial.ignite starts at full blaze. Other ignitions follow the full progression. A soldier may still survive if extinguished. The mod does not assign health, kill credit or damage.
- **Stop running while burning** is on by default. It holds the soldier at ignition while the game applies fire damage. This can change exposure and targeting. Switch it off to retain movement. The prone appearance alone does not indicate a confirmed kill. Use the same settings for all players if experimenting in co-op. Multiplayer has not been tested.

## Verification and diagnostics
The preview tests rendering only. Check the Patches tab for the load and corpse patches and all three burn patches. In a fresh battle confirm ordinary and explosive kills, fire movement, final body placement and score. If old gibs persist, turn on **Log effect names** for one explosion and look for the lines prefixed [Mud and Gore]. If the preview works but the battle does not, check for unmatched patches or other mods replacing the same draw calls. The first use of an unfamiliar corpse image may briefly pause while it is read and cached.

Tested under LÖVE 11.5 using simulated game calls with QuarterMaster's actual event, combat and drawing runtimes and German Side 0.23.5 costume code. The Windows game and launcher were unavailable. Exact anchors, particle names, body positions, fire sources, saves and mod combinations still need live validation.

## References
[Dynamic Gore Concept](https://steamcommunity.com/sharedfiles/filedetails/?id=2874698550) and [Burning Bodies Concept](https://steamcommunity.com/sharedfiles/filedetails/?id=3117456232) inspired the effects. This ZIP uses the game's loaded sprites and includes no Steam artwork or game files. The separate test video uses Modular Soldiers by HappiCroco for stand-in soldiers, with simulated weapon fire, blast dust and terrain made for the test.
