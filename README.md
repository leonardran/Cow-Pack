# Cow Pack 🐄

A cow on your Mac's desktop. She wanders about on her own, lies down, sits, sleeps when the Mac
does, moos now and then, comes over when you call her, and eats the hay you drop for her.
Double-click her and she talks back, in English or Dutch, from her own lines — nothing leaves the
Mac to make her answer.

## Download

[![Download Cow Pack](https://img.shields.io/badge/Download-Cow%20Pack-brightgreen?style=for-the-badge)](https://github.com/leonardran/Cow-Pet/releases/latest/download/Cow-Pack.dmg)

[**Cow-Pack.dmg**](https://github.com/leonardran/Cow-Pet/releases/latest/download/Cow-Pack.dmg) —
macOS 14 or later, on Apple Silicon and Intel Macs. The link always gives the newest release.

1. Open the DMG and drag **Cow Pack** into **Applications**.
2. The app is signed ad hoc, not notarized, so macOS asks the first time: right-click (or
   Control-click) the app in Applications, choose **Open**, and **Open** again. From there on it
   opens normally. If macOS still holds it back, take the download flag off once with
   `xattr -dr com.apple.quarantine "/Applications/Cow Pack.app"` and open it again.
3. She appears on the desktop, with a 🐄 in the menu bar. She has no Dock icon: the menu bar is
   where she is, and where you quit her.

## What she does

- **Wanders** across the desktop on stepping legs, and rests where she likes: looking around,
  sitting down, or lying down to sleep.
- **Sleeps with the Mac**: when the Mac sleeps or the screen locks, she lies down too, and
  stretches when you are back.
- **Greets you**: a word that fits the hour when you come back to the Mac, but not every time
  the app starts.
- **Moos** every half minute or so, walking or standing about, made on the Mac: a real cow's moo
  or a funny one, as the settings choose, in her own voice, a deeper one, a calf's, and a very
  loud bass-boosted one if you ask for it.
- **Eats hay**: drop a bale from the menu, or with `/hay`, and she goes over to it, waits for it
  to settle, and eats it a mouthful at a time.
- **Plays**: drop a ball and she nips at it, a nudge at a time, hops after it and brings it
  back; a bucket of water can be picked up and carried about, the water leaning and slopping
  as it goes; a handful of grain is eaten twice as fast as hay.
- **Brings her calf**: if you ask for one, a smaller cow trots after her about the desktop,
  keeps a step behind her and moos higher, and lies down when her mother does.
- **Talks**: double-click her, or choose *Talk to Her…* (⌘T), and say something.

## Talking to her

Her window answers from her own lines, in English or Nederlands, with a little memory of what
you were doing before. Type a slash to see everything she can be told to do:

| Command | What happens |
| --- | --- |
| `/moo` | she moos |
| `/dance` | she dances |
| `/sit`, `/sleep`, `/stand` | she sits, lies down, or gets up again |
| `/hay` | a bale is dropped for her |
| `/grain` | a handful of grain, which she likes better than hay |
| `/ball` | a ball she noses back to where it fell |
| `/water` | a bucket she drinks from, a gulp at a time |
| `/come` | she trots over to the mouse |
| `/quiet`, `/loud` | her mooing off, or on again |
| `/hide`, `/show` | take her off the desktop, or bring her back |
| `/settings` | open her settings |
| `/time`, `/date` | what time or day it is |
| `/calc 12 * (3 + 4)` | work out a sum |
| `/note buy milk`, `/notes`, `/forget 2` | write a note, read them, cross one off |
| `/remind 10 min stretch` | a reminder that comes up in her bubble when it is due |
| `/help` | the same list |

## Settings

Her name (on a small tag above her, or at her collar, in a colour of its own), her size, which
model she wears — a cartoon cow or a realistic one — the language she answers in, and whether she
has a shadow, may talk, says her lines out loud, has her calf trotting after her, keeps off a
corner of the screen — which of the four you choose — starts where you left her, or walks after
the mouse. The language is not only for what she says: the settings page, the chat window, her
menu bar menu and every answer she gives are written in it too. The model section turns the model
on the spot and scales it beyond its exported size; the sound section has her moo — a real one or
a funny one — the extra voices and the loud one. *Settings…* (⌘,) is in her menu bar menu.

## Update

*Update Cow…* rebuilds this copy in its project folder — the folder it was built from is
written into the app — and starts it again. A copy downloaded from a release has no project
behind it, so that menu item says it cannot find one; download a new release instead.

## Building from source

With Xcode: open `Cow Pack 🐄.xcodeproj`, choose the **Cow Pack 🐄** scheme and Run. macOS 14
or later.

The command line tools alone are enough, without Xcode:

```sh
git clone https://github.com/leonardran/Cow-Pet.git
cd Cow-Pet
./build-app.sh
open "Cow Pack.app"
```

`./build-app.sh` builds `Cow Pack.app` beside the script and bumps its build number; a running
copy can rebuild itself from the same script. `COW_OUTPUT_PATH="…"` builds somewhere else, and
`COW_ARCHS="arm64 x86_64" ./build-app.sh` builds one app for both Macs.

## Releases

The [Release workflow](.github/workflows/release.yml) builds the app for both Macs, puts it in
`Cow-Pack.dmg` and publishes it on GitHub. A tag is the usual way:

```sh
git tag v1.0.0
git push origin v1.0.0
```

It can also be started by hand from the **Actions** tab, with the version to release, and it
creates the tag itself. A push to main publishes the first release, v1.0.0, once, if it is not
out yet, so the download link above works from the first push; after that it leaves main pushes
alone. The download link above always points at the newest release.

## What changed, and what was fixed

- [RELEASES.md](RELEASES.md) — every version that has gone out and what changed in it.
- [BUGS.md](BUGS.md) — every bug that has been found and fixed, with the build it went out in.

## Roadmap

What she could do next — a calf, a bell, a trough, a herd on a big screen, and more besides — is
in [ROADMAP.md](ROADMAP.md). A ticked box has gone out, with the build it went out in; an idea you
would like next is best said in an issue.

## Credits

The USDZ models in `Cow Pack 🐄/Resources/models` were downloaded by the project owner from
Sketchfab; see [CREDITS.md](CREDITS.md) for their licences. Her moo is synthesized on the Mac,
so the app needs no sound file.

Cow Pack © Léonard Rancourt, under the [MIT license](LICENSE).
