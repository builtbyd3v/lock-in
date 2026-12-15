# Architecture

- A native SwiftUI app plus four small extensions. No server, no account, no third-party packages.
- iOS does the blocking. We only tell it which apps to shield and when.
- All data sits on the phone in one shared container (App Group).
- One rule decides everything: night lock beats an open session, and an open session beats the gate.
- The app applies that rule again each time any part of it wakes, so a missed timer gets repaired.

## Flow

```mermaid
flowchart TD
  U[Open TikTok or Instagram] --> S[iOS block screen]
  S -->|I'll do it| W[App: win screen, count +1]
  S -->|I still want it| R[App: Still want it?]
  R -->|Fine, I'll do it| W
  R -->|Unlock 15 min| O[Apps open, timer starts]
  O -->|15 min pass| M[Monitor extension shields again]
  M --> S
  F[Sleep Focus turns on] --> N[Night lock: one Close button]
  F2[Sleep Focus turns off] --> S
```

## Parts

| Part | Job | Apple API |
| --- | --- | --- |
| App | Setup, animated screens, push list | SwiftUI, FamilyControls |
| Shield look | Text and buttons on the block screen | ManagedSettingsUI |
| Shield buttons | Records the tap, opens the app | ManagedSettings |
| Monitor | Shields again after 15 minutes | DeviceActivity |
| Night filter | Turns night lock on and off, even if the app is force-quit | App Intents |

## Data (shared container)

| Field | Meaning |
| --- | --- |
| `selection` | The apps and websites you picked, as private tokens |
| `pushes` | Your editable list of push lines |
| `openUntil` | When the current 15 minutes end, or empty |
| `nightOn` | Whether Sleep Focus is on |
| `wins` | Count per day |
| `nextScreen` | Which screen the app shows when a shield button opens it |

There are no endpoints. Nothing leaves the phone.

## Stack picks

| Layer | Pick | Why | Runner-up |
| --- | --- | --- | --- |
| UI | SwiftUI | The extensions must be Swift anyway | Expo |
| Type | SF Pro, compressed black | Built into iOS, nothing to bundle | Archivo |
| Storage | Shared UserDefaults | Six small values | SwiftData |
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
3. Wins run on honesty.
