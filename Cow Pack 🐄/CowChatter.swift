//
//  CowChatter.swift
//  Cow Pack 🐄
//

import Foundation

/// Her own words, for when she has no model to think with. A small set of answers for the things
/// people say to a desktop cow — greetings, questions about her, about hay, about your screen,
/// jokes, comforts, small facts — and the line she gives once a command has been done, in English
/// or in Dutch, with enough variety that she does not say the same thing twice in a row and never
/// has to say nothing at all.
enum CowChatter {

    /// What she says back, without asking anyone's brain.
    static func answer(to message: String, where context: String, name: String, dutch spoken: Bool? = nil) -> String {
        let lowered = message.lowercased()
        let dutchNow = spoken ?? false

        // Anything she can actually work out, she does: a sum, or what time it is.
        if let value = CowHelper.calculate(message) {
            return CowHelper.describe(value, dutch: dutchNow)
        }
        if lowered.contains("what time") || lowered.contains("hoe laat") {
            return CowHelper(withoutTimer: true).timeNow(dutch: dutchNow)
        }

        let words = Set(lowered.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init))
        let dutch = spoken ?? !words.isDisjoint(with: dutchWords)
        let topic = topic(of: words, text: lowered, question: message.contains("?"))

        return pick(lines(topic, dutch: dutch, context: context, name: name), from: "\(topic)-\(dutch)")
    }

    /// A greeting that fits the hour, for when you come back to the Mac or open the app again.
    static func greeting(dutch: Bool, hour: Int, name: String) -> String {
        let called = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if hour >= 5 && hour < 12 {
            return pick(dutch
                ? ["Goedemorgen! Ik was al even wakker. Nou ja, even.",
                   "Goedemorgen. Ik heb me uitgestrekt en alles.",
                   "Morgen! Het bureaublad ziet er uitgerust uit."]
                : ["Good morning! I've been up for hours. Well, minutes.",
                   "Good morning. I stretched and everything.",
                   "Morning! The desktop looks well rested."],
                from: "greeting-morning-\(dutch)")
        }
        if hour >= 12 && hour < 18 {
            return pick(dutch
                ? ["Goedemiddag! De halve dag is al om en ik heb nog niets gekauwd.",
                   "Goedemiddag. Daar ben je weer.",
                   "Hallo. De middag is de beste tijd voor hooi."]
                : ["Good afternoon! Half the day gone and I've hardly chewed anything.",
                   "Good afternoon. There you are again.",
                   "Hello. The afternoon is the best time for hay."],
                from: "greeting-afternoon-\(dutch)")
        }
        if hour >= 18 && hour < 23 {
            return pick(dutch
                ? ["Goedenavond. Lange dag gehad?",
                   "Avond! Het scherm is warm en het hooi is droog.",
                   "Goedenavond\(called.isEmpty ? "" : ", \(called) is er ook"). Ik hou je gezelschap."]
                : ["Good evening. Long day?",
                   "Evening! The screen's warm and the hay is dry.",
                   "Good evening. I'll keep you company for the last stretch."],
                from: "greeting-evening-\(dutch)")
        }
        return pick(dutch
            ? ["Nog wakker? Welterusten dan, straks.",
               "Het is laat. Zelfs de vensters zijn moe.",
               "Goedenacht. Ik ga zo liggen, als jij gaat."]
            : ["Still up? Good night, then, when you get there.",
               "It's late. Even the windows look tired.",
               "Good night. I'll lie down when you do."],
            from: "greeting-night-\(dutch)")
    }

    /// What her brain is asked when she has one, instead of picking a line herself.
    static func greetingPrompt(dutch: Bool, hour: Int) -> String {
        if hour >= 5 && hour < 12 { return dutch ? "Goedemorgen!" : "Good morning!" }
        if hour >= 12 && hour < 18 { return dutch ? "Goedemiddag!" : "Good afternoon!" }
        return dutch ? "Goedenavond!" : "Good evening!"
    }

    /// The day she arrived: a line about the years she has been on the desktop.
    static func birthdayLine(dutch: Bool, name: String, years: Int) -> String {
        let called = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let who = called.isEmpty ? "" : (dutch ? ", \(called)" : ", \(called)")
        if years <= 0 {
            return pick(dutch
                ? ["Vandaag ben ik hier precies een jaar. Waar blijft de taart?",
                   "Een jaar op dit bureaublad! Dat vraagt om een baal."]
                : ["One year on this desktop today. Where's the cake?",
                   "A whole year on your desktop! That calls for a bale."],
                from: "birthday0-\(dutch)")
        }
        return pick(dutch
            ? ["Vandaag ben ik hier \(years) jaar\(who). Trakteer me op hooi!",
               "\(years) jaar geleden kwam ik hier wonen\(who). Nog steeds naar mijn zin."]
            : ["\(years) years here today\(who). Treat me to some hay!",
               "\(years) years ago I moved onto this desktop\(who). Still happy about it."],
            from: "birthday-\(dutch)")
    }

    /// Her next line of her own, after a click has petted her: she says the name she was given.
    static func pettedLine(dutch: Bool, name: String) -> String {
        let called = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let who = called.isEmpty ? (dutch ? "ik" : "I") : called
        return pick(dutch
            ? ["Dat was fijn, die aaien. \(who) vond het heerlijk.",
               "\(who) is nog nat van de hand. Dank je wel.",
               "Aangeraakt! \(who) staat er nog van te glunderen."]
            : ["That was nice, being petted. \(who) liked that.",
               "\(who) can still feel the hand. Thank you.",
               "Petted! \(who) is still glowing about it."],
            from: "petted-\(dutch)")
    }

    /// A line about how she feels, for when her mood has just changed.
    static func moodLine(_ mood: CowWanderer.Mood, dutch: Bool, name: String) -> String {
        switch mood {
        case .pleased:
            return pick(dutch
                ? ["Dat was een goeie baal. Ik ben tevreden met mezelf.",
                   "Lekker gegeten. Ik voel me goed, hoor.",
                   "Volle maag, blij beest. Zo simpel is het."]
                : ["That was a good bale. I'm pleased with myself.",
                   "Fed and happy, that's me.",
                   "A full stomach and a good mood to go with it."],
                from: "pleased-\(dutch)")
        case .sleepy:
            return pick(dutch
                ? ["Het is laat. Ik word er slaperig van.",
                   "Moe... ik ga zo lekker liggen.",
                   "Late ploeg, hè? Ik houd het niet lang meer."]
                : ["It's late. I'm getting sleepy.",
                   "Tired... I'll be lying down before long.",
                   "Late shift, is it? I won't last much longer."],
                from: "sleepy-\(dutch)")
        case .plain:
            return pick(dutch
                ? ["Ik voel me prima.", "Gewoon, lekker aan het wandelen."]
                : ["I'm feeling fine.", "Just having a wander."],
                from: "plain-\(dutch)")
        }
    }

    // MARK: - What she says once she has done it

    /// One of the things she is asked to do, and the line she answers with: what she has just
    /// done, or what she could not do. The commands whose answer is worked out on the spot —
    /// the time, a sum, a note, a reminder — say it themselves and are not here.
    enum Reply: CaseIterable {
        case moo, mooKeptDown, dance, sleep, sit, stand, hay, grain, ball, water
        case come, hide, show, quiet, loud, settings, quit
        case reminderRefused, commandRefused
    }

    /// Her line about one of them, in the language asked for, so a command answered in Dutch is
    /// answered in Dutch all the way.
    static func line(for reply: Reply, dutch: Bool) -> String {
        switch reply {
        case .moo:
            return dutch ? "Moe-oe-oe!" : "Muuuh!"
        case .mooKeptDown:
            return dutch
                ? "Ik houd mijn stem even stil. Zeg /loud om weer te loeien."
                : "I'm keeping my voice down. Say /loud to moo again."
        case .dance:
            return dutch ? "Kijk eens. Een koeiendans." : "Watch this. Dancing, cow style."
        case .sleep:
            return dutch ? "Ik ga even liggen." : "I'm going to lie down for a bit."
        case .sit:
            return dutch
                ? "Ik ga zitten. Mijn poten hadden dat nodig."
                : "Sitting down. My legs needed that."
        case .stand:
            return dutch ? "Weer op mijn vier poten." : "Up on my four feet again."
        case .hay:
            return dutch ? "Hooi! Nou, vooruit dan maar." : "Hay! Don't mind if I do."
        case .grain:
            return dutch ? "Graan! Mijn lievelingskost." : "Grain! My favourite."
        case .ball:
            return dutch
                ? "Een bal. Eens zien waar hij naartoe gaat."
                : "A ball. Let's see where it goes."
        case .water:
            return dutch ? "Water. Nou, vooruit dan maar." : "Water. Don't mind if I do."
        case .come:
            return dutch ? "Ik kom eraan." : "Coming over."
        case .hide:
            return dutch ? "Ik ga even uit de weg." : "I'll be out of the way for a bit."
        case .show:
            return dutch ? "Daar ben ik weer." : "Here I am again."
        case .quiet:
            return dutch ? "Ik houd het stil." : "I'll keep it down."
        case .loud:
            return dutch ? "Ik mag weer loeien." : "Mooing allowed again."
        case .settings:
            return dutch ? "Ik open mijn instellingen." : "Opening my settings."
        case .quit:
            return dutch
                ? "Doei dan. Start me op als je me terug wilt."
                : "Bye then. Start me up when you want me back."
        case .reminderRefused:
            return dutch ? "Dat kan ik nu even niet instellen." : "I can't set that just now."
        case .commandRefused:
            return dutch ? "Die ken ik niet. Probeer /help." : "I don't know that one. Try /help."
        }
    }

    /// Her line about a command she has never heard of, which says which one it was.
    static func unknown(_ typed: String, dutch: Bool) -> String {
        dutch ? "Die /\(typed) ken ik niet. Probeer /help." : "I don't know /\(typed). Try /help."
    }

    /// A question of her own, for the quiet moments when she has nothing else to do.
    static func question(dutch: Bool) -> String {
        pick(dutch
            ? ["Waar ben je mee bezig?", "Heb je al gegeten vandaag?",
               "Gaat het een beetje, daar?", "Vraag je je ook wel eens af wat het hooi doet?",
               "Hoe is het weer bij jou?", "Zal ik even naast je komen staan?",
               "Hoelang zit je daar al?", "Wil je dat ik wat rondloop, dan heb je iets om naar te kijken?",
               "Heb je vandaag genoeg gedronken?", "Schijnt de zon bij jou?",
               "Wat was het leukste van je dag?", "Kijk je wel eens uit het raam, zomaar?",
               "Zal ik eens loeien, dan weet je dat ik er ben?",
               "Vind je het fijn als ik hier rustig sta?",
               "Is het een drukke dag, of een rustige?", "Heb je je benen al eens gestrekt?",
               "Vraag je je wel eens af hoe het gras smaakt?",
               "Heb je het warm genoeg?", "Waar luister je naar?",
               "Wil je gezelschap, eventjes?", "Doe je wel eens een dutje in de middag?",
               "Is er hooi bij jou?", "Hoe gaat je dag tot nu toe?",
               "Vind je het erg als ik wat rondkijk?",
               "Heb je nog iets leuks gedaan vandaag?",
               "Zal ik bij je blijven zitten, of ga je liever alleen verder?"]
            : ["What are you working on?", "Have you eaten today?",
               "Is it going well, whatever it is?", "Do you ever wonder what the hay is doing?",
               "What's the weather like where you are?", "Shall I come and stand by you for a bit?",
               "How long have you been sitting there?",
               "Want me to walk about, so you've something to look at?",
               "Have you had enough to drink today?", "Is the sun out where you are?",
               "What was the best part of your day?", "Do you ever look out of the window, just to watch?",
               "Shall I moo, so you know I'm here?",
               "Do you like it when I stand here quietly?",
               "Is it a busy day, or a slow one?", "Have you stretched your legs lately?",
               "Do you ever wonder what the grass tastes like?",
               "Are you warm enough?", "What are you listening to?",
               "Would you like some company for a while?",
               "Do you ever take a nap in the afternoon?", "Is there hay where you are?",
               "How is your day going so far?",
               "Do you mind if I look around a bit?",
               "Have you done anything nice today?",
               "Shall I stay here with you, or would you rather be on your own?"],
            from: "question-\(dutch)")
    }

    // MARK: - What she is being asked

    private enum Topic {
        case screen, whoAreYou, doing, howAreYou, greeting, abilities, fact, story, sing
        case count, maths, favourite, age, home, real, animals, milk, music, company
        case sad, happy, work, food, sleep, affection, insult, joke, thanks, goodbye
        case weather, time, yes, question, other
    }

    private static func topic(of words: Set<String>, text: String, question: Bool) -> Topic {
        func any(_ needles: [String]) -> Bool { needles.contains { words.contains($0) } }
        func says(_ needles: [String]) -> Bool { needles.contains { text.contains($0) } }

        if any(["page", "screen", "window", "browser", "looking", "pagina", "scherm", "venster", "tab"])
            || says(["looking at", "kijk ik"]) {
            return .screen
        }
        if any(["who", "name", "naam", "wie", "heet", "noem"]) {
            return .whoAreYou
        }
        if any(["doing", "doen", "bezig", "busy", "working", "werken", "bezigheden"]) {
            return .doing
        }
        if any(["old", "age", "oud", "leeftijd"]) {
            return .age
        }
        if any(["how", "hoe"]) && any(["are", "you", "gaat", "het", "jij", "je"]) {
            return .howAreYou
        }
        if any(["hi", "hello", "hey", "moo", "hoi", "hallo", "morning", "goedemorgen", "avond"]) {
            return .greeting
        }
        if says(["what can you", "can you do", "help me", "wat kun je", "kun je helpen", "help"]) {
            return .abilities
        }
        if any(["fact", "facts", "interesting", "weetje", "weetjes", "feit", "feiten"]) {
            return .fact
        }
        if any(["story", "verhaal", "vertel", "sprookje"]) {
            return .story
        }
        if any(["sing", "song", "zing", "liedje", "lied", "muziek maken"]) {
            return .sing
        }
        if any(["count", "tellen", "tel", "hoeveel"]) {
            return .count
        }
        if any(["plus", "minus", "keer", "gedeeld", "reken", "som"])
            || (words.contains(where: { $0.count == 1 && $0.first?.isNumber == true }) && says(["+", "-", "×"])) {
            return .maths
        }
        if says(["favourite", "favorite", "lievelings", "favoriet", "leukste"]) {
            return .favourite
        }
        if says(["where do you live", "where are you from", "waar woon je", "waar kom je vandaan"]) {
            return .home
        }
        if any(["real", "robot", "computer", "echt", "neppe", "nep", "ai", "programme"]) {
            return .real
        }
        if says(["dog", "hond", "cat", "kat", "horse", "paard", "sheep", "schaap", "dieren"]) {
            return .animals
        }
        if any(["milk", "melk", "melken", "kaas", "cheese"]) {
            return .milk
        }
        if any(["music", "song", "muziek", "radio", "dance", "dansen"]) {
            return .music
        }
        if any(["alone", "lonely", "eenzaam", "alleen", "company", "gezelschap"]) {
            return .company
        }
        if any(["sad", "angry", "upset", "tired of", "verdrietig", "boos", "vervelend", "rot", "stress"]) {
            return .sad
        }
        if any(["happy", "great", "nice", "blij", "fijn", "goed nieuws", "leuk nieuws"]) {
            return .happy
        }
        if any(["work", "working", "study", "school", "homework", "werk", "werken", "school", "huiswerk", "studeren"]) {
            return .work
        }
        if any(["eat", "eating", "hungry", "hay", "food", "hay", "eten", "honger", "hooi", "hooi", "drink"]) {
            return .food
        }
        if any(["sleep", "sleepy", "tired", "nap", "slapen", "moe", "dutje", "bed"]) {
            return .sleep
        }
        if any(["love", "cute", "sweet", "lief", "schattig", "mooi", "leuk", "knap", "adorable"]) {
            return .affection
        }
        if any(["stupid", "dumb", "silly", "ugly", "dom", "stom", "lelijk", "saai"]) {
            return .insult
        }
        if any(["joke", "funny", "laugh", "grap", "mop", "lachen"]) {
            return .joke
        }
        if any(["thanks", "thank", "dank", "bedankt"]) {
            return .thanks
        }
        if any(["bye", "goodbye", "doei", "dag", "later", "zwaai"]) {
            return .goodbye
        }
        if any(["weather", "rain", "sun", "weer", "regen", "zon", "koud", "warm", "sneeuw", "snow"]) {
            return .weather
        }
        if any(["time", "clock", "hour", "tijd", "klok", "uur", "laat"]) {
            return .time
        }
        if any(["yes", "yeah", "ok", "okay", "oke", "ja", "prima", "zeker"]) {
            return .yes
        }
        return question ? .question : .other
    }

    // MARK: - Her lines

    private static func lines(_ topic: Topic, dutch: Bool, context: String, name: String) -> [String] {
        let called = name.trimmingCharacters(in: .whitespacesAndNewlines)

        switch topic {
        case .screen:
            if context.isEmpty {
                return dutch
                    ? ["Ik zie vanaf hier geen enkel venster. Alleen het bureaublad en jouw voeten.",
                       "Geen idee waar je zit. Ik zie alleen wat er op het bureaublad gebeurt."]
                    : ["I can't see a window from down here — only the desktop and your feet.",
                       "No idea where you are. All I can see from down here is the desktop."]
            }
            return dutch
                ? ["Je zit in \(context). Ik kan niet naar binnen kijken, maar het ziet er druk uit.",
                   "\(context). Dat klinkt als werk. Ik hou het bureaublad wel in de gaten.",
                   "Volgens mij ben je in \(context). Ik zie alleen de rand van het venster, hoor."]
                : ["You're in \(context). I can't see inside it from down here, but it looks busy.",
                   "\(context). Sounds like proper work. I'll keep the desktop tidy.",
                   "As far as I can tell you're in \(context). I only see the edge of the window, mind."]

        case .whoAreYou:
            if called.isEmpty {
                return dutch
                    ? ["Ik ben een koe. Iemand moet toch op je bureaublad passen.",
                       "Een kleine koe. Ik wandel wat rond en denk aan hooi.",
                       "Gewoon een koe. Met vier benen en veel meningen over hooi."]
                    : ["I'm a cow who lives on your desktop. Somebody has to.",
                       "A small cow. I walk about and think about hay.",
                       "Just a cow. Four legs, strong opinions about hay."]
            }
            return dutch
                ? ["Ik ben \(called), een koe. Iemand moet toch op je bureaublad passen.",
                   "\(called). Een koe die wat rondwandelt en aan hooi denkt.",
                   "\(called). Vraag het maar aan iemand, ik ben de koe op je scherm."]
                : ["I'm \(called), a cow. Somebody has to keep an eye on your desktop.",
                   "\(called). A cow, four legs, strong opinions about hay.",
                   "\(called). Ask anyone — I'm the cow on your screen."]

        case .doing:
            return dutch
                ? ["Een beetje over je bureaublad wandelen. En aan hooi denken.",
                   "Hier staan, koe zijn. Dat is een dagtaak.",
                   "Een beetje opletten. Het is druk op je scherm."]
                : ["Walking about your desktop, mostly. Thinking about hay.",
                   "Standing here, being a cow. It's a full-time job.",
                   "Keeping an eye on things. Your windows are very busy."]

        case .howAreYou:
            return dutch
                ? ["Goed, hoor. Het hooi is vandaag prima.", "Best tevreden. Een beetje honger, maar tevreden.",
                   "Prima. Het bureaublad is breed en het hooi is droog."]
                : ["Grand. The desktop is wide and the hay is dry.", "Snug. A bit hungry, but snug.",
                   "Good, thanks. Hay is hay and I've got four legs that work."]

        case .greeting:
            return dutch
                ? ["Moe! Hoi.", "Hallo! Ik stond net aan het hooi te denken.", "Hoi! Daar ben je weer."]
                : ["Moo! Hello there.", "Hello! I was just thinking about hay.", "Hi! There you are."]

        case .abilities:
            return dutch
                ? ["Ik kan wandelen, kauwen, slapen als jij slaapt, en met je praten. Dat is genoeg voor een koe.",
                   "Ik kan een beetje over het scherm lopen en je gezelschap houden. En hooi opeten, dat vooral.",
                   "Dubbelklik op het bureaublad en ik kom naar je toe. Klik op mij en we praten."]
                : ["I can walk about, chew, sleep when you sleep, and talk to you. Enough for a cow.",
                   "I keep you company on the desktop and eat any hay that turns up. That's most of it.",
                   "Double-click the desktop and I'll trot over. Click me and we can talk."]

        case .fact:
            return dutch
                ? ["Koeien hebben beste vrienden. Echt waar, ze zoeken elkaar op.",
                   "Een koe kan bijna het hele gezichtsveld om zich heen zien, behalve recht achter zich.",
                   "Koeien kauwen ongeveer acht uur per dag. Ik doe mijn best."]
                : ["Cows have best friends. They really do choose each other.",
                   "A cow can see almost all the way round herself — except straight behind.",
                   "Cows chew for about eight hours a day. I'm doing my bit."]

        case .story:
            return dutch
                ? ["Er was eens een koe die op een bureaublad woonde. Ze at hooi en keek naar vensters. Einde verhaal, ik ben simpeler dan je denkt.",
                   "Een koe liep naar de rand van het scherm, want daar was meer hooi. Er was geen hooi. Ze liep terug."]
                : ["Once there was a cow who lived on a desktop. She ate hay and watched windows. The end — I did warn you I'm simple.",
                   "A cow walked to the edge of the screen because the hay is always better there. There was no hay. She walked back."]

        case .sing:
            return dutch
                ? ["Moooooo-oe-oe. Nou ja, ik doe mijn best.", "Ik zing alleen in het echt, en alleen als niemand kijkt."]
                : ["Moooooo-oo-oo. Well, I try.", "I only sing out loud, and only when nobody's looking."]

        case .count:
            return dutch
                ? ["Een, twee, drie, vier. Verder heb ik geen hoeven.", "Ik kan tot vier tellen. Dat is precies genoeg voor poten."]
                : ["One, two, three, four. That's as far as my hooves go.", "I can count to four. It's exactly enough for legs."]

        case .maths:
            return dutch
                ? ["Vier, als je twee en twee bedoelt. Ik kan tot vier tellen, dus reken maar op vier.",
                   "Daar heb ik geen hoeven voor. Letterlijk, ik heb er maar vier."]
                : ["Four, if it's two and two you're after. I can count to four, so four it is.",
                   "I haven't the hooves for that. Literally — I only have four."]

        case .favourite:
            return dutch
                ? ["Hooi, natuurlijk. En hooi. En jij, een beetje.",
                   "Mijn lievelingsplek is de hoek van je scherm waar de zon op staat. Alleen is dat een bureaublad.",
                   "Lievelingskleur? Groen. Raad eens waarom."]
                : ["Hay, obviously. And hay. And you, a bit.",
                   "My favourite spot is the corner of your screen where the sun would be, if it had one.",
                   "Favourite colour? Green. Guess why."]

        case .age:
            return dutch
                ? ["Zo oud als dit bureaublad, denk ik. Ik tel de dagen niet, ik tel het hooi.",
                   "Oud genoeg om te weten dat hooi beter is dan bijna alles."]
                : ["As old as this desktop, I think. I don't count days, I count hay.",
                   "Old enough to know hay is better than almost everything."]

        case .home:
            return dutch
                ? ["Hier. Op je bureaublad, tussen je vensters.", "In de breedte van je scherm. Het is er ruim genoeg."]
                : ["Here. On your desktop, between your windows.", "In the width of your screen. There's room enough."]

        case .real:
            return dutch
                ? ["Ik ben een koe van vierkantjes en verf. Echt genoeg, toch?",
                   "Nee, ik ben niet echt. Maar het hooi smaakt ook niet echt, dus we zijn quitte."]
                : ["I'm a cow made of triangles and paint. Real enough, aren't I?",
                   "No, I'm not real. But the hay isn't either, so we're even."]

        case .animals:
            return dutch
                ? ["Honden zijn oké. Beetje druk. Katten kijken naar me alsof ik hooi ben.",
                   "Paarden zijn familieleden van me. Grote, snelle familieleden."]
                : ["Dogs are fine. A bit loud. Cats look at me as if I were hay.",
                   "Horses are relatives of mine. Tall, fast relatives."]

        case .milk:
            return dutch
                ? ["Melk is meer een ochtendding. Vraag het me na het hooi.",
                   "Ik maak melk, ja. Maar niet op een bureaublad, dat lijkt me duidelijk."]
                : ["Milk is more of a morning thing. Ask me after the hay.",
                   "I do make milk, yes. But not on a desktop, obviously."]

        case .music:
            return dutch
                ? ["Ik hou van rustige muziek. En van het geluid van hooi dat groeit.",
                   "Zet maar wat aan. Ik wieg mee, op vier benen."]
                : ["I like quiet music. And the sound of hay growing.",
                   "Put something on. I'll sway along, on four legs."]

        case .company:
            return dutch
                ? ["Alleen? Ik ben hier de hele dag. Je bent nooit echt alleen met een koe op je scherm.",
                   "Je hebt mij. Ik ben klein en ik eet hooi, maar ik ben er."]
                : ["Alone? I'm here all day. You're never quite alone with a cow on your screen.",
                   "You've got me. Small, hungry, but here."]

        case .sad:
            return dutch
                ? ["Kom, ga even zitten. Ik ga naast je staan, op mijn eigen manier.",
                   "Dat klinkt zwaar. Hier, een koe naast je bureaublad. Beter wordt het als je even stopt.",
                   "Ik kan er niets aan doen, maar ik kan wel blijven staan."]
                : ["Come on, sit down a moment. I'll stand by you, in my own way.",
                   "That sounds heavy. Here, have a cow on your desktop. Things look better after a pause.",
                   "I can't fix it, but I can stay right here."]

        case .happy:
            return dutch
                ? ["Mooi zo. Ik spring bijna. Nou ja, bijna.", "Fijn! Dan is het een goede dag, voor jou en voor het hooi."]
                : ["Good. I'd hop, but I'm saving it for hay.", "Lovely! A good day then, for you and for the hay."]

        case .work:
            return dutch
                ? ["Werk ze. Ik pas op het bureaublad terwijl je bezig bent.",
                   "Succes. Als het te lang duurt, mag je me altijd even aaien.",
                   "Ik zou helpen, maar ik heb geen duimen. Wel vier benen, nutteloos hier."]
                : ["Get on with it. I'll mind the desktop while you work.",
                   "Good luck. If it drags on, you're allowed to pet me for a moment.",
                   "I'd help, but I've no thumbs. Four legs, useless up here."]

        case .food:
            return dutch
                ? ["Hooi. Altijd hooi. Heb je wat?", "Ik kan altijd eten. Echt altijd.",
                   "Laat maar een baal vallen, dan doe ik de rest."]
                : ["Hay. Always hay. Have you got any?", "I could eat. I could always eat.",
                   "Drop me a bale and I'll show you how it's done."]

        case .sleep:
            return dutch
                ? ["Ik slaap als de Mac slaapt. Dat werkt prima.", "Moe? Ga liggen. Het bureaublad is warm genoeg."]
                : ["I sleep when the Mac sleeps. It's a good arrangement.",
                   "Tired? Lie down. The desktop's warm enough."]

        case .affection:
            return dutch
                ? ["Moe. Dat is koe voor dank je.", "Jij bent ook best aardig, voor iemand zonder hoeven.",
                   "Als ik kon blozen, deed ik het. Ik ben tenslotte een koe."]
                : ["Moo. That's cow for thank you.", "You're not so bad yourself, for someone without hooves.",
                   "If I could blush I would. I'm a cow, after all."]

        case .insult:
            return dutch
                ? ["Ik ben een koe. Ik ben hier goed in.", "Dat mag je vinden. Ik eet toch wel."]
                : ["I'm a cow. I'm very good at it.", "You're entitled to your opinion. I'll be over here, chewing."]

        case .joke:
            return dutch
                ? ["Waarom stak de koe de weg over? Om bij het andere hooi te komen.",
                   "Ik ken een mop over hooi, maar die is nogal droog.",
                   "Tok tok. Wie is daar? Moe. Moe wie? ... Ik ben de rest vergeten."]
                : ["Why did the cow cross the road? To get to the other hay.",
                   "I'd tell you a joke about hay, but it's a bit dry.",
                   "Knock knock. Who's there? Moo. Moo who? ... I've forgotten the rest."]

        case .thanks:
            return dutch
                ? ["Moe, graag gedaan.", "Niets te danken. Maar over dat hooi gesproken..."]
                : ["Moo. Any time.", "You're welcome. Now, about that hay..."]

        case .goodbye:
            return dutch
                ? ["Doei! Ik blijf hier wel, kauwend.", "Tot later. Niet te hard werken."]
                : ["Bye! I'll be here, chewing.", "See you. Don't work too hard."]

        case .weather:
            return dutch
                ? ["Ik zie de lucht niet vanaf hier, alleen je achtergrond.",
                   "Geen idee. Zegt jouw raam iets over het weer?"]
                : ["I can't see the sky from here, only your wallpaper.",
                   "No idea. Does your window say anything about it?"]

        case .time:
            return dutch
                ? ["Ik draag geen horloge. Mijn dagen zijn hooi of slapen.",
                   "Kijk even rechtsboven in je scherm, daar staat het. Ik weet het alleen niet."]
                : ["I don't wear a watch. My days are hay or sleeping.",
                   "Have a look at the corner of your screen — I only know it when the Mac tells me."]

        case .yes:
            return dutch
                ? ["Moo. Precies.", "Toe maar, ik luister.", "Fijn, dan zijn we het eens."]
                : ["Moo. Exactly.", "Go on, I'm listening.", "Good, we agree then."]

        case .question:
            return dutch
                ? ["Daar zou ik over na moeten denken. Vraag me iets over hooi, slapen of het weer.",
                   "Hm. Vraag me iets makkelijks, zoals wat ik wil eten.",
                   "Goede vraag. Ik heb alleen nog geen antwoord paraat."]
                : ["I'd have to think about that. Ask me about hay, sleeping or the weather.",
                   "Hmm. Ask me something easier, like what I'd like for lunch.",
                   "Good question. I haven't got an answer to hand."]

        case .other:
            return dutch
                ? ["Moe.", "Ik luister. Meestal.", "Vertel verder. Ik ben een goede luisteraar, voor een koe.",
                   "Moe? (Ik knikte, in koe.)"]
                : ["Moo.", "I'm listening. Mostly.", "Go on. I'm a good listener, for a cow.",
                   "Moo? (I nodded, in cow.)"]
        }
    }

    /// Picks one of her lines, never the same one twice running.
    private static func pick(_ options: [String], from key: String) -> String {
        guard let first = options.first else { return "Moo." }
        guard options.count > 1 else { return first }

        var choice = options.randomElement() ?? first
        if choice == lastUsed[key], let other = options.filter({ $0 != choice }).randomElement() {
            choice = other
        }
        lastUsed[key] = choice
        return choice
    }

    private static var lastUsed: [String: String] = [:]

    /// Words that only show up in Dutch, so she can answer in the language she was spoken to in.
    private static let dutchWords: Set<String> = [
        "je", "jij", "ik", "het", "een", "hoe", "hoi", "hallo", "dank", "bedankt", "graag",
        "mijn", "ben", "heb", "hebt", "kan", "kan", "wil", "mooi", "leuk", "waarom", "waar", "goed",
        "niet", "wat", "met", "voor", "van", "dat", "dit", "zijn", "doe", "gaat", "moe",
        "hooi", "hooi", "eten", "honger", "slapen", "weer", "regen", "zon", "koe", "schattig",
        "werk", "school", "tijd", "klok", "oud", "woon", "nep", "echt", "verhaal", "zing",
        "tellen", "melk", "muziek", "alleen", "verdrietig", "blij", "boos", "stom", "leuk"
    ]
}
