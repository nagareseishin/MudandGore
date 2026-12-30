# Mud and Gore 0.20.1

### Changes in 0.20.1

- An upright soldier caught by a flamethrower can complete a 2.4-second, four-frame flailing sequence across the transition to a ground casualty. Additional flame hits leave the sequence running. Damage and death still apply immediately. Bullets and blasts can interrupt it. Pinned soldiers and casualties in cover keep their own poses.
- The viewing co-op client can show the host's burning soldiers without running damage, movement or ignition audio a second time.
- **Snow accumulation** now defaults to Off. If you previously saved a duration, choose Off to stop accumulation without resetting other options.
- Casualty voices drop released sound handles during transitions. The 30th Waffen Grenadier voice exclusion also applies when older units lack the silent marker.

### Changes in 0.20.0

- Crawling casualties rest on their stomachs and turn their heads. They can roll onto their backs at cover or near a friendly medic, or near another friendly when a medic is unavailable.
- Burning casualties move more intensely and for longer, including in cover. The default burn time is 16 seconds with individual variation. Smoke lingers for 60 seconds after the fire.
- Fallen soldiers collect snow in stages during active snowfall. Full coverage takes 180 seconds of snowfall by default. Clear weather pauses accumulation. A winter map alone does not start it. Adjust the burn, smoke and snow times in Mod Options.
- Improved the RealUniform fallback for Trench casualties and fragments with missing outfit data. Vanilla remains supported.
- **Reset to default settings** restores the mod settings. **Set to vanilla settings** switches off the effects without uninstalling the mod.

### Changes in 0.19.4

- When a gun crew casualty is reported by position and faction alone, fragments can inherit the occupied gun's seasonal kit from RealUniform 0.6.1. Named infantry keep their own clothing. Without RealUniform the game continues to supply the sprite.
- Large groups of blood spots share camera and timing calculations. The renderer retains the same spot count, lifetime, fade, water behavior and scaled or rotated view support.
- Garands and Sturmzug 1.8.2 remains optional. This update retains the existing casualty voice library.

### Casualty voices in 0.19.3

This update adds **141 clips** for downed and dying soldiers. The German set includes 57 cuts from Red Orchestra 2. The American set includes 84 cuts from three Rising Storm performers. The new selections exclude Eastern Front, Russian, Pacific, Marine Corps and Japanese references.

- Soldiers bleeding out can call for help. Longer death sequences can progress from an impact to a gasp or a few last words and a final breath. Short deaths skip spoken farewells.
- Separate sounds cover severe limb injuries, burning, choking and labored breathing. Stabilizing a patient stops calls for help. The voice channel drops expired reactions during heavy fighting.
- **Mixed** keeps stock sounds in rotation. Select **New sounds** under **Casualty sound set** to hear more of the bundled clips. Personal sound overrides take priority.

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

## Community mod and audio rights

This community mod is unofficial. It is not official content from urbgames. urbgames is not affiliated with EA. No profit is made from this mod.

All rights to the German Medal of Honor voice recordings belong to Electronic Arts (EA). The recordings will be removed at EA’s request.

All rights to the German and Russian Red Orchestra 2 voice recordings and the Rising Storm voice recordings belong to Tripwire Interactive. The recordings will be removed at Tripwire Interactive’s request.

These notices cover the audio in Garands and Sturmzug and Mud and Gore. They do not grant permission to redistribute third-party recordings.
