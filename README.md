NOTICE: Mud and Gore is a violent mod, even so for Mud and Blood. Gone are the ham-esque meat chunks: soldiers will writhe in pain, throw up from being near blasts due to brain injuries, get dynamically shot or blown to pieces, and rot or freeze depending on the environment. I am surprised codex even worked on this, the amount of variations, sprites, and complex animations covered with a minimal impact (at least for me) on performance is really crazy. This and RealUniform were the first mods I had codex churn out for MnB 1.0's Quartermaster. For me, the game feels a lot more immersive with this and RealUniform. This was originally based off artwork I made in 2023

Mud and Gore 0.20.1

### Changes in 0.20.1

* An upright soldier caught by a flamethrower can complete a 2.4-second, four-frame flailing sequence across the transition to a ground casualty. Additional flame hits leave the sequence running. Damage and death still apply immediately. Bullets and blasts can interrupt it. Pinned soldiers and casualties in cover keep their own poses.
* The viewing co-op client can show the host's burning soldiers without running damage, movement or ignition audio a second time.
* **Snow accumulation** now defaults to Off. If you previously saved a duration, choose Off to stop accumulation without resetting other options.
* Casualty voices drop released sound handles during transitions. The 30th Waffen Grenadier voice exclusion also applies when older units lack the silent marker.

### Changes in 0.20.0

* Crawling casualties rest on their stomachs and turn their heads. They can roll onto their backs at cover or near a friendly medic, or near another friendly when a medic is unavailable.
* Burning casualties move more intensely and for longer, including in cover. The default burn time is 16 seconds with individual variation. Smoke lingers for 60 seconds after the fire.
* Fallen soldiers collect snow in stages during active snowfall. Full coverage takes 180 seconds of snowfall by default. Clear weather pauses accumulation. A winter map alone does not start it. Adjust the burn, smoke and snow times in Mod Options.
* Improved the RealUniform fallback for Trench casualties and fragments with missing outfit data. Vanilla remains supported.
* **Reset to default settings** restores the mod settings. **Set to vanilla settings** switches off the effects without uninstalling the mod.

### Changes in 0.19.4

* When a gun crew casualty is reported by position and faction alone, fragments can inherit the occupied gun's seasonal kit from RealUniform 0.6.1. Named infantry keep their own clothing. Without RealUniform the game continues to supply the sprite.
* Large groups of blood spots share camera and timing calculations. The renderer retains the same spot count, lifetime, fade, water behavior and scaled or rotated view support.
* Garands and Sturmzug 1.8.2 remains optional. This update retains the existing casualty voice library.

## Community mod and audio rights

This community mod is unofficial. It is not official content from urbgames. urbgames is not affiliated with EA. No profit is made from this mod.

All rights to the German Medal of Honor voice recordings belong to Electronic Arts (EA). The recordings will be removed at EA’s request.

All rights to the German and Russian Red Orchestra 2 voice recordings and the Rising Storm voice recordings belong to Tripwire Interactive. The recordings will be removed at Tripwire Interactive’s request.

These notices cover the audio in Garands and Sturmzug and Mud and Gore. They do not grant permission to redistribute third-party recordings.

## In this build

### Casualty voices in 0.19.3

This update adds **141 clips** for downed and dying soldiers. The German set includes 57 cuts from Red Orchestra 2. The American set includes 84 cuts from three Rising Storm performers. The new selections exclude Eastern Front, Russian, Pacific, Marine Corps and Japanese references.

* Soldiers bleeding out can call for help. Longer death sequences can progress from an impact to a gasp or a few last words and a final breath. Short deaths skip spoken farewells.
* Separate sounds cover severe limb injuries, burning, choking and labored breathing. Stabilizing a patient stops calls for help. The voice channel drops expired reactions during heavy fighting.
* **Mixed** keeps stock sounds in rotation. Select **New sounds** under **Casualty sound set** to hear more of the bundled clips. Personal sound overrides take priority.

Keep one copy of this mod enabled. It works alone or alongside Garands and Sturmzug 1.8.2, which handles speech and panic for soldiers still fighting.

### Mud and Blood 2 casualty audio

Version 0.19.2 added **46 cuts** from the supplied Mud and Blood 2 recording. Short grunts and longer cries follow actual damage. Soldiers who go down can gasp on impact and call for help later. A casualty’s wound location can select a leg, abdominal, face or throat reaction when that information is available. Some longer death poses can progress from an initial cry to labored breathing. Stabilizing a patient stops the added bleeding calls.

**Casualty sound set** defaults to **Mixed**. Choose **New sounds** to hear more recorded lines during follow-up reactions. **Voice spacing** defaults to four seconds between starts. Two seconds allows more activity during a firefight. **Casualty voices** adjusts the volume. Your own recordings still have priority.

This mod works alone. When Garands and Sturmzug 1.8.2 is active, it takes over hit reactions above 10 HP. The 24 shared recordings are in both packages to support separate installations. Each mod checks the other’s voice channel. The game still controls its own sounds.

### Equipment on crawling soldiers

Radios, flamethrowers and engineer packs follow the shoulder straps in all six crawl frames. The belt grenade moves with the waist. The same placement is used for wounded soldiers and for the final crawl after a lethal hit. The game’s comms role and GermanSide engineers now retain their packs. The renderer centers each pack on its visible case, ignoring transparent margins and antenna length. Only the equipment sprites replaced on a casualty are hidden in the normal soldier draw pass. Inventory, loot, range and health are unchanged.

**Partial blast wounds** lets nearby explosions remove individual limbs from fallen soldiers and interrupt active death animations. A close heavy blast may take a second limb. Distance, blast type and intervening cover affect the result. Detached pieces fly away from the blast in discrete frames. A direct hit can still cause full destruction. Turn off Partial blast wounds to keep the earlier behavior. It requires both gib replacement and follow-up wounds. The added effects are visual and do not change HP or kill credit.

The earlier audio update added 77 cuts from the supplied Red Orchestra 2, Rising Storm and Mud and Blood 2 recordings, plus four German farewell lines moved here from Garands and Sturmzug. The 16 existing wordless effects and personal audio overrides remain available. The Allied compilation was processed to separate speech from its backing track. The selected lines avoid references to the Eastern Front and Pacific theater. Only wordless clips are used from the Russian recording.

Calls for help, terminal speech, coughing, labored breathing, severe limb injuries and burning have separate triggers. The long scream at **15:56** plays on the first eligible burning casualty with bundled audio, then joins the rotation. Playback is limited by visibility, distance and voice spacing. A personal burning clip takes priority. When both mods are active, Garands and Sturmzug handles speech, injury and panic for soldiers who can still fight.

**Casualty voices** defaults to 100% of the channel before distance attenuation. Previously saved volume settings remain in effect. The default is Mixed with four seconds between starts. Select New sounds to favor the bundled clips. Choose Off to silence the extra voices.

## House walls and vehicle tracks

**Cover poses** also handles the edges of recognized house floors. Wounded and fallen soldiers lean against the nearest wall. Interior blood pools use the floor boundary. Openings and irregular buildings depend on the map’s available floor and building data.

**Vehicle tracks** starts on. A moving tracked vehicle can flatten a fallen or crawling casualty along the path of its treads. The effect advances in discrete steps. Detection uses the vehicle’s motion, type and estimated track width. It changes the picture only. Existing damage remains if you switch it off.

Boys and PzB 39 hits use localized autocannon injuries. Radios, flame tanks and grenades stay visible with casualties when the equipment can be identified. Inventory and loot remain under game control.

The four running fire frames retain the uniform. Updated arm and chest poses use the native frame or RealUniform 0.6.1. The casualty sound set is included. It defers to an active Garands and Sturmzug voice line.

**Crawl toward safety** now includes a fallback route for isolated casualties. Each pull moves the soldier and leaves a short smear. A medic in reach, a blocked route, treatment, capture, wire or shelter can stop movement. Dying figures travel farther in their prone frames and carry their visible hit area with them.

**Bloody footprints** under Blood effects and performance controls footprints and ground crawl trails. They fade within 60 seconds by default. Fresh bandages fade in three steps over about three minutes. The three-mission retirement rule still applies.

Burning runners reach forward for the first 2.4 seconds, following game movement before collapse. Sheltered figures use their cover pose. The existing audio pack is included. Optional local recordings can be MP3, WAV or OGG.



## New audio

The ZIP also includes 16 original wordless sound effects generated with Sound, trimmed, level-matched and encoded as mono OGG files. **Casualty sound set** starts on Mixed. Choose New sounds to favor the new clips or Game voices for the older mix. Turn Casualty voices off to silence all extra cues. Personal volume and voice selection stay local in co-op.

American and German soldiers have separate cry and moan banks. Coughs, gasps and terminal breaths can play for either side. German Side swaps the banks with the armies. French resistance keeps its game recordings. The voice level defaults to 100% with at least four seconds between starts.

With Garands and Sturmzug's optional Direct Commander Action, an evacuation can leave a casualty visual without recording the commander's death.

## New reactions

Press **Ctrl+F8** in battle to compare the new frames. The first three pages show prone crawling, side rolls, limb holds and direct impacts. The preview advances every five seconds.

* **While bleeding out** controls poses for living soldiers at 1–10 HP. Mixed and Frequent crawl use alternating hands, knees and rest periods. **Crawl toward safety** starts on. Actual map positions change in short steps toward nearby cover or a friendly soldier, with a preference for medics. Switch it off to keep the poses in place. Holds only and Off disable travel too.
* The search is local, up to about 240 map units. It uses marked terrain and nearby obstacles. A custom map can contain unmarked barriers. Soldiers in recognized wire or cover stay put. Healing, stabilization, fire, capture or death ends the crawl.
* **Nonfatal hit reactions** adds short flinches and wound holds above 10 HP. Torso hits can occasionally cause spitting or vomiting. The default mix uses a 5% combined chance for these two torso reactions, with vomiting limited to heavier hits. Each completed Campaign mission ages existing bandages once. After three results, the old bandage disappears. A fresh injury has its own timer.
* After death, movement is visual only. Follow-up damage, a shot crossing the displayed figure, or a blast inside the reported damage radius ends the pose, even with repeat wound marks off. The game reports an aim line for misses. The mod approximates the path from that line.
* Direct artillery, heavy mortar and bomb hits near the blast center can split a destroyed body into eight jagged pieces with **Severe impact details** enabled. Panzerfaust impacts give a strong outward impulse. Tissue links are a rare variation. The normal spread control still applies.



**Co-op**  Install the same version on every machine and load Mud and Blood Co-op after this mod. The host runs gameplay. Checks used Co-op 1.18.1 Lua modules with simulated game calls and local packet transfer. A live networking session was unavailable.

## Blood effects and performance

Start with **Mod Settings → Mud and Gore → Blood effects and performance**. Balanced is the default. Performance, Balanced and Cinematic allow 10, 24 and 44 simultaneous sprays and cache up to 128, 192 and 320 individual settled images. The cache builds gradually as bodies enter view. Repeated hits and changes of pose, decay or burial invalidate it. Missing cache entries draw normally. PerfKit is optional.

The original red blood particles and decals with recognized names are hidden in the draw pass. **Show original red splashes** restores them. New impacts leave directional droplets. Severe wounds can pulse, with stronger flow from the neck than a limb. The effects do not change HP. Ground droplets fade within 45 seconds by default. Ground pools fade in stages with decomposition and disappear by stage four. With decay disabled they persist.

Water uses the map's tagged ground regions. Stains spread within their boundaries and disperse in 28 seconds by default. A river painted only into the background has no water boundary. Graves use translucent highlights and shadows so the actual ground texture stays visible, including across surfaces. No map screenshot is needed.

This release includes the casualty voices from the Audio build. Install **MudAndGore.zip** as a replacement for your previous Mud and Gore installation. Use one copy at a time. QuarterMaster 3.2.0 or later is required.

## Wounds on living soldiers

Leave **Wounds and blood pools** and **Wounds on living soldiers** on in **Mod Settings → Mud and Gore**. In a battle, press **Ctrl+F8**. Pages four and five show the same soldier overhead, prone and fallen, first wounded and then bandaged. Press the shortcut again to close. The battle continues during the preview.

* A confirmed hit marks a sleeve, the torso or a thigh. A thigh wound shows near the corresponding hip when the legs are hidden from above. The game usually omits the exact body part, so the mod selects a site once and reuses it through changes of pose. It keeps up to six sites and refreshes existing marks on repeated hits.
* Damage can leave a puncture, a cut or clustered fragment marks. Repeated bleeding ticks do not add new holes. A later fatal hit can leave its own mark. A wounded soldier who bleeds out keeps the earlier injury.
* **Bandages after healing** defaults to six seconds of unpaused battle time. Choose immediate, 3, 6, 12 or 20 seconds. The mod detects a rise in HP and applies it to the newest wounds first. Each treated site gets its own delay. Torn or stained cloth still shows at the edges. A fresh wound can reopen a dressed spot.
* The effects follow the drawn uniform, including RealUniform when installed. Wounds and dressings move with body parts and stay on surviving pieces. The mod leaves medic behavior, damage, aiming and recovery rates alone.

The mod uses HP changes as a treatment signal. Other sources of restored HP can also trigger dressings. Units first encountered at low HP start with their existing saved marks, if any. Loading a battle restarts the delay for a dressing still in progress. Disabling living wounds clears active soldiers' marks. Custom poses that use different body proportions may place a mark differently.

## Casualties in cover

**Mod Settings → Mud and Gore → Casualties in cover** is on by default. Keep **Wounds and blood pools** enabled for ordinary deaths. **While bleeding out** controls wounded reactions. **Stepped gunshot poses** and **Reaction frequency** control longer death reactions.

* **Trenches** use the connected floor rectangles around the hit. Soldiers slump against a bank or lie lengthwise in the trench. Pools, spatter and fragments stay inside the floor, including around corners.
* **Sandbags and barricades** support the shoulders on the side where the soldier fell. Bent knees and boots face away from the obstacle. The wall stops the pool.
* **Barbed wire and entanglements** have three poses. A shoulder or arm can snag, or the soldier can fold over the strands.
* **Wounded soldiers** brace, grip and turn in place. Healing returns control to the normal sprite. A soldier who bleeds out settles without replaying a full death sequence.
* **Damage** is applied before assembling the pose. Missing parts stay absent after repeated hits and during decay. The current uniform carries through from wounded to fallen. In cover these poses are visual only. In open ground, Crawl toward safety can move a living casualty. Damage, stats and kill credit are unchanged.

The mod uses the soldier’s own fallen frame and, when available, the top of the matching overhead sprite. RealUniform is optional. For a quick comparison in battle, press **Ctrl+F8**. Pages six and seven show four cover examples with reference scenery. The preview continues while the battle runs.

Cover recognition uses the map’s ground rectangles, obstacle centers and names, plus a fallback for standard props. A custom or rotated drawing can extend beyond its map hitbox. Unrecognized shapes and bodies saved before 0.13.0 keep the open-ground behavior. A fallen pose records the obstacle at impact. Destroying the obstacle later does not move that body. Turning off **Casualties in cover** displays the ordinary poses instead.

Checked in LÖVE 11.5 with QuarterMaster map, damage and drawing routines, simulated game events, stand-in base sprites and RealUniform 0.4.11. The retail game executable was unavailable. These checks used scripted battles.

## Field burials

**Bury friendly dead** defaults to on for both sides. An idle soldier within 56 map units of a friendly casualty watches one body at a time. After 45 uninterrupted game seconds he leaves an earth mound and nearby players hear the game's digging sound. Choose up to five minutes under **Time beside body**. Moving, firing, aiming or becoming pinned cancels the attempt. Pauses stop the clock. Loading a save resets unfinished timers.

The mound replaces the matching body, blood and attached debris in the draw pass. Disabling burial reveals the original remains again. No pathfinding, animations or orders change. Casualties from earlier versions without a recorded faction are left alone.

## Seasonal decay

**Seasonal decay** is on by default. During summer, small clusters of maggots appear on exposed skin in stages 4–7. They move between decay stages, then disappear as bone is exposed. Cold maps, Christmas events and winter months use progressively darker frostbite on exposed skin. Burns, clothing and equipment keep their existing artwork. The Body decay timer and eventual bone exposure are unchanged.

The mod reads the campaign date, German Side calendar and map conditions with or without RealUniform. Undated Classic maps without a season use ordinary decay. Turning Body decay off also disables both seasonal effects. Install one edition only.



## Shrapnel and casualty voices

Install this ZIP in QuarterMaster 3.2.0 or later. Disable any previous copy of Mud and Gore or Quiet Gore. RealUniform, German Side and Garands and Sturmzug are optional.

During a battle, press **Ctrl+F8** for a visual preview. The eighth page shows the two vomiting reactions. The ninth compares a grenade hit with a heavy artillery hit. Each page lasts five seconds. Press **Ctrl+F8** again to close. The battle continues during the preview.

## Vomiting reactions

Reactions use stepped animation. A small ground stain fades away over 36 seconds of battle time. These are visual effects only. They leave health, AI, stun duration, medic targets and combat rolls alone.

**Mod Settings → Mud and Gore** has two independent controls. Each offers Off and Always for testing. The preview plays both animations regardless of your choices.

* **Vomiting after blast stun** defaults to 8% for a fresh stun or a stun timer increase inside the stun range of a nearby artillery shell, heavy mortar or bomb. A soldier can react without losing HP. Suppression alone does not qualify.
* **Vomiting when wounded** rolls once when a hit takes a soldier from above 10 HP into bleed-out at 1–10 HP. The last damaging hit determines the chance. Ordinary bleed ticks never trigger another roll.

|Wound source|Rare (default)|Occasional|Often|
|-|-:|-:|-:|
|Artillery, mortars, bombs or gas|5%|15%|30%|
|Grenade fragments, other light blast damage or mines|3%|9%|18%|
|Small arms, vehicle gunfire or melee|1%|3%|6%|

Unknown causes are skipped. Always for testing gives a 100% chance for eligible events. A soldier must remain stunned or bleeding long enough to react. Death, recovery, stabilization, capture or catching fire interrupts the animation. A soldier can react at most once in 18 seconds. Saving preserves stains, while loading clears unfinished reactions. The Mixed setting includes some of the game’s existing voices.

## Shrapnel wounds

Under **Mod Settings → Mud and Gore**, leave **Wounds and blood pools** and **Shrapnel wounds** enabled. Turn off **Shrapnel wounds** to disable the new effects on future hits. Existing bodies keep their appearance.

* Grenade fragments leave small punctures and blood smears. With living wounds enabled, a survivor keeps the marks after the hit. A soldier bleeding out can show the wounds on the downed pose.
* Mortar, artillery and bomb fragments leave larger wounds. A casualty who dies from a heavy hit of at least 32 HP loses an arm or leg. Midrange hits of 14–31 HP can do the same. Smaller hits leave punctures.
* The mod reads the game's damage events through QuarterMaster. Native hits use health lost to estimate the number of punctures. Garands and Sturmzug reports its additional fragment count directly. Close hits of the same type combine into at most six visible punctures. Untagged fragment events use the lighter effect.
* The explosion centre uses the existing blast effects. A fatal direct blast can still scatter a body. The new visuals do not apply damage, change cover, reroll hits or change the time of death.

## Casualty voices

This edition plays extra cues on impact, during bleeding and during some death reactions. It mixes the new clips with installed cough, hurt and bleeding sounds. The game keeps control of its original audio. The visual preview does not play extra voices.

|Mod setting|Default|Options|
|-|-|-|
|Casualty voices|100%|Off, 6%, 12%, 18%, 24%, 40%, 60%, 80% or 100% maximum gain|
|Voice spacing|4 seconds|2, 4 or 8 seconds between starts|

Only one added voice can play at once. Distant casualties sound quieter. Crowded scenes drop missed cues. A soldier who recovers or is stabilized stops calling out. Voices pause with the battle. For the quietest mix, choose 6% and 8 seconds.

### Optional recordings

Create a folder named `MudAndGoreVoices` in the game's active LÖVE save directory, alongside the saves. Put your own short MP3, WAV or OGG files there and restart the game. Use lowercase names, numbers 1 through 8, up to 2 MiB per clip. If both formats exist at the same number, OGG takes priority. Clips longer than four seconds start to fade after four seconds.

|Example file|When it plays|Game voices fallback|
|-|-|-|
|`choke1.ogg`|Throat reaction or a bleeding soldier|Game cough|
|`wheeze1.wav`|Chest reaction or a bleeding soldier|Game cough|
|`moan1.ogg`|Other eligible wounds or a bleeding soldier|Faction hurt or bleeding voice|
|`rattle1.wav`|Near the end of a long death reaction|Silent|

Place your own authorized recordings in `MudAndGoreVoices/de/` for Germans or `MudAndGoreVoices/us/` for Americans. Each folder supports the examples above plus `cry1.ogg` through `cry8.ogg` or WAV and MP3 equivalents. Faction clips take priority over shared clips. Each category with a valid recording uses your clips in place of its fallback. Missing or unreadable files are skipped.

## Blood smears

Choose **Mod Settings → Mud and Gore → Blood smears**. **Standard** is the default. **Light** reduces the area and intensity, **Heavy** spreads blood farther, and **Off** restores the previous wound appearance. The setting applies to bodies already on the field.

Stains follow the visible uniform and exposed skin. Pistol hits leave smaller marks than rifle wounds. Cuts, punctures, torn edges and follow-up hits leave their own stains. When a soldier holds a wound, blood also transfers to the hand or glove. Stains darken as the body decays. Bullet hole size, ground pools, damage and healing are unchanged.

Page ten of **Ctrl+F8** shows a winter rifle wound and a face-down pistol casualty with the current setting.

## Fallen poses

Open **Mod Settings → Mud and Gore → Fallen poses**. Pages eleven through thirteen of **Ctrl+F8** show the five poses and the original for comparison. The preview changes every five seconds while the battle continues.

|Setting|Final position|
|-|-|
|Mixed (default)|Any of the five poses or the original. Soldiers who have played a hold, crawl or fire reaction finish on their backs.|
|On back|An arm extended, one hand resting at the belt, or one hand by the head with a bent knee.|
|Face down|A bent forearm near the head or an outturned knee with the other arm raised.|
|Original|The usual fallen frame. Earlier reaction settings still apply.|

New deaths use the selected setting. The final pose is saved with the body, so changing the setting leaves existing casualties alone. Keep **Wounds and blood pools** enabled for ordinary deaths. Fire uses its own switch. In open ground, dismemberment and blast damage keep the existing damage-specific frame.

The mod assembles each position from the soldier's own fallen sprite. The two face-down poses add a rear jacket panel, straps, pouch and canteen drawn in colors sampled from that uniform. A reaction ends with a single change of frame. The game still controls where the soldier falls. Follow-up hits and decay continue to affect the settled body.

## Wounds and reactions

The mod infers fatal hit location from weapon, distance and a stable seed. The game still determines health, kills, death time and recovery. Downed soldiers may crawl toward safety until treated or dead. A soldier who already played a downed animation will settle without starting a second long pose. Another impact can interrupt a death pose.

|Gunshot reaction|Duration|Chance when eligible|
|-|-|-|
|Chest or face hold|26–50 s|63%|
|Arm or hand|36–65 s|46%|
|Throat or leg|54–90 s|84%|

Head destruction and major torso damage skip these holds. The fixed poses are fitted to the 94 px wide fallen frame, 116–124 px tall. Unsupported sprites keep ordinary wound effects. Death timing and frequency start at By wound. Use the fixed options to compare.

Burning runners follow the game’s movement for a short time before collapse. The game still resolves fire damage. Disable Burning casualties for stock behavior on new ignitions. Hand-to-hand wounds and severe impact details have their own switches. Later hits can remove pieces after two small marks. Decay affects exposed flesh and preserves clothing. First bone appears at five times the selected delay, with the last stage at ten times that delay. Pausing stops the clock.

Install the MudAndGore folder with its mod.json and qm.toml together. For a GitHub release, use the asset name MudAndGore.zip.

