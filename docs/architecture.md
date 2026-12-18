# Architecture

- A native SwiftUI app plus five small extensions. No server, no account, no third-party packages.
- iOS does the blocking. We only tell it which apps to shield and when.
- To open the apps you do push-ups on camera: 10, then 15, then 25 each day. Then the daily cap closes the gate.
- Each verified set is either banked (+2 in your reward jar) or spent (15 minutes open).
- All data sits on the phone in one shared container (App Group). Video never leaves the camera loop.
- One rule decides everything: night lock and the high-risk window beat an open session, an open session beats the daily cap, the cap beats the gate.
- The app applies that rule again each time any part of it wakes, so a missed timer gets repaired.

## Flow

```mermaid
flowchart TD
  U[Open TikTok or Instagram] --> S[iOS block screen]
  S -->|Do push-ups| V[Vision push-up gate: 10, then 15, then 25]
  S -->|I still want it| R[App: resist screen]
  V --> F{Flip}
  F -->|Bank| B[+2 in the reward jar, win +1]
  F -->|Spend| O[Apps open 15 min, one daily unlock used]
  O -->|15 min pass| M[Monitor extension shields again]
  M --> S
  O -->|3rd unlock used| C[Daily cap: gate stays shut until tomorrow]
  H[High-risk window starts] --> HR[Shield on, open session ends]
  Z[Sleep Focus turns on] --> N[Night lock: one Close button]
  W[Widgets] -.reads.-> D[(Shared container)]
```

## Rep counting

- Camera frames go through Vision body pose into `PushUpCounter` (pure Foundation, tested).
- Two signals run side by side: elbow angle when the arms show, shoulder span when the wrists leave the frame.
- One rep state is shared by both signals, so losing the wrists at the bottom does not reset the rep.
- While the arms prove "up", the counter learns the up shoulder span. It never learns it from the bottom.
- A rep needs two steady frames (or 0.08 s) in each zone and 0.55 s since the last rep.

## Parts

| Part | Job | Apple API |
| --- | --- | --- |
| App | Setup, push-up gate, jar, settings | SwiftUI, FamilyControls |
| Push-up gate | Front camera, pose, rep counting | AVFoundation, Vision |
| Shield look | Text and buttons on the block screen | ManagedSettingsUI |
| Shield buttons | Records the tap, opens the app | ManagedSettings |
| Monitor | Shields again after 15 minutes and at the high-risk window edges | DeviceActivity |
| Night filter | Turns night lock on and off, even if the app is force-quit | App Intents |
| Widgets | Jar, streak and unlocks left on the Home and Lock Screen | WidgetKit |

## Data (shared container)

| Field | Meaning |
| --- | --- |
| `selection` | The apps and websites you picked, as private tokens |
| `openUntil` | When the current 15 minutes end, or empty |
| `nightOn` | Whether Sleep Focus is on |
| `wins-<day>` | Banked sets per day |
| `unlocks-<day>` | Unlocks spent per day. At 3 the daily cap shuts the gate |
| `jarProgress`, `rewardName`, `rewardTarget` | The reward jar |
| `totalPushUps`, `totalBanked`, `rewardsClaimed` | Lifetime stats |
| `nextScreen` | Which screen the app shows when a shield button opens it |
| High-risk window | Start and end minute, on or off |

There are no endpoints. Nothing leaves the phone.

## Stack picks

| Layer | Pick | Why | Runner-up |
| --- | --- | --- | --- |
| UI | SwiftUI | The extensions must be Swift anyway | Expo |
| Type | SF Pro, compressed black | Built into iOS, nothing to bundle | Archivo |
| Rep detection | Vision body pose on the front camera | Built in, runs on device, no model to ship | Core ML pose model |
| Counting | Elbow angle plus shoulder span, one shared state | Works with arms in view or phone on the floor | Elbow angle only |
| Storage | Shared UserDefaults | Small values, read by every extension and widget | SwiftData |
| Night trigger | Focus filter | Runs on both Focus on and off | Shortcuts automation |
| Project file | Plain Xcode project | No extra tool to install | XcodeGen |

## Checked on an iPhone (iOS 27.2.1)

1. The gate came back after a real 15 minutes with the app force-quit.
2. `openParentalControlsApp` opens the app from both block screen buttons.
3. Sleep Focus turns night lock on and off with the app force-quit. The filter needs its own extension: inside the app, iOS did not run it after a force-quit.
4. Sleep Focus also ends an open 15 minute session.

## Weak spots

1. Screen Time permission can be switched off in Settings. Accepted: this is a helper, not a jail.
2. iOS mixes only about 10% of our colour into the block screen. `ShieldLook` sends an out-of-range red to compensate, so an iOS update could change that shade.
3. Pose tracking is a heuristic. Bad light, a tilted phone, or a body half out of frame can miss or add a rep. Tests cover the logic, only a real iPhone covers the camera.
4. The shoulder-span fallback needs a few steady frames, or arms in view, to learn "up". Starting at the bottom never counts.
5. Wins and banked sets run on honesty past the camera check.
