# Decisions

Choices made where the specification left something open, and known limits.

## Known limit: fast, uneven blinks

`WinkDetector` is exactly the specified code, with `confirm` = 30 ms. In simulation:

- Both eyes closing within 10 ms of each other: no false winks, at any lid speed.
- One eye leading by whole samples, up to 33 ms, with lids that close within one sample: no false winks.
- Slower lids (30-60 ms to close) with one eye leading by 20-33 ms: **false winks happen**, often for players
  who half-close the other eye when winking. Their calibrated full wink is small, so a blink looks large.

So the Phase 1 check "a blink where one eye leads by 33 ms or less gives none" holds for the second case but not
the third. In the same simulation, `confirm` = 50-65 ms removes nearly all of them, except for players who close
the other eye about halfway. The value stays at 30 ms until the device tests show whether it matters in practice.

## Core

- Percentiles use the nearest rank: index `round((n - 1) * share)`.
- After a forced lane change, a repeated note stays in the lane its previous tile really used.
- Winks are reported after their onset, so a miss is declared 100 ms after the window closes. Winks are still
  judged by their onset; the hit window is not wider.
- A wink that arrives after a window closed first loses that tile, then is judged against the next one.
- "Exceeds 25 ms" means in either direction. The player is told only when the stored value really changes.
- After any pause the clock moves back, if needed, so that the next tile is at least 1 second away. A face-lost
  pause counts from the last moment the face was seen, so those 0.7 seconds cost nothing either.
- While the face is missing but not yet paused, no tile is declared missed.
- A lost round counts unplayed tiles in its accuracy.
- Party charts (changing tempo) and the smile rule are written with Party mode in Phase 5.

## Input

- `FaceInput` is `@MainActor`, because Swift 6 needs to know where it runs.
- Reading `samples` starts a new stream and ends the previous one: one screen listens at a time.
- Touch has its own delay correction, starting at 0 ms, because touches have no camera delay. The camera
  correction starts at 60 ms. Otherwise each mode would spoil the other's timing.
- In touch mode the latest touch wins, and a quick tap is held for 50 ms so the detector can confirm it.
- Calls, backgrounding and other interruptions wait for a tap on "Keep playing". Only a lost face resumes alone.
- Calibration starts when a face is first seen, and fails with `noFace` after 4 seconds without one.

## App

- Until Phase 4 and 5 add Home and Settings, the app opens on the song menu, all levels are open, and the menu
  holds the "Calibrate my winks again" and "Play with the camera" buttons. Settings will replace them.
- Corrections and calibration last until the app closes. Face data is never saved.
- Debug builds show detector numbers during camera play, for the device tests, and accept `-autoplay` for UI
  tests. Neither exists in Release builds.
- The home screen name is the `APP_BUNDLE_NAME` build setting; the name inside the app is `Constants.displayName`.
- The bundle identifier `com.winkkeys.game` is a placeholder. Change it if it is taken.
- SwiftUI previews of ARKit are not used. The camera screens are drawn by a test with scripted faces instead.

## Look

- The idea is that the piano is a face: the eyes sit above real piano keys, which make the grin. Songs are white
  keys in the menu, and the two lanes are the same keys seen up close.
- Only the specified palette is used. Lighter and darker shades are white or ink laid over those colors.
- Each lane has a slot around the hit line, so it is clear when a tile is in place. It warms up inside the hit
  window. The hit line itself stays at 68% of the play height.
- The mascot's pupils look at the lane of the next tile. Its lids still follow the player's eyes.
- Lives are small eyes that close. The ring around the camera shows how much of the song is done.
- The results show the melody as a picture, because that says where the mistakes were, not only how many.
- In calibration the mascot closes the eye the player should close.
- Motion is short and answers something the player did, apart from an occasional wink in the menu. Reduce Motion
  removes the winks, key movement, shakes and sparks.
- Text on the song keys stops growing at the xLarge size, so that titles never slip under the black keys.

## Additions to the brief

Asked for after Phase 3, before the device tests.

- **Early and late.** A "Good" hit says which way it was off, because "Good" alone does not say how to reach
  "Perfect". It uses the same corrected timing as the score.
- **Count-in.** 3, 2, 1 are the whole beats left before the first tile. The first tile stays at 3.2 seconds, so on
  Easy the 3 is already there when the song opens. The numbers sit in the message line, never over the tiles.
- **Pause button.** It takes the place of the X during play, so a stray touch pauses the song instead of ending it.
  Leaving is in the pause panel. After any pause the message says "Get ready".
- **Practice.** Before the first song, its first four tiles (two on each side in every song) stop on the hit line
  and wait for the right wink. Nothing can be lost, and a wink well before the slot only says "Too early". It uses
  the Easy speed, can be skipped, and is shown once for touch and once for winking, because they feel different.
- `SaveStore` therefore arrives early. It holds only those two "has practised" flags for now.
