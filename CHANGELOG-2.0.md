# WanderDial 2.0 — Development changelog

## Foundation increment

- Preserved the existing Radio Browser search, country/category filters, grouped stream variants, player, favorites, recent history, custom stations, M3U/M3U8 import, sleep timer and background audio implementation.
- Reworked the shared palette toward a warm vintage-radio direction (walnut, parchment, brass and amber).
- Added a dedicated “For You / 为你推荐” tab.
- Added an on-device recommendation engine using only cached station metadata, favorites, recent listening, country and tag overlap. It does not call an AI chat service, transmit listening history, or require an account.
- Added a local directory snapshot (up to 1,500 grouped stations) and a fallback to that snapshot when a directory refresh fails, so previously cached station listings remain browseable offline.
- Bumped project marketing/build versions to 2.0.0 / 2 and updated the Radio Browser User-Agent.
- Added a unit test for local recommendation ranking.

## Known work remaining before release

- Finish the Japanese localization and replace the current two-language Boolean with a scalable language setting.
- Expand cache refresh and country metadata caching, add cache age/clear controls, and validate storage limits on device.
- Build the global map and the full analog radio tuning/player visual treatment.
- Review accessibility, VoiceOver labels, Dynamic Type, iPad layouts and all existing flows.
- Run XcodeGen, Xcode build, XCTest and real-device playback/background/offline tests on macOS with a valid signing setup.

This is an incremental source-code development snapshot, not a signed or device-verified IPA.
