//
//  CowStrings.swift
//  Cow Pack 🐄
//

import Foundation

/// Every word of her windows and her menu, in the languages she speaks. Her own lines are in
/// CowChatter; this is only the interface around them, so the settings page and the chat window read
/// in the language you have chosen for her.
enum CowStrings {

    /// One piece of interface text.
    enum Key {
        // The settings window.
        case settingsWindowTitle, settingsSubtitle, yourCow
        case cardAbout, nameLabel, namePlaceholder, sizeLabel, lookLabel, languageLabel
        case cardFarm, shadowLabel, calfLabel, talkLabel, voiceLabel
        case keepOffLabel, keepOffWhereLabel, rememberSpotLabel, followPointerLabel
        case cornerTopLeft, cornerTopRight, cornerBottomLeft, cornerBottomRight
        case namePlateLabel, plateAbove, plateCollar, plateOff, plateColourLabel
        case plateCream, plateWhite, plateBlack, plateGold
        case cardLooks, turnLabel, facingFront, quarterTurn, turnedRound, threeQuarters
        case herSizeLabel, half, smaller, asExported, bigger, twice, triple
        case cardMoo, mooNowAndThen, differentMoo, loudMoo, mooNote
        case mooStyleLabel
        case cardNote, aboutHer, copyright

        // The chat window.
        case chatWindowTitle, chatHeader, chatPlaceholder, send
        case thinkingNone, thinkingExact, thinkingPartial

        // The menu bar.
        case menuTalk, menuHay, menuGrain, menuBall, menuWater, menuHide, menuShow, menuSettings, menuUpdate, menuQuit
        case doingPrefix, doingWithName

        // The update, and what it says when it cannot go ahead.
        case updateFolderTitle, updateFolderDetail, updateStartFailed
    }

    /// The text of one key, in the language asked for.
    static func text(_ key: Key, dutch: Bool) -> String {
        dutch ? nl(key) : en(key)
    }

    /// The language a setting asks for, following the Mac when it is left automatic.
    static func isDutch(_ language: CowSettings.Language) -> Bool {
        language.isDutch ?? (Locale.current.language.languageCode?.identifier.hasPrefix("nl") ?? false)
    }

    // MARK: - The look she wears and the sizes, in both languages

    static func sizeTitle(_ size: CowSize, dutch: Bool) -> String {
        guard dutch else { return size.title }
        switch size.id {
        case "tiny": return "Klein"
        case "small": return "Kleiner"
        case "normal": return "Normaal"
        case "large": return "Groot"
        case "huge": return "Enorm"
        default: return size.title
        }
    }

    static func lookTitle(_ variant: CowVariant, dutch: Bool) -> String {
        guard dutch else { return variant.title }
        switch variant.id {
        case "cow": return "Tekenfilmkoe"
        case "realistic": return "Echte koe"
        default: return variant.title
        }
    }

    static func languageTitle(_ language: CowSettings.Language, dutch: Bool) -> String {
        guard dutch else { return language.title }
        switch language {
        case .automatic: return "Zoals ik schrijf"
        case .english: return "Engels"
        case .dutch: return "Nederlands"
        }
    }

    /// The two kinds of moo, in her language.
    static func mooStyleTitle(_ style: MooStyle, dutch: Bool) -> String {
        guard dutch else {
            switch style {
            case .realistic: return "A real moo"
            case .funny: return "A funny moo"
            }
        }
        switch style {
        case .realistic: return "Een echte loei"
        case .funny: return "Een grappige loei"
        }
    }

    /// What she is doing, said in the menu bar's line at the top.
    static func doing(_ phrase: String, dutch: Bool) -> String {
        guard dutch else { return phrase }
        switch phrase {
        case "asleep with the Mac": return "in slaap met de Mac"
        case "being carried": return "opgetild"
        case "eating hay": return "hooi aan het eten"
        case "saying something": return "iets aan het zeggen"
        case "being petted": return "aan het genieten van een aai"
        case "walking about": return "aan het wandelen"
        case "looking around": return "om zich heen aan het kijken"
        case "sitting down": return "aan het zitten"
        case "napping": return "aan het dutten"
        case "standing here": return "aan het staan"
        case "out of sight": return "uit het zicht"
        default: return phrase
        }
    }

    // MARK: - The words

    private static func en(_ key: Key) -> String {
        switch key {
        case .settingsWindowTitle: return "Cow Pack Settings"
        case .settingsSubtitle: return "Settings on the farm"
        case .yourCow: return "Your cow"
        case .cardAbout: return "About her"
        case .nameLabel: return "Name"
        case .namePlaceholder: return "Give her a name"
        case .sizeLabel: return "Size"
        case .lookLabel: return "Look"
        case .languageLabel: return "Language"
        case .cardFarm: return "Around the farm"
        case .shadowLabel: return "A shadow under her"
        case .calfLabel: return "A calf follows her about"
        case .talkLabel: return "She may talk to you"
        case .voiceLabel: return "She says her lines out loud"
        case .keepOffLabel: return "She keeps off one corner of the screen"
        case .keepOffWhereLabel: return "The corner she keeps off"
        case .cornerTopLeft: return "Top left"
        case .cornerTopRight: return "Top right"
        case .cornerBottomLeft: return "Bottom left"
        case .cornerBottomRight: return "Bottom right"
        case .rememberSpotLabel: return "She starts where you left her"
        case .followPointerLabel: return "She walks after the mouse"
        case .namePlateLabel: return "Her name is on a plate"
        case .plateAbove: return "Above her head"
        case .plateCollar: return "At her collar"
        case .plateOff: return "Nowhere"
        case .plateColourLabel: return "The plate's colour"
        case .plateCream: return "Cream"
        case .plateWhite: return "White"
        case .plateBlack: return "Black"
        case .plateGold: return "Gold"
        case .cardLooks: return "How she looks"
        case .turnLabel: return "Turn her"
        case .facingFront: return "Facing front"
        case .quarterTurn: return "A quarter turn"
        case .turnedRound: return "Turned round"
        case .threeQuarters: return "Three quarters"
        case .herSizeLabel: return "Her size"
        case .half: return "Half"
        case .smaller: return "Smaller"
        case .asExported: return "As exported"
        case .bigger: return "Bigger"
        case .twice: return "Twice"
        case .triple: return "Triple"
        case .cardMoo: return "Her moo"
        case .mooNowAndThen: return "Moo now and then"
        case .differentMoo: return "Sometimes a different moo"
        case .loudMoo: return "A loud, deep moo"
        case .mooNote: return "Her moo is made on the Mac, so there is no sound file to go missing."
        case .mooStyleLabel: return "Kind of moo"
        case .cardNote: return "A little about her"
        case .aboutHer:
            return "She wanders across the desktop on her own legs, and rests where she likes. "
                + "Clicks pass straight through everything except her."
        case .copyright: return "Cow Pack © Léonard Rancourt"

        case .chatWindowTitle: return "Talk to Her"
        case .chatHeader: return "Chat with her"
        case .chatPlaceholder: return "Say something to her, or type /help…"
        case .send: return "Send"
        case .thinkingNone: return "Not a command I know yet — keep typing, or /help"
        case .thinkingExact: return "Got it — press Return to %@"
        case .thinkingPartial: return "Thinking… %@ is the one"

        case .menuTalk: return "Talk to Her…"
        case .menuHay: return "Drop Hay"
        case .menuGrain: return "Drop Grain"
        case .menuBall: return "Drop a Ball"
        case .menuWater: return "Put Down Water"
        case .menuHide: return "Hide Cow"
        case .menuShow: return "Bring Cow Back"
        case .menuSettings: return "Settings…"
        case .menuUpdate: return "Update Cow…"
        case .menuQuit: return "Quit Cow Pack"
        case .doingPrefix: return "She is %@"
        case .doingWithName: return "%@ is %@"
        case .updateFolderTitle: return "Cow Pack can't find its project folder"
        case .updateFolderDetail:
            return "The folder holding build-app.sh has moved. Build again from there, "
                + "or start Cow Pack from a fresh copy."
        case .updateStartFailed: return "The update couldn't start"
        }
    }

    private static func nl(_ key: Key) -> String {
        switch key {
        case .settingsWindowTitle: return "Cow Pack-instellingen"
        case .settingsSubtitle: return "Instellingen op de boerderij"
        case .yourCow: return "Jouw koe"
        case .cardAbout: return "Over haar"
        case .nameLabel: return "Naam"
        case .namePlaceholder: return "Geef haar een naam"
        case .sizeLabel: return "Grootte"
        case .lookLabel: return "Uiterlijk"
        case .languageLabel: return "Taal"
        case .cardFarm: return "Op de boerderij"
        case .shadowLabel: return "Een schaduw onder haar"
        case .calfLabel: return "Er loopt een kalfje achter haar aan"
        case .talkLabel: return "Ze mag tegen je praten"
        case .voiceLabel: return "Ze zegt haar zinnen hardop"
        case .keepOffLabel: return "Ze blijft uit één hoek van het scherm"
        case .keepOffWhereLabel: return "De hoek die ze vrijlaat"
        case .cornerTopLeft: return "Linksboven"
        case .cornerTopRight: return "Rechtsboven"
        case .cornerBottomLeft: return "Linksonder"
        case .cornerBottomRight: return "Rechtsonder"
        case .rememberSpotLabel: return "Ze begint waar je haar achterliet"
        case .followPointerLabel: return "Ze loopt achter de muis aan"
        case .namePlateLabel: return "Haar naam staat op een plaatje"
        case .plateAbove: return "Boven haar hoofd"
        case .plateCollar: return "Bij haar halsband"
        case .plateOff: return "Nergens"
        case .plateColourLabel: return "De kleur van het plaatje"
        case .plateCream: return "Crème"
        case .plateWhite: return "Wit"
        case .plateBlack: return "Zwart"
        case .plateGold: return "Goud"
        case .cardLooks: return "Hoe ze eruitziet"
        case .turnLabel: return "Draai haar"
        case .facingFront: return "Recht naar voren"
        case .quarterTurn: return "Een kwartslag"
        case .turnedRound: return "Omgedraaid"
        case .threeQuarters: return "Driekwart"
        case .herSizeLabel: return "Haar grootte"
        case .half: return "Half"
        case .smaller: return "Kleiner"
        case .asExported: return "Zoals geëxporteerd"
        case .bigger: return "Groter"
        case .twice: return "Twee keer"
        case .triple: return "Drie keer"
        case .cardMoo: return "Haar geloei"
        case .mooNowAndThen: return "Af en toe loeien"
        case .differentMoo: return "Soms een ander geloei"
        case .loudMoo: return "Een luid, diep geloei"
        case .mooNote: return "Haar geloei wordt op de Mac gemaakt, dus er is geen geluidsbestand dat kwijt kan raken."
        case .mooStyleLabel: return "Soort geloei"
        case .cardNote: return "Een beetje over haar"
        case .aboutHer:
            return "Ze wandelt op haar eigen poten over je bureaublad, en rust waar ze wil. "
                + "Klikken gaan overal doorheen, behalve op haar."
        case .copyright: return "Cow Pack © Léonard Rancourt"

        case .chatWindowTitle: return "Praat met haar"
        case .chatHeader: return "Praat met haar"
        case .chatPlaceholder: return "Zeg iets tegen haar, of typ /help…"
        case .send: return "Stuur"
        case .thinkingNone: return "Die opdracht ken ik nog niet — typ verder, of /help"
        case .thinkingExact: return "Begrepen — druk op Return om %@"
        case .thinkingPartial: return "Even denken… %@ is de juiste"

        case .menuTalk: return "Praat met haar…"
        case .menuHay: return "Hooi neerleggen"
        case .menuGrain: return "Graan neerleggen"
        case .menuBall: return "Een bal neerleggen"
        case .menuWater: return "Water neerzetten"
        case .menuHide: return "Verstop de koe"
        case .menuShow: return "Haal de koe terug"
        case .menuSettings: return "Instellingen…"
        case .menuUpdate: return "Koe bijwerken…"
        case .menuQuit: return "Stop Cow Pack"
        case .doingPrefix: return "Ze is %@"
        case .doingWithName: return "%@ is %@"
        case .updateFolderTitle: return "Cow Pack vindt zijn projectmap niet"
        case .updateFolderDetail:
            return "De map met build-app.sh is verplaatst. Bouw daar opnieuw, "
                + "of start Cow Pack vanuit een nieuwe kopie."
        case .updateStartFailed: return "De update kon niet beginnen"
        }
    }
}
