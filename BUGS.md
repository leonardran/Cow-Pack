# Bug fixes 🐄

Every fix that goes into Cow Pack is written down here, newest first, with the version it went
out in. If you find something wrong, this is also the place to check whether it has already been
fixed.

The build number in the menu bar — *Cow Pack 1.0 (build 46)* — tells you which of these you have.

## Not yet in a release

- **One corner, whatever you wanted kept clear.** "She keeps off one corner of the screen" was the
  same corner every time, so any other corner you would rather keep clear was never kept clear. The
  corner is yours to choose now — top left, top right, bottom left or bottom right, where the Dock
  is — and she keeps off the one you choose.

- **Two names at once.** Her old name tag was still drawn above her head when the new plate came
  in, so she wore two names: one above her head and one at her collar. The old tag is gone; the
  plate on the settings page is her only name now.
- **The name plate was in her face and in her chest.** Her ears reach 1.81 up in her own space,
  so the plate set 1.52 up was in her head, and the collar one, 0.42 out, was inside her chest.
  The tag above hangs at 1.95 now, and the collar tag at 0.95 in front of her chest.
- **The kept-off corner was the wrong corner.** It was the far side of the desktop, not the bottom
  right where the Dock is: the ground nearest the screen is her greatest z, not her smallest. She
  keeps off the Dock corner now, and she and her calf are stepped back out of it if their walk
  drifts in.
- **The size slider rebuilt her for every point of the drag.** Her model was read from its file
  again each time the thumb moved, so the drag stuttered. It is rebuilt once, when the slider is
  let go.
- **The settings page did not fit its window.** The page is 520 points tall and its window was
  400, so its bottom sections were behind a scroll. The window is 520 high now.
- **A pail dropped from the menu stayed in the hand**, and an empty one carried about vanished
  from it after forty seconds. Dropping it lets it go, and a pail in the hand no longer vanishes.
- **The ball was never taken away.** Once it had been brought home it was settled again on every
  frame, which reset its wait, so it lay on the desktop for good and she stood over it. It is
  settled once, so it rests and is taken away, and she walks on; it also rolls home to the very
  spot it fell on, rather than stopping just short for good.
- **Water nobody could see.** The pail was a solid cylinder, so the water it held was hidden behind
  the pail's own wall: a bucket that looked as though it had nothing in it, and a cow drinking from
  nothing. The pail is an open wall, with a bottom under it, and the water comes up to just under
  the rim, so it is seen inside — and it still leans as the pail is rushed about, and goes down as
  she drinks.

- **Half of her answers in English.** `/dance`, `/sit`, `/sleep`, `/hay`, `/ball`, `/come`, `/hide`
  and the rest of her commands answered in English whatever language she had been set to, and so did
  the two lines of her window when a command or a reminder went wrong, and the two alerts of
  *Update Cow…*. Every one of those is a line of her own now, kept together with the language
  beside it, and the tests check that no answer comes back the same in both languages. Her `/quit`
  line also put her in a Dock she has never had: it now says she is to be started up again.
- **A menu that offered to hide her again.** While she was off the desktop — after `/hide`, or a
  press on *Hide Cow* — her menu still said *Hide Cow*, so the one way back looked like it would
  hide her. The item reads what is on the desktop when the menu opens, so it says *Bring Cow Back*
  while she is away, in the language she answers in.
- **Treats dropped for nobody.** With her off the desktop, *Drop Grain*, *Drop a Ball* and *Put Down
  Water* did nothing at all, though *Drop Hay* brought her back for it. Every one of them brings
  her back now, so nothing is dropped for nobody.

- **A white ring round her ball.** The ball had a pale band round its middle, which looked like
  a hoop rather than a ball. It has only its own red skin now, and still turns as it rolls.
- **Water that floated above the pail.** The water was lifted to 0.82 of the pail's depth with a disc
  as deep again, so its top hung a handsbreadth over the rim. Its middle sits at half its depth now,
  so the water is seen inside the pail.
- **Water that stayed still as the pail was carried.** The pail could not be picked up at all, and its
  water never moved. It can be dragged about with the mouse now, and the water leans away from the
  way it is hurried and settles back when it is put down, slopping as she drinks from it.
- **A ball she stopped playing with.** Three nudges and she took it back, whether she was done or not.
  She plays for five to nine nudges now, hopping after it each time.

- **A name plate the size of a sign.** The plate was drawn in scene units from a 17 point font, and
  a scene unit is a hundred points, so the name came out seventeen units tall: a giant pale sign
  lying across the desktop, with a plate behind it three hundred points wide. The name is written at
  one point and scaled down to eleven points tall now, on a plate of fifty-five points: a small tag
  above her head or at her collar.

- **A bell rang with every step.** A brass bell on her collar rang once for each hoof that came
  down, four to a stride, over everything else on the desktop. It makes no sound at all now: her
  own moo is the only thing she says as she goes about, deeper and rounder than it was, and the
  bell on her collar only swings with her.

- **One shadow all day.** Her shadow was the same short, round patch morning, noon and evening,
  which made the light look like nothing in particular. It is long and thin now while the sun is low
  and short and round at noon, it falls off to the side away from the sun, and it still goes out
  while she is picked up.
- **A cow that never blinked.** Her eyes were always open, however long you watched her. She blinks
  now, every few seconds, and still closes her eyes when she is petted.
- **No name anywhere on her.** With two cows on a desktop, or a whole herd, there was nothing to tell
  them apart but their colour. Her name can go on a plate above her head, or at her collar, in cream,
  white, black or gold, or nowhere at all.

- **Nothing to play with.** There was hay and there was you, and nothing else on the desktop. A ball
  can be dropped for her (`/ball` or from her menu), which she walks after and noses along a push at a
  time until she has brought it back to where it fell, and a bucket of water (`/water`) that she drinks
  from a gulp at a time while the water in it goes down.
- **A ball you could not touch.** It was hers alone: a press on it went through to the app underneath,
  and the little hop it gave as it landed was over in a blink. It can be picked up with the mouse and
  put down wherever you like now, where it falls and bounces a few times, each lower than the last,
  before it lies still. It lies on the desktop too, rather than a little way into it.
- **No treat better than hay.** Every bale was the same to her. A handful of grain (`/grain`) is eaten
  twice as quick as hay, and she trots over to it however near it is.
- **She forgot the hand that petted her.** A click petted her and nothing came of it. Her next line of
  her own is about the hand now, and says the name she was given.

- **The bell made no sound.** A bell on her collar had been added but never rung: the view read
  a stride phase that the wanderer never gave it, so every hoof came down in silence. It has its own
  brass ring now, made in memory like her moo, quiet at a walk and brighter at a trot, and it goes
  quiet when her moo is turned off.
- **The setting for a corner and a spot did nothing.** "She keeps off one corner" and "She starts where
  you left her" were saved, but the view never passed them on: she knew nothing about either of them.
  Both are handed to her now, and she starts where she was left and keeps her corner clear.
- **A trot that gave up halfway.** Her trot was tied to the spot you called her to, so once the call ran
  out she dropped back into an amble with half the distance still to go, and hay was walked to at her
  amble however far away it was. Her pose follows the pace she is actually keeping now, and a bale a long
  way off is trotted over to.
- **A full-screen app put her on top of it.** She floated over every full-screen app, where she covered
  the one thing you had asked to see. Her panel no longer joins a full-screen app's desktop: she waits on
  the one she was on and comes back when it shrinks again.
- **A bale in her way was walked through.** Hay that landed in front of her was something she walked
  straight through, up to her shoulders in it. She steps over one in her way now, unless it is the bale she
  has come over to eat.
- **Nothing called her by name.** Typing her name in her window was a greeting like any other, so she stayed
  where she was. Her name anywhere in a sentence is a call now: she comes over, without `/come`.
- **She talked on past you.** She said what she had to say looking wherever her head happened to be. Her head
  comes round to the mouse first now, and stays with you while she talks.
- **Her menu was only in the menu bar.** Right-clicking her on the desktop did nothing at all. A
  right-click, or a control-click, on her now opens her own menu where she stands.
- **No mood of her own.** She was the same cow fed or late at night. She is pleased for a minute after a
  bale, sleepy from ten at night, and her walk, her ears and a line of her own follow which it is.
- **No birthday.** The day she first arrived on the desktop went by like any other. It now brings a bale,
  a moo and a line of her own, once a year and no more.

- **A bell rang with every step.** A brass bell had been hung on her collar and rang once for each
  hoof that came down — a bright, metallic ring over a quiet desktop, and not her voice at all. It is
  gone: her moo is the only sound she makes as she goes about.
- **The size slider's names wrapped.** Five quick stops — Klein, Kleiner, Normaal, Groot, Enorm —
  were squeezed across the row beside the slider, so every one of them broke in half and the
  percentage was pressed against the last. The names are in a menu beside the slider now, showing her
  height as a percentage on it, and the row stays on one line in either language.
- **A moo that rang like a bell.** Her moo was five sine partials at fixed, non-harmonic intervals
  that each died away on its own — the recipe for a bell, not for a voice. It is a voice now: a
  buzzing glottis driven through the resonances of a cow's throat and nose, with a pitch that
  opens, settles and falls away, and a breath of air over it. The settings choose between that real
  moo and a sillier one, which scoops down into a flat "uh" and climbs into a big "ooo".
- **She hardly ever mooed.** Her moo came once every half minute to a minute and a half, and only
  while she happened to be walking, so a whole evening could pass with a silent cow. She moos every
  ten to forty seconds now, walking or standing about, and her calf moos along with her.
- **Feet that stretched as she walked.** The rim of a hoof was weighted to her body while the
  middle of it followed the leg, so every step pulled the sole out of shape — on the front feet it
  grew to nearly twice its width and back again. A hoof is now one piece of horn: the whole sole
  moves with its leg, out to the rim, and only the leg above it blends into her body.
- **Soles that tipped.** The hoof turned with the shank as the leg folded, so a planted foot stood
  on its toe at the ends of its step — up to nineteen degrees off the ground. Her hooves are
  carried by an ankle now and kept level while she walks, and follow the leg again when she folds
  them under herself to sit or lie down.
- **Feet that skated.** Her stride was measured with a guess at how far a hoof really travels,
  which came out about a sixth too long: she covered more ground than her feet stepped over, so
  they slid forward under her. The stride is now measured from the leg's own bones, and a planted
  hoof sweeps back exactly the ground she covers.

## Build 50 — the whole interface in her language

- **The settings page and the chat window only spoke English**, whatever language she answered in.
  Now the language you choose for her is the language of the whole interface: the settings cards,
  their labels and their pickers, the chat window's title, its field and its Send button, the
  command list and what she says while you type, and the menu bar's own items and the line saying
  what she is doing. Only "As I write" leaves it to the Mac's own language, as before.

## Build 42 — the sit, the feet and the commands

- **Sitting like a dog.** `/sit` folded all four of her legs, which looked like a cow lying down.
  Now only her rear legs fold and her rump drops onto the desktop, with her front legs straight in
  front of her, the way a dog sits.
- **The sit that never showed.** Answering you stood her back up, so `/sit` was undone the moment
  she replied. A pose you ask for now survives her answer, and lasts until its time is up or you
  click or drag her.
- **Feet stretching out.** The part of her mesh that belonged to a leg was a circle drawn round the
  hoof, and it kept catching the belly between her legs: her underside ballooned and her feet were
  pulled out of shape with every step. Each foot is now found from its own sole, and the leg takes
  only its own column of mesh.
- **Hooves on the wrong spots.** On the realistic cow the front feet were placed back under her ribs
  because each one was the average of everything low in its quarter of the body. Fixed the same way.
- **The Macarena.** Her front legs reached almost a radian and stretched out of her body; they now
  lift just enough to read as arms and bend at the knee. She also turns her head towards you while
  she dances, instead of staring past you.
- **The sit and sleep being ignored** whenever the pointer was near her: a pose you ask for now
  takes priority over her sniffing at the mouse.
- **Commands that did nothing.** `/time`, `/date`, `/calc`, `/note`, `/notes`, `/forget`, `/remind`
  and `/reminders` were not recognised and all answered "I don't know /…".
- **A crash from `/calc`.** A sum with an unfinished bracket — `/calc (3 + 4` — threw an error Swift
  cannot catch and quit the app. Sums are now worked out by her own small parser, which simply says
  it is not a sum: no dividing by zero, no stray brackets, no absurdly long numbers.
- **Return sending twice** in her window: the field and the Send button both answered the same key.
- **"What am I looking at"** could lose the window title; the owning app is read properly now.
- **A model that fails to load** left her invisible; she falls back to the cartoon cow.
- **Command typing, lit up.** Typing a slash now shows what she has understood so far: the matching
  commands are listed, the one you have typed in full is marked, and she says what Return will do.

## Build 41 and before

- **No sound from `/moo`.** The recorded moo that shipped with her was a corrupt file macOS refuses
  to decode, so her real voice could never play. The file is gone and her moo is synthesized on the
  Mac: her own, a deeper one, a calf's, and a very loud bass-boosted one if you ask for it.
- **Silent for good** if the Mac had no audio output at the moment she first tried to moo; her voice
  is tried again every time.
- **`/moo` said "Muuuh!" even when nothing played.** It now only says so when the sound actually
  went out, and otherwise tells you her voice is being kept down.
- **The whole app could go quiet** when a wake or screen-lock message was missed and she thought the
  Mac was still asleep; a command now wakes her first.
- **Settings and the chat window** were the stock grey macOS form. They are cream cards on a wooden
  sign now, with barn-red headings and a hay-coloured send button.
- **Her commands did nothing while "Let her talk" was off.** A command you give on purpose always
  does what it says, and answers in her bubble.
