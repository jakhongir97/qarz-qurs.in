import Foundation

// A client-side mirror of the server's content filter, so the user sees a
// problem with what they typed before paying for a round trip.
//
// This is a courtesy, not a gate. `ScreenTextAction.php` runs inside the write
// path of every obligation and is the only authority on what may be stored;
// this file exists so a rejected note does not cost a network error the user has
// to decode. Handoff §13.8.2 is explicit about the consequence of getting it
// wrong: "A false positive here is worse than a miss: a missed slur is caught by
// the report queue, a rejected note is a user who cannot record real money."
// So nothing here refuses a submission — it annotates one.
//
// The matching rules are ported verbatim from
// `app/Domain/Moderation/Support/TextNormalizer.php` and
// `app/Domain/Moderation/Actions/ScreenTextAction.php` (wepay dev@892c3bc).
// They were rewritten server-side after an audit found the first version
// rejecting ordinary Uzbek, and every rule below is one of those repairs. Port
// the wordlist without the rules and you reintroduce the bug.

// MARK: - Normalisation

/// Folds user text onto the same canonical form the server folds it onto.
///
/// Everything here is TOKEN-ORIENTED, which is the whole design. A filter that
/// flattens the input into one string and searches it will eventually match
/// across a word boundary, and in Uzbek that happens immediately: `kishi`
/// ("person" — the unit an Uzbek bill is split by) followed by the productive
/// possessive `-si` spells an obscenity once the space is removed, so
/// `Taksi kishi boshiga` ("taxi, per person") reads as one.
enum ModerationTextNormalizer {
    /// Apostrophe variants are NOT separators.
    ///
    /// Uzbek Latin writes `oʻ` and `gʻ` with a turned comma. Splitting on it
    /// would tear `ko'toq` into `ko` + `toq` and make the term unmatchable, so
    /// every variant folds to one character and is then dropped inside the
    /// token. The cost is that a term distinguished *only* by that comma is
    /// unreachable — `o'lasan` ("you will die") collapses onto `olasan` ("you
    /// take"), one of the commonest verb forms in a debt app — which is why
    /// those threats live in `phrases` with their object attached instead.
    private static let apostrophes: Set<Character> = ["ʻ", "ʼ", "‘", "’", "`", "´", "'"]

    /// Latin letters carrying a diacritic, folded to their base letter, plus the
    /// Cyrillic folds. `ё` is a spelling variant of `е` and is how the strongest
    /// Russian obscenities are actually typed; the Uzbek Cyrillic letters that a
    /// Russian keyboard cannot produce fold onto their Russian neighbours so
    /// `қанжиқ` and a Russian-keyboard `канжик` reach the list as one string.
    private static let diacritics: [Character: Character] = [
        "à": "a", "á": "a", "â": "a", "ã": "a", "ä": "a", "å": "a", "ā": "a",
        "è": "e", "é": "e", "ê": "e", "ë": "e", "ē": "e",
        "ì": "i", "í": "i", "î": "i", "ï": "i", "ī": "i",
        "ò": "o", "ó": "o", "ô": "o", "õ": "o", "ö": "o", "ø": "o", "ō": "o",
        "ù": "u", "ú": "u", "û": "u", "ü": "u", "ū": "u",
        "ç": "c", "ć": "c", "č": "c",
        "ñ": "n", "ń": "n",
        "ş": "s", "š": "s", "ś": "s",
        "ğ": "g", "ý": "y", "ÿ": "y", "ž": "z", "ź": "z", "ż": "z",
        "ё": "е",
        "қ": "к", "ҳ": "х", "ў": "у", "ғ": "г", "ҷ": "ж", "ҙ": "з",
    ]

    /// Leet and homoglyph folds, mirroring `config/moderation.substitutions`.
    ///
    /// This map is exactly why digits must never reach it: it rewrites digits to
    /// letters to catch `s3x`, which turns the bare amount `3847` into a Russian
    /// obscenity. An app whose every record carries an amount cannot afford
    /// that, so purely numeric tokens are dropped before this runs.
    private static let substitutions: [Character: Character] = [
        "0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b",
        "@": "a", "$": "s", "!": "i", "|": "i", "+": "t",
        "а": "a", "в": "b", "е": "e", "к": "k", "м": "m", "н": "h",
        "о": "o", "р": "p", "с": "c", "т": "t", "у": "y", "х": "x",
        "ѕ": "s", "і": "i", "ј": "j",
    ]

    /// Splits text into normalised tokens, dropping the purely numeric ones.
    static func tokens(_ value: String) -> [String] {
        rawTokens(value).compactMap { raw in
            let normalized = normalizeToken(raw)
            return normalized.isEmpty ? nil : normalized
        }
    }

    /// The normalised tokens joined with no separator, plus the offset at which
    /// each token starts.
    ///
    /// The offsets are what make a substring search safe: a hit counts only if
    /// it begins where a word begins. Without them `grape here` contains
    /// `rapeher`.
    static func compactWithTokenStarts(_ value: String) -> (compact: String, starts: [Int]) {
        var compact = ""
        var starts: [Int] = []
        for token in tokens(value) {
            starts.append(compact.count)
            compact += token
        }
        return (compact, starts)
    }

    /// Same as `tokens`, joined. Used to fold wordlist entries, where offsets
    /// are irrelevant — both sides of every comparison go through this.
    static func compact(_ value: String) -> String {
        tokens(value).joined()
    }

    /// A second, more aggressive fold that collapses doubled letters too.
    ///
    /// `normalizeToken` only collapses runs of three or more so that `assess` is
    /// not rewritten into something new. That leaves `fuuck` and `ssuka`, a
    /// doubled letter being the cheapest evasion there is. This variant is only
    /// ever compared for an EXACT match, where an over-collapsed ordinary word
    /// (`coffee` → `cofe`) simply fails to match.
    static func collapseAll(_ token: String) -> String {
        collapseRuns(in: token, whenAtLeast: 2)
    }

    private static func rawTokens(_ value: String) -> [String] {
        var parts: [String] = []
        var current = ""
        for character in value {
            if apostrophes.contains(character) {
                // Apostrophes stay inside the token and are stripped later.
                current.append("'")
            } else if character.isLetter || character.isNumber {
                current.append(character)
            } else if !current.isEmpty {
                parts.append(current)
                current = ""
            }
        }
        if !current.isEmpty { parts.append(current) }
        return parts
    }

    private static func normalizeToken(_ raw: String) -> String {
        let stripped = raw.filter { $0 != "'" }
        guard !stripped.isEmpty else { return "" }

        // A token that is nothing but digits is an amount, a year or a phone
        // number. Substituting digits for letters would invent a word.
        if stripped.allSatisfy({ $0.isNumber }) { return "" }

        var folded = ""
        folded.reserveCapacity(stripped.count)
        for character in stripped.lowercased() {
            let afterDiacritics = diacritics[character] ?? character
            folded.append(substitutions[afterDiacritics] ?? afterDiacritics)
        }

        return collapseRuns(in: folded, whenAtLeast: 3)
    }

    /// `sssuuukkkaaa` → `suka`. A run of `threshold` or more identical
    /// characters collapses to one; a shorter run is left exactly as it was.
    ///
    /// The two thresholds are not interchangeable. At 3 (`normalizeToken`)
    /// `assess` survives intact, so the whole-word pass can still tell it from
    /// `ass`; at 2 (`collapseAll`) `fuuck` folds onto `fuck` but `coffee` folds
    /// onto `cofe`, which matches nothing — harmless precisely because that
    /// variant is only ever compared for equality.
    private static func collapseRuns(in value: String, whenAtLeast threshold: Int) -> String {
        var result = ""
        result.reserveCapacity(value.count)
        var runCharacter: Character?
        var runLength = 0

        func flushRun() {
            guard let runCharacter, runLength > 0 else { return }
            let emitted = runLength >= threshold ? 1 : runLength
            result.append(String(repeating: runCharacter, count: emitted))
        }

        for character in value {
            if character == runCharacter {
                runLength += 1
            } else {
                flushRun()
                runCharacter = character
                runLength = 1
            }
        }
        flushRun()

        return result
    }
}

// MARK: - Screening

/// The client half of the objectionable-content check.
///
/// Mirrors `ScreenTextAction.php`. EVERY MATCH IS ANCHORED TO A WORD BOUNDARY —
/// that constraint is the design, not an optimisation. An unanchored search over
/// folded text is a Scunthorpe generator, and in this app's languages it fires
/// on ordinary money notes rather than exotic edge cases: `therapist` contains
/// `rapist`, `padarim uchun pul` ("money for my father") contains `padar`, and
/// `Taksi kishi boshiga` contains an obscenity across the gap between two words.
enum ObjectionableTextScreening {
    /// Longest window of adjacent tokens joined when looking for separator
    /// evasion (`f u c k`, `f.u.c.k`, `f*ck`).
    private static let maxJoinWindow = 5

    /// Floor for the token-prefix pass. Short stems collide with ordinary words
    /// in at least one of the three languages, so they are dropped rather than
    /// trusted — they still match as whole words.
    private static let minStemLength = 5

    /// Whether the text would be refused. Advisory only: the caller shows a
    /// warning and still lets the user submit, because the server is the
    /// authority and a client false positive must never cost a real record.
    static func isObjectionable(_ text: String) -> Bool {
        firstMatch(in: text) != nil
    }

    /// The term that tripped the filter, or nil when the text is clean.
    ///
    /// Internal to the app and used by tests. It is never shown to the user and
    /// never sent anywhere: echoing the matched term back is both a slur
    /// amplifier and a probe oracle for mapping the list.
    static func firstMatch(in text: String) -> String? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }

        let tokens = ModerationTextNormalizer.tokens(text)
        guard !tokens.isEmpty else { return nil }

        return matchWholeTokens(tokens)
            ?? matchJoinedTokens(tokens)
            ?? matchStems(tokens)
            ?? matchPhrases(text)
    }

    /// 1. Whole-token match. `assess` does not equal `ass` and `Scunthorpe` does
    /// not equal `cunt`, so the Scunthorpe class cannot happen here at all.
    private static func matchWholeTokens(_ tokens: [String]) -> String? {
        for token in tokens {
            for form in tokenForms(token) where compiledWords.contains(form) {
                return form
            }
        }
        return nil
    }

    /// 2. Separator evasion. Adjacent tokens are joined and compared for an
    /// EXACT match — exact comparison is what keeps this safe, since two
    /// ordinary adjacent words almost never concatenate into a listed term,
    /// whereas a substring search over the same text matches constantly.
    private static func matchJoinedTokens(_ tokens: [String]) -> String? {
        for start in tokens.indices {
            var joined = ""
            for length in 0..<maxJoinWindow {
                let index = start + length
                guard index < tokens.count else { break }
                joined += tokens[index]
                // A single token was already tried in pass 1.
                guard length > 0 else { continue }
                if compiledWords.contains(joined)
                    || compiledWords.contains(ModerationTextNormalizer.collapseAll(joined)) {
                    return joined
                }
            }
        }
        return nil
    }

    /// 3. Inflection, as a TOKEN PREFIX. Russian and Uzbek are agglutinative, so
    /// `ебанутый` and `siktirgan` must match their stems. Requiring the stem to
    /// START the token is what keeps that from spilling across a word boundary:
    /// `siktirgan` starts with `siktir`, while `Taksi kishi` — the same letters
    /// straddling a gap — starts no token with it.
    private static func matchStems(_ tokens: [String]) -> String? {
        for stem in compiledStems where stem.count >= minStemLength {
            for token in tokens where token.hasPrefix(stem) {
                return stem
            }
        }
        return nil
    }

    /// 4. Multi-word phrases with no innocent reading. These genuinely need to
    /// span tokens, so they run against the joined text — but only match where a
    /// word begins. Without that anchor `grape here` matches `rapeher`.
    private static func matchPhrases(_ text: String) -> String? {
        guard !compiledPhrases.isEmpty else { return nil }

        let (compact, starts) = ModerationTextNormalizer.compactWithTokenStarts(text)
        guard !compact.isEmpty else { return nil }

        let characters = Array(compact)
        for needle in compiledPhrases {
            let needleCharacters = Array(needle)
            guard !needleCharacters.isEmpty else { continue }
            for offset in starts where offset + needleCharacters.count <= characters.count {
                if Array(characters[offset..<(offset + needleCharacters.count)]) == needleCharacters {
                    return needle
                }
            }
        }
        return nil
    }

    /// The token itself, a doubled-letter fold, and what remains after stripping
    /// an English plural.
    ///
    /// Only plurals are stripped. `-er` / `-ed` / `-ing` were tried server-side
    /// and had to go: they turn `cocker` (spaniel) and `dicker` (to haggle) into
    /// matches, which is the same false-positive class this filter exists to
    /// avoid.
    private static func tokenForms(_ token: String) -> [String] {
        var forms = [token]

        let collapsed = ModerationTextNormalizer.collapseAll(token)
        if collapsed != token { forms.append(collapsed) }

        for suffix in ["es", "s"] where token.hasSuffix(suffix) {
            let stem = String(token.dropLast(suffix.count))
            if stem.count >= 3 { forms.append(stem) }
        }

        return forms
    }

    // MARK: Compiled lists
    //
    // Folded through the same normaliser as incoming text, so both sides of
    // every comparison have been through identical folding. Note this is not
    // cosmetic: the substitution map transliterates Cyrillic homoglyphs, so
    // `сука` compiles to `cyka` — and typed text lands on `cyka` too.

    private static let compiledWords: Set<String> = Set(
        ModerationWordlist.terms.map(ModerationTextNormalizer.compact).filter { !$0.isEmpty }
    )

    private static let compiledStems: [String] = Array(
        Set(ModerationWordlist.stems.map(ModerationTextNormalizer.compact).filter { !$0.isEmpty })
    ).sorted()

    private static let compiledPhrases: [String] = Array(
        Set(ModerationWordlist.phrases.map(ModerationTextNormalizer.compact).filter { !$0.isEmpty })
    ).sorted()
}

// MARK: - The wordlist

/// A mirror of `config/moderation.php` (wepay dev@892c3bc).
///
/// The server list is authoritative and this copy will drift; that is
/// acceptable, because drift costs a round trip and never a wrong verdict — the
/// server re-screens everything. What must NOT drift is the shape of the lists:
/// an entry belongs in `terms` only if it has no innocent reading AS A WHOLE
/// WORD, in `stems` only if it is unambiguous as the START of a word, and
/// anything that needs to span a gap belongs in `phrases`.
///
/// The deliberate omissions are load-bearing and are commented where they sit.
enum ModerationWordlist {
    /// Matched as whole words after normalisation, so `assess` and `Scunthorpe`
    /// do not trip the `ass` / `cunt` entries.
    static let terms: [String] = englishTerms + russianTerms + russianLatinTerms + uzbekLatinTerms + uzbekCyrillicTerms

    private static let englishTerms = [
        "fuck", "fucker", "fucking", "motherfucker", "shit", "bullshit", "bitch",
        "bastard", "cunt", "dick", "cock", "pussy", "whore", "slut", "faggot",
        "nigger", "nigga", "retard", "rape", "rapist", "kys", "wanker", "twat",
        "asshole", "jackass", "douchebag", "porn", "porno", "pornhub",
        "sex", "sexy", "sexting",
        // Misspellings and near-homophones that survive normalisation.
        "fuk", "fukk", "phuck", "fck", "fuckyou", "stfu",
        // `nude` / `nudes` are deliberately absent: it is an ordinary cosmetics
        // shade, and this app is full of shop receipts.
    ]

    private static let russianTerms = [
        "хуй", "хуя", "хуе", "хует", "пизда", "пизде", "пизду", "пиздец",
        "ебать", "ебал", "ебут", "ебан", "заеб", "наеб", "выеб", "уеб",
        "блядь", "блять", "бляд", "сука", "суки", "мудак", "мудила",
        "гандон", "пидор", "пидорас", "педик", "шлюха", "шалава",
        "долбоеб", "дебил", "уебок", "ублюдок",
        "нахуй", "похуй", "охуе", "ебанут", "жопа",
        // Threats.
        "убью", "сдохни", "зарежу", "подохни", "сдохнешь",
        // `скотина` is deliberately absent — it is the ordinary Russian word for
        // livestock.
    ]

    private static let russianLatinTerms = [
        "suka", "suki", "sucka", "suchka", "blyat", "blyad",
        "pizda", "pizdec", "pizdets", "huy", "xuy", "xui", "huyi",
        "nahui", "nahuy", "pohui", "pohuy", "ohuel", "ohuet",
        "ebat", "yebat", "ebal", "yebal", "zaebal", "naebal", "ebanut",
        "mudak", "mudila", "gandon", "pidor", "pidoras", "pedik",
        "shluha", "shlyuha", "shalava", "dolboeb", "uebok", "ublyudok",
        "zhopa", "govno",
        // Deliberately absent: `blad` (a plural strip turns "blades" into it),
        // and `hui` / `eban` / `mraz` / `tvar` / `debil` (too short, or too
        // close to ordinary words in one of the three languages).
    ]

    private static let uzbekLatinTerms = [
        "jalab", "qanjiq", "kotoq", "qotoq",
        "sikaman", "sikay", "sikib", "sikkan", "sikish", "siktir",
        "ahmoq", "tentak", "nomard", "haromi", "itvachcha",
        "ablah", "muttaham", "fohisha",
        // `o'lasan` ("you will die") is dropped on purpose: the apostrophe is
        // invisible to the matcher, so the entry could only ever have matched
        // `olasan` — the everyday "you take / you collect", about the most
        // common verb form there is in a debt app. It blocked the ordinary
        // phrase and never caught the threat. `oldiraman` is out for the same
        // reason; it is also "I will have it cut", as in a haircut. The real
        // threats live in `phrases`, where the object pronoun disambiguates.
    ]

    private static let uzbekCyrillicTerms = [
        "жалаб", "қанжиқ", "қўтоқ", "кўтоқ", "сикаман", "сикиш", "сиктир",
        "аҳмоқ", "тентак", "номард", "ҳароми", "итвачча",
        "аблаҳ", "муттаҳам", "фоҳиша",
        "ўлдираман",
    ]

    /// Matched as a PREFIX OF A TOKEN, for the agglutinative languages.
    static let stems: [String] = [
        // Russian, Cyrillic. `ё` folds to `е` first, so the everyday `ёбаный`
        // spelling reaches `ебаны`.
        "ебанут", "ебаны", "ебнут", "ебать", "ебала", "пиздец", "пизда",
        "блядь", "блять", "мудак", "мудил",
        "пидорас", "долбоеб", "уебок", "ублюдок", "нахуй", "похуй",
        "шлюха", "шалава", "гандон", "заебал", "наебал", "сволоч",
        // Russian, Latin transliteration.
        "ebanut", "pizdec", "pizdets", "blyat", "blyad", "nahui", "nahuy",
        "pidoras", "dolboeb", "ublyudok", "shalava", "zaebal", "naebal",
        // Uzbek, Latin.
        "siktir", "sikaman", "sikish", "sikkan", "qanjiq", "kotoq", "qotoq",
        "itvachcha", "fohisha", "muttaham",
        // Uzbek, Cyrillic. `ў` is a distinct letter, so `ўлдираман` carries no
        // ambiguity — unlike its Latin spelling, where the turned comma in
        // `o'ldiraman` is invisible to the matcher and the remainder collides
        // with `oldiraman`, "I will have it cut".
        "сиктир", "сикиш", "сикаман", "қанжиқ", "қўтоқ", "кўтоқ", "итвачча",
        "фоҳиша", "муттаҳам", "ўлдираман",
    ]

    /// The only entries allowed to span a word boundary — and even they must
    /// START where a word starts, otherwise `grape here` matches `rapeher`.
    ///
    /// This is where an insult built out of ordinary words belongs. `onangni`
    /// ("your mother"), `padaringni` ("your father"), `harom` ("illicit") and
    /// `olasan` ("you take") are all perfectly normal Uzbek and are deliberately
    /// absent from `terms`; only the phrases they form are objectionable.
    static let phrases: [String] = [
        "childporn", "childpron", "cp4sale", "rapeher", "rapehim",
        "killyourself", "killurself",
        "onangnisik", "onasinisik", "onangniskay",
        "padaringnisik", "padaringniqo", "padarlaringni",
        "haromzoda", "haromxor",
        // Threats. Each needs its object, which is what separates
        // `seni o'ldiraman` ("I will kill you") from `soch oldiraman`
        // ("I will get a haircut").
        "убьютебя", "убьютвою", "сдохнибы",
        "senioldiraman", "seniuldiraman", "sizlarnioldiraman", "sizniuldiraman",
    ]
}
