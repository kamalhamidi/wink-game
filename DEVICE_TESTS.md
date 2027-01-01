# Device tests (end of Phase 3)

ARKit face tracking does not run in the simulator, so none of this has been tested yet.
Use an iPhone with Face ID and a **Debug** build, which shows two lines of detector numbers under the eyes.

For each row, write **OK** or what went wrong. When something fails, a screenshot or screen recording that
includes the numbers is the most useful thing you can send. Recordings show your face, so share only what you
are comfortable sharing; copying the numbers as text works too.

Start with **Ode to Joy, Easy** unless a row says otherwise. Use "Calibrate my winks again" in the song menu
after changing glasses, light or distance.

## 1. Basics

| # | Do this | Expected | Result |
|---|---|---|---|
| 1.1 | Open a song for the first time | The camera question appears with the right text | |
| 1.2 | Refuse the camera, open a song | "The camera is off", with Settings and touch | |
| 1.3 | Allow the camera, open a song | Calibration starts; your face fills the circle reasonably well | |
| 1.4 | Raise your LEFT hand | It appears on the LEFT of the picture, like a mirror | |
| 1.5 | Follow the three steps | Calibration succeeds. Note `base`, `peak` and `swapped` | |
| 1.6 | Wink left, then right, in the game | The cartoon eye on the same side closes | |
| 1.7 | Look at `fps` (in the song, after the practice) | About 60. Note your iPhone model | |
| 1.8 | Follow the practice before your first song | Each tile waits in the slot until you wink the right eye | |

## 2. Calibration failures

| # | Do this | Expected | Result |
|---|---|---|---|
| 2.1 | Cover the camera | "I could not see your face" | |
| 2.2 | Never wink | "I missed your left wink" | |
| 2.3 | Wink left only | "I missed your right wink" | |
| 2.4 | Wink the same eye in both steps | "That was the same eye twice" | |
| 2.5 | Wink right first, then left | Accepted, but sides are reversed (expected: the app trusts you) | |

## 3. Winking

| # | Do this | Expected | Result |
|---|---|---|---|
| 3.1 | Play the whole song, winking on time | Finishes. Note accuracy, `extra`, `timing`, `correction` | |
| 3.2 | Play it again | `timing` is closer to 0 than in 3.1 | |
| 3.3 | Hold one wink for 2 seconds | Counts once | |
| 3.4 | Play on Fast | Two quick winks with the same eye count as two | |
| 3.5 | Someone who half-closes the other eye plays | Works after calibration | |
| 3.6 | Compare "a bit early" and "a bit late" with what you felt | They agree. Note if one shows almost always | |

## 4. False winks

Watch `extra` during the 3 seconds before the first tile, or with no tile near the line.

| # | Do this | Expected | Result |
|---|---|---|---|
| 4.1 | Blink normally 10 times | `extra` does not change. **Write down how many it adds** | |
| 4.2 | Blink slowly and heavily 10 times | Same. This is the detector's known weak spot | |
| 4.3 | Look down at the bottom of the screen and back, 5 times | No change | |
| 4.4 | Talk, smile, raise your eyebrows | No change | |
| 4.5 | Turn your head slightly left and right | No change | |

## 5. Conditions (calibrate again each time, then repeat 3.1 and 4.1)

| # | Condition | Accuracy | False winks from 10 blinks | Notes |
|---|---|---|---|---|
| 5.1 | No glasses, good light | | | |
| 5.2 | Glasses | | | |
| 5.3 | Sunglasses (may fail; note the message) | | | |
| 5.4 | Dim room | | | |
| 5.5 | Almost dark | | | |
| 5.6 | Bright window behind you | | | |
| 5.7 | 20 cm away | | | |
| 5.8 | 35 cm away | | | |
| 5.9 | 60 cm away | | | |
| 5.10 | Phone held low, looking down at it | | | |

## 6. Pausing

| # | Do this | Expected | Result |
|---|---|---|---|
| 6.1 | Look away for a moment (under 0.7 s) | Play continues | |
| 6.2 | Cover the camera for 2 s with a tile near the line | "I lost your face"; no life is lost | |
| 6.3 | Uncover it | Play resumes about a second later, with time to react | |
| 6.4 | Receive a call, or ask Siri something | The game pauses; "Keep playing" continues without losing a life | |
| 6.5 | Go to the Home Screen and back | Same | |
| 6.6 | Pause, then leave the song | The green camera dot goes away within a few seconds | |
| 6.7 | Pause, then "Keep playing" | "Get ready", and the next tile is at least a second away | |

## 7. Sound and feel

| # | Do this | Expected | Result |
|---|---|---|---|
| 7.1 | Turn the silent switch on | The piano still plays | |
| 7.2 | Listen to a full song | The notes feel immediate, the tick is soft, nothing crackles | |
| 7.3 | Hit and miss | Light tap on a hit, heavy tap on a mistake | |
| 7.4 | Play three songs in a row | Movement stays smooth; note if the phone gets hot | |
