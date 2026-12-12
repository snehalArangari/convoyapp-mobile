# Road test checklist (3-4 phones)

Goal: prove that location sharing and walkie-talkie work on real roads, with screens locked, through bad coverage,
for a whole ride. Tick each box; note the phone model and time for anything that fails.

## Before the ride (at home, 30 min)

- [ ] Backend reachable over the internet with HTTPS (not only home Wi-Fi), LiveKit reachable, SMS OTP working.
- [ ] Release APK built with the production config and installed on every phone (`app-arm64-v8a-release.apk`).
- [ ] Each rider: log in with their own number, set name / vehicle / colour.
- [ ] Each phone: Settings in the app -> **Permissions all green** (Location, all the time, GPS, notifications,
      microphone, Bluetooth, unrestricted battery).
- [ ] Each phone: **Battery saver help** steps for its brand done; ConvoyApp **locked in Recents**.
- [ ] Phone battery >= 80 %, mounts and chargers ready, Bluetooth headsets paired (if used).
- [ ] Owner creates the trip with a destination; others join with the code (also try a wrong code and the share sheet).

| Rider | Phone / Android version | Vehicle | Headset |
|---|---|---|---|
| 1 (owner) | | | |
| 2 | | | |
| 3 | | | |
| 4 | | | |

## Start (parked)

- [ ] Everyone opens **Resume trip**: map shows all riders within ~10 s, chip **Connected**.
- [ ] Notification "Sharing your location ..." visible on every phone.
- [ ] Push-to-talk: each rider holds the button and speaks; the others hear them and see the green ring on that rider.
- [ ] A quick tap (< 0.2 s) does NOT open the mic.
- [ ] Audio output switches between speaker / earpiece / Bluetooth.
- [ ] "Show everyone" and "Follow me" behave; tapping a rider in the list zooms to them.

## Moving

- [ ] Markers move smoothly; arrows point the right way; speeds in the list look right (compare with the vehicle).
- [ ] **Lock all screens for 10 minutes** while riding: positions keep updating on an unlocked phone (check
      "last seen" stays "just now").
- [ ] Voice with the screen locked: on Bluetooth headsets / earpiece the others still hear the group.
- [ ] One rider drops > 2 km behind for > 1 min: everyone gets "**X is ... km behind**" (vibration), and later
      "**X is back with the group**".
- [ ] One rider stops for > 5 min while the others move: "**X has stopped...**".
- [ ] Low battery alert when a phone drops below 15 % (or test with a phone already low).
- [ ] Through a tunnel / dead zone: chip turns **Reconnecting/Offline**, then **Connected** again within ~30 s of
      coverage returning; the rider's marker jumps to the new position (no stale trail replay).
- [ ] Incoming phone call while talking: the mic closes; voice resumes after the call.

## Owner actions

- [ ] Change destination from the map menu: everyone sees the new destination marker.
- [ ] Mute a rider from the backend / owner tools: their button shows **Muted by the trip owner**; unmute restores it.
- [ ] Remove a rider: that phone goes to Home with "You were removed from the trip", its notification disappears,
      and it no longer hears the group.

## End

- [ ] A rider leaves via the menu: they disappear from everyone's map; their sharing stops.
- [ ] Owner ends the trip: every phone returns to Home with "The trip has ended", notifications gone, the trip appears
      in **Past trips**.
- [ ] Battery used per phone over the ride: ____ % / hour (expect more with screen-on and voice).

## Report back

For each failure: what you did, what you expected, what happened, phone model, time, and whether the app was in the
foreground, background or locked. Screenshots help. With a phone on USB, `flutter logs` shows the app log.
