# 🥁 BECOME A ROCKSTAR: Phase 1 Studio Setup

Phase 1 includes the Bedroom Garage venue, 5 drum pads (touch, mouse or keyboard), "drum freely" beat scoring, combos, 3 escalation tiers (the walls blow off at a 30 combo), 3 songs, XP and levels, Notes, 2 drum kits, saving, and a results screen.

Setup takes about 15 minutes. You'll create **10 scripts** and paste code into each one.

---

## Part 1: Create and publish the place (one time)

1. Open **Roblox Studio** and choose **New → Baseplate**.
2. **File → Publish to Roblox**. Create a new game named `BECOME A ROCKSTAR`. Saving only works on a published game.
3. **Home tab → Game Settings → Security**. Turn on **Enable Studio Access to API Services**, then click **Save**.
4. **View tab**: make sure **Explorer**, **Properties** and **Output** are all open.

## Part 2: Create the scripts

For each row in the table:

1. In **Explorer**, hover over the **Location** and click the **+** button, or right-click it and choose **Insert Object**.
2. Pick the **Type** shown in the table.
3. Rename it to the exact **Name** shown: press F2, type the name, then press Enter. Capitals matter.
4. Double-click the script to open it. Press **Cmd+A**, then **Delete** to clear the default line.
5. Copy the code with that row's command from the list below the table. Click Run in the Claude app, or paste the command into Terminal.
6. Click inside the script in Studio and press **Cmd+V**.

| # | Location | Type | Name |
|---|---|---|---|
| 1 | ReplicatedStorage | ModuleScript | `GameConfig` |
| 2 | ServerScriptService | ModuleScript | `DataManager` |
| 3 | ServerScriptService | ModuleScript | `GarageBuilder` |
| 4 | ServerScriptService | **Script** | `GameServer` |
| 5 | StarterPlayer → StarterPlayerScripts | ModuleScript | `UIKit` |
| 6 | StarterPlayer → StarterPlayerScripts | ModuleScript | `BeatJudge` |
| 7 | StarterPlayer → StarterPlayerScripts | ModuleScript | `Escalation` |
| 8 | StarterPlayer → StarterPlayerScripts | ModuleScript | `HudUI` |
| 9 | StarterPlayer → StarterPlayerScripts | ModuleScript | `MenuUI` |
| 10 | StarterPlayer → StarterPlayerScripts | **LocalScript** | `DrumClient` |

> ⚠️ #4 is a regular **Script** and #10 is a **LocalScript**. Every other row is a **ModuleScript**.

Copy commands, one per script:

```bash
pbcopy < ~/Desktop/Claude/become-a-rockstar/src/ReplicatedStorage/GameConfig.luau
```
```bash
pbcopy < ~/Desktop/Claude/become-a-rockstar/src/ServerScriptService/DataManager.luau
```
```bash
pbcopy < ~/Desktop/Claude/become-a-rockstar/src/ServerScriptService/GarageBuilder.luau
```
```bash
pbcopy < ~/Desktop/Claude/become-a-rockstar/src/ServerScriptService/GameServer.luau
```
```bash
pbcopy < ~/Desktop/Claude/become-a-rockstar/src/StarterPlayerScripts/UIKit.luau
```
```bash
pbcopy < ~/Desktop/Claude/become-a-rockstar/src/StarterPlayerScripts/BeatJudge.luau
```
```bash
pbcopy < ~/Desktop/Claude/become-a-rockstar/src/StarterPlayerScripts/Escalation.luau
```
```bash
pbcopy < ~/Desktop/Claude/become-a-rockstar/src/StarterPlayerScripts/HudUI.luau
```
```bash
pbcopy < ~/Desktop/Claude/become-a-rockstar/src/StarterPlayerScripts/MenuUI.luau
```
```bash
pbcopy < ~/Desktop/Claude/become-a-rockstar/src/StarterPlayerScripts/DrumClient.luau
```

When you're done, Explorer should look like this:

```
ReplicatedStorage
  └ GameConfig
ServerScriptService
  ├ DataManager
  ├ GarageBuilder
  └ GameServer
StarterPlayer
  └ StarterPlayerScripts
      ├ UIKit
      ├ BeatJudge
      ├ Escalation
      ├ HudUI
      ├ MenuUI
      └ DrumClient
```

## Part 3: Play-test

Press **Play** (F5). Here's what should happen:

- [ ] You spawn sitting at a drum kit in a dim garage at night, with 3 friends watching.
- [ ] Your first song starts by itself: a 3-2-1 countdown, then "DRUM!"
- [ ] The pads pulse on every beat (a click plays, because there's no music yet).
- [ ] Hitting pads on the beat shows **PERFECT / GOOD / OK**, and your combo climbs.
  - Keyboard: **A** = hi-hat, **S** = snare, **SPACE** = kick, **D** = tom, **F** = crash. You can also click or tap the pads.
- [ ] **Combo 10:** neighbors appear in the driveway.
- [ ] **Combo 30:** the walls and roof blow away, a block party appears, and the spotlights turn on.
- [ ] **Combo 60:** fire and sparks shoot up, and the lights cycle colors. Hit CRASH to fire extra sparks.
- [ ] Stop drumming for a few beats and you see "LOST THE GROOVE!" as your combo resets.
- [ ] At the end of the song, the results screen shows your rank, score, accuracy, XP and Notes.
- [ ] **SET LIST** takes you to the menu. **Neon Drop** unlocks at Level 2.
- [ ] **KITS** opens the shop. The Neon Kit unlocks at Level 3 and costs 600 Notes.
- [ ] Stop, then press Play again. Your level and Notes should still be there.

To test on a phone or tablet screen: **Test tab → Device** dropdown → pick an iPhone or iPad.

## Part 4 (optional): Add real sounds

Right now every hit plays a placeholder click. To add real drums:

1. Open **View → Toolbox**, switch the category to **Audio**, and search for `snare`, `kick drum`, `hi hat`, `tom drum` and `crash cymbal`.
2. Right-click a sound you like and choose **Copy Asset ID**.
3. Open `GameConfig` and paste the number into `GameConfig.DrumSounds`, for example `Snare = 1234567890,`.

For music, search Audio for drum loops or beats, and look for a BPM in the name. Paste the ID into that song's `audioId` and set `bpm` to match the track. If the hits feel early or late, change `offset`: it's the number of seconds before the first beat in the audio.

## Troubleshooting

Check the **Output** window first. Errors show up in red.

| You see | Fix |
|---|---|
| `Using temporary data ... will NOT save` | Do Part 1 steps 2 and 3, then restart the test. |
| `Infinite yield possible on ... GameConfig` | Script #1 is missing, misnamed, or in the wrong place. |
| `Infinite yield possible on ... Remotes` | `GameServer` must be a **Script**, not a LocalScript or ModuleScript. |
| Nothing happens and the screen is empty | `DrumClient` must be a **LocalScript** inside StarterPlayerScripts. |
| `attempt to index nil` with a script name and line number | Copy the full error line and send it to Claude. |

---

**Phase 2 next:** more songs with difficulty tiers, more venues, the full gear shop (sticks and hit effects), rarity tiers, 1v1 duels with the DRUMMED stamp, daily missions, VIP pass, and the cinematic camera.
