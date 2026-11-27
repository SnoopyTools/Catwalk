# CatWalk

A little black cat that wanders around any app you inject it into.

- Walks to random spots, sits down, looks around, blinks, sways her tail
- Tap her and she jumps, eyes go wide, and she bolts off
- Touches anywhere else pass straight through to the app

## Build

Push to GitHub — the Actions workflow builds `CatWalk.dylib` and publishes it to **Releases** (newest build is marked Latest).
Or on a Mac: `sh build.sh`.

## Use

Add `CatWalk.dylib` to LiveContainer's tweaks (global, or the tweak folder for one app), then launch the app.
