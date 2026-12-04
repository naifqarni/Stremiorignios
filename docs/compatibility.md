# Compatibility

| | Status |
|---|---|
| iOS 18 | Developed and tested here, on an iPhone. |
| iOS and iPadOS 15 to 17 | Should work. |
| iPad | Made for it. I haven't tried it on a real iPad yet. |
| iPhone Duo | Supported from this build (iOS 27.1 SDK). See below. |

AirPlay and casting to a TV are new in this release. If you try them, tell me how it went. Settings > About > Share logs gives a short code to paste in an issue.

## iPhone Duo

The app is built with the iOS 27.1 SDK, so on the iPhone Duo it fills both screens edge to edge (an app built with an
older SDK runs letterboxed at an old iPhone's size there). What it does in each posture:

| Posture | What the app does |
|---|---|
| Folded (outer screen) | The phone's layout, its side margins clear of the system's rail and the camera; a shorter picture on Home |
| Open flat (inner screen) | The iPad's layout upright and sideways: the tab bar at the top and the sidebar; grids with as many columns each side of the fold, so folding it moves nothing |
| Half open as a book | Nothing on the fold: grids part at it, Home's words on the leading half, a title's page in two (the title on one half, its episodes and reviews on the other), sheets on the trailing half; the player: the film on the leading half, its controls on the other |
| Half open as a laptop | The player: the film on the upper half, its controls on the flat lower half; sheets on the lower half |

Folding or unfolding keeps what is open (the page, a sheet, a film playing). Split View and a second window for the
film work on the inner screen.

Tested on the iPhone Duo simulator (Xcode 27.1, each posture forced with `SB_POSTURE` and as the simulator reports it).
Not yet tested on a real iPhone Duo: if you have one, Settings > About > Share logs shows what it reported (`[duo]` lines).
