# Needle Drop

Hear a song, find the scene. Needle Drop identifies the song playing near you and shows every movie, TV episode, game and ad it's been used in, with a description of each scene. It can also find a song from a scene you only half remember.

- **Listen:** one tap. ShazamKit identifies the song through the microphone.
- **Where it's been used:** Claude searches the web (Tunefind, WhatSong, IMDb soundtrack pages and more) and lists each use with the season, episode, year and what happens on screen, plus the pages it found them on.
- **Remember:** describe a scene in your own words, vague or partly wrong, and get the most likely songs with 30-second previews.
- **History:** every lookup is saved on the phone, so reopening a result doesn't cost another search.

Song recognition is free. Scene search uses your own Claude API key (stored in the iPhone's Keychain), at roughly 4–10¢ per lookup.

## Building

There's no Mac needed. GitHub's cloud Macs build the app and TestFlight installs it:

- **Build & Test** runs on every push. It generates the Xcode project with XcodeGen, compiles the app and runs the unit tests on an iPhone simulator.
- **TestFlight** runs from the Actions tab. It signs a release with an App Store Connect API key and uploads it.

One-time setup: [Docs/SETUP.md](Docs/SETUP.md).

On a Mac: `brew install xcodegen && xcodegen generate && open NeedleDrop.xcodeproj`.

## Layout

```
App/            SwiftUI app: Models, Services (ShazamKit, Claude client, iTunes previews), Views
Tests/          Unit tests for parsing, the Claude client and the preview lookup
project.yml     XcodeGen definition (the .xcodeproj is generated, not committed)
scripts/ci/     Signing and build helpers used by the workflows
.github/        Build & Test and TestFlight workflows
```

## Limits

- Scene details come from web pages via Claude and can be wrong or incomplete. Every result links its sources.
- ShazamKit needs a real iPhone. The simulator can't listen.
