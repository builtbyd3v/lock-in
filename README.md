<img src="docs/images/banner.svg" alt="LOCK-IN" width="100%">

**An iPhone app blocker that asks before it lets you scroll.**

Open TikTok and LOCK-IN gets there first. It tells you to do five push-ups, read one page, or go outside. If you still want to scroll, you can have 15 minutes. Then the gate comes back.

<img src="docs/images/screens.png" alt="Five LOCK-IN screens: the gate over Instagram, Still want it, Open with a countdown, Win number 2, and Good night" width="100%">

## How it works

1. **The gate.** Apps you pick open to one short push. You write the list.
2. **Your call.** "I'll do it" counts as a win for the day. "I still want it" asks once more, then offers 15 minutes.
3. **Night lock.** Turn on Sleep Focus and the 15 minute button is gone until you turn it off.

Full lockouts are easy to resent and easy to switch off. LOCK-IN leaves the door open and puts a better idea in front of it.

Everything stays on the phone: no account, no server, no analytics, no third-party packages. [Privacy policy](docs/privacy.md).

## One rule runs it

Night beats an open session. An open session beats the gate.

```swift
func phase(at now: Date = .now) -> Phase {
    if nightOn { return .night }
    if let openUntil, openUntil > now { return .open }
    return .gate
}
```

The app and its extensions all ask this one function, then make iOS match the answer. They do it every time any of them wakes, so a missed timer is repaired the next time something runs.

```mermaid
flowchart LR
  A[Open a picked app] --> G{Gate}
  G -->|I'll do it| W[Win +1]
  G -->|I still want it| Q[Still want it?]
  Q -->|Unlock| O[Open for 15 min]
  O -->|Time is up| G
  S[Sleep Focus] --> N[Night lock]
```

## What iOS made interesting

- **The app can be closed the whole time.** Four small extensions draw the gate, handle its buttons, end the 15 minutes, and follow Sleep Focus.
- **Focus filters need their own extension.** With the filter inside the app, iOS did not run it after a force-quit. Moved into an App Intents extension, it does.
- **Timers have a 15 minute floor.** iOS rejects shorter windows, so each one starts a minute in the past to stay clear of the limit.
- **Apple draws the gate, and mutes your colors.** Only about 10% of the background color gets through. LOCK-IN sends an out-of-range red that lands on the right one.

The [architecture notes](docs/architecture.md) cover the parts, the data, and the tradeoffs.

## Build it

You need a Mac with Xcode 27, an iPhone on iOS 26.5 or later, and a paid Apple Developer account. Screen Time access is not available to free accounts.

1. Open `LockIn.xcodeproj` and choose your team for every target.
2. Replace `com.builtbyd3v.lockin` with your own ID in the targets, `Config/LockIn.entitlements`, and `Shared/Shield.swift`.
3. Run it on your iPhone, allow Screen Time, and pick your apps.
4. For night lock, go to Settings, Focus, Sleep, Add Filter, LOCK-IN.

Run the tests for the rule with `swift test`. They need no iPhone.

## Good to know

LOCK-IN is a helper, not a jail. You can turn off its Screen Time access in Settings at any time, and wins run on honesty. It is a personal project and is not on the App Store.

## License

[MIT](LICENSE)
