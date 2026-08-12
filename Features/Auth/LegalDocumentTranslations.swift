import Foundation

/// Bundled Uzbek and Russian renderings of the server's legal documents.
///
/// **Why they live in the app.** The documents are defined in the backend's
/// `config/legal.php` in English only — one `title`, one `summary`, one `body`,
/// with no locale variants for `X-Locale` to select. The consequence was a
/// sign-up screen that had already switched to Uzbek asking the user to tick
/// four bullet points, a public offer and a data-processing consent in a
/// language they may not read. Terms nobody can read are not consent, and this
/// is the first screen in the app.
///
/// **Pinned to the exact text they were made from.** A translation is offered
/// only when the server's `content_hash` equals the hash it was written
/// against. Edit a comma in `config/legal.php` and the hash changes, the lookup
/// misses, and the screen falls back to the server's English with the
/// "English only" notice. A legal text can therefore never be shown in a
/// translation of some earlier draft of itself — which is why this pins on the
/// content hash rather than on `version`, a value that can stay put while the
/// words move.
///
/// **The English text stays the original.** Nothing here touches `code`,
/// `version` or `contentHash`, so `acceptedRequest` still records acceptance of
/// the English document byte-for-byte; `LegalDocumentDisplay` is a rendering,
/// carries `isTranslation`, and the screen says so. When the backend grows real
/// per-locale documents this table stops matching on its own and can be deleted
/// in the same commit that ships them.
///
/// The Uzbek follows the app's own orthography: `oʻ`/`gʻ` with U+02BB, the
/// tutuq belgisi with U+02BC, as in `Resources/uz.lproj/Localizable.strings`.
enum LegalDocumentTranslations {
    /// One document in one language. Mirrors the four fields the server sends
    /// and the screens render; anything absent falls back to the original.
    struct Translation {
        let title: String
        let summary: [String]
        let acceptanceText: String
        let body: String
    }

    /// Keyed by `content_hash`, then by `Language.lprojName`, so uz-Cyrl folds to
    /// the Uzbek rendering like every other surface.
    ///
    /// The one entry is `qarz_qurs_terms` version `2026-08-05` as production
    /// serves it today (verified against `GET /api/legal/required` on
    /// https://qarz-qurs.uz, 2026-08-12).
    private static let table: [String: [String: Translation]] = [
        "21a6948d15016594b3ce74d49faeb08a9118b46821201f415466a8d7f63051a6": [
            "uz": uzbekTerms,
            "ru": russianTerms
        ],
        // The offline fallback (`BundledLegalTerms.unavailableContentHash`) is
        // the same document transcribed into the app for the moment the fetch
        // fails, so it earns the same translations — otherwise the one screen
        // shown to a user with no signal would be the only English one left.
        BundledLegalTerms.unavailableContentHash: [
            "uz": uzbekTerms,
            "ru": russianTerms
        ]
    ]

    static func translation(forContentHash contentHash: String, language: LocalizationManager.Language) -> Translation? {
        table[contentHash]?[language.lprojName]
    }

    // MARK: - qarz_qurs_terms 2026-08-05

    private static let uzbekTerms = Translation(
        title: "Qarz-Qurs ommaviy ofertasi va shaxsiy maʼlumotlarga rozilik",
        summary: [
            "Men Qarz-Qurs ommaviy ofertasi va ilova shartlariga roziman.",
            "Men Qarz-Qurs nomaqbul kontent va haqoratli foydalanuvchilarga nisbatan mutlaqo murosasiz ekanini, qoidabuzarlik uchun hisobim toʻxtatilishi yoki bekor qilinishi mumkinligini qabul qilaman.",
            "Men Qarz-Qurs shaxsimni tasdiqlash va xizmat xavfsizligini taʼminlash uchun shaxsiy maʼlumotlarim, identifikatsiya maʼlumotlarim, suratlarim va tiriklik maʼlumotlarimni qayta ishlashiga roziman.",
            "Men tasdiqlangan maʼlumotlardan hisobga kirish, oʻtkazmalar, toʻlov tasdiqlari, qarzlar, xarajatlar, qarz soʻrovlari, qoʻllab-quvvatlash, firibgarlikning oldini olish va qonunchilikka rioya qilish uchun foydalanilishi mumkinligiga roziman."
        ],
        acceptanceText: "Davom ettirish orqali men Qarz-Qurs ommaviy ofertasi, nomaqbul kontentga nisbatan murosasizlik qoidalari va shaxsiy maʼlumotlarga rozilik bilan tanishganimni hamda ularga rozi ekanimni tasdiqlayman.",
        body: """
        # Qarz-Qurs ommaviy ofertasi va shaxsiy maʼlumotlarga rozilik

        Davom ettirish orqali foydalanuvchi ushbu ommaviy oferta va rozilik bilan tanishganini hamda ularga rozi ekanini tasdiqlaydi.

        ## Nomaqbul kontent va haqoratli xatti-harakatlar

        Qarz-Qurs nomaqbul kontentga va haqoratli foydalanuvchilarga nisbatan mutlaqo murosasizdir.

        Foydalanuvchi haqoratli, uyatsiz, nafrat uygʻotuvchi, tahdid soluvchi, taʼqib qiluvchi, tuhmat qiluvchi, jinsiy ochiq yoki zoʻravonlik hamda kamsitishni targʻib qiluvchi hech qanday kontentni joylashtirmaslikka, uzatmaslikka yoki koʻrsatmaslikka, shuningdek ushbu ilova orqali boshqa foydalanuvchini taʼqib qilmaslikka, unga tahdid qilmaslikka va uni haqorat qilmaslikka rozi boʻladi — bunga majburiyat nomlari, izohlar, guruh nomlari va oʻzining profil nomi ham kiradi.

        Har qanday foydalanuvchi kontent ustidan shikoyat qilishi va boshqa foydalanuvchini bloklashi mumkin. Shikoyat qilingan kontent koʻrib chiqiladi va ushbu shartlarni buzgan boʻlsa, 24 soat ichida olib tashlanadi, unga javobgar hisob esa toʻxtatiladi yoki bekor qilinadi. Qarz-Qurs ushbu boʻlim buzilgan taqdirda kontentni olib tashlashi hamda hisoblarni oldindan ogohlantirmasdan, oʻz ixtiyoriga koʻra bekor qilishi mumkin.

        Boshqa foydalanuvchini bloklash uning yozgan kontentini yashiradi va ikki hisob oʻrtasida yangi yozuvlar yaratilishiga yoʻl qoʻymaydi. Bu mavjud moliyaviy yozuvlarni oʻchirmaydi va oʻzgartirmaydi: summalar, sanalar va balanslar saqlanib qoladi, chunki ular ikkala tomon tayanadigan dalildir.

        ## Shaxsiy maʼlumotlar

        Qarz-Qurs xizmatni taqdim etish, shaxsni tasdiqlash, hisoblarni himoya qilish, qarzlar, xarajatlar, qarz soʻrovlari, naqd toʻlov tasdiqlari, kelgusi oʻtkazmalar, firibgarlikning oldini olish, qoʻllab-quvvatlash va qonuniy talablarga rioya qilish uchun foydalanuvchining shaxsiy maʼlumotlarini qayta ishlashi mumkin.

        Shaxsiy maʼlumotlarga telefon raqami, ism-sharif, tugʻilgan sana, jinsi, JShShIR yoki shunga oʻxshash identifikatsiya raqami, shaxsni tasdiqlovchi hujjat maʼlumotlari, identifikatsiya provayderlari qaytargan profil maʼlumotlari, qurilma va sessiya metamaʼlumotlari, ilovadagi faoliyat, toʻlov/qarz/xarajat yozuvlari hamda qoʻllab-quvvatlash xizmati bilan yozishmalar kirishi mumkin.

        Shaxsni tasdiqlash uchun Qarz-Qurs MyID kabi uchinchi tomon identifikatsiya provayderlaridan foydalanishi mumkin. Foydalanuvchi suratlar, yuz va tiriklik tekshiruvlari, biometrik tasdiqlash natijalari, solishtirish koʻrsatkichlari hamda tegishli tasdiqlash metamaʼlumotlari shaxsni tasdiqlash va muhim amallarga ruxsat berish uchun toʻplanishi, qayta ishlanishi, qabul qilinishi, saqlanishi va ishlatilishi mumkinligiga rozi boʻladi.

        Qarz-Qurs tasdiqlangan shaxs maʼlumotlari va tiriklik natijalaridan hisob yaratish, hisobni tiklash, oʻtkazma va toʻlovlarni tasdiqlash, xavfsizlik tekshiruvlari, nizolarni koʻrib chiqish, firibgarlikka qarshi nazorat hamda muvofiqlik tekshiruvlari uchun foydalanishi mumkin.

        Foydalanuvchi oʻz maʼlumotlari haqida axborot soʻrashi, notoʻgʻri maʼlumotlarni tuzatishni talab qilishi va qonun hamda hal qilinmagan moliyaviy majburiyatlar imkon bergan doirada hisobini oʻchirishni soʻrashi mumkin. Qarz-Qurs audit, moliyaviy tarix, nizolarni hal qilish, firibgarlikning oldini olish yoki qonuniy talablar uchun zarur boʻlgan yozuvlarni saqlab qolishi mumkin.

        Qarz-Qurs ushbu shartlarni yangilashi mumkin. Agar yangi majburiy versiya eʼlon qilinsa, foydalanuvchi himoyalangan ilova imkoniyatlaridan foydalanishni davom ettirishdan oldin yangi versiyani qabul qilishi shart.
        """
    )

    private static let russianTerms = Translation(
        title: "Публичная оферта Qarz-Qurs и согласие на обработку персональных данных",
        summary: [
            "Я соглашаюсь с публичной офертой Qarz-Qurs и условиями приложения.",
            "Я соглашаюсь с тем, что Qarz-Qurs полностью нетерпим к недопустимому контенту и оскорбительным пользователям и что моя учётная запись может быть приостановлена или закрыта за нарушение.",
            "Я соглашаюсь с тем, что Qarz-Qurs может обрабатывать мои персональные данные, данные личности, фотографии и данные проверки живости для подтверждения личности и обеспечения безопасности сервиса.",
            "Я соглашаюсь с тем, что подтверждённая информация может использоваться для доступа к учётной записи, переводов, подтверждений платежей, долгов, расходов, запросов на заём, поддержки, предотвращения мошенничества и соблюдения требований законодательства."
        ],
        acceptanceText: "Продолжая, я подтверждаю, что ознакомился с публичной офертой Qarz-Qurs, правилами нулевой терпимости к недопустимому контенту и согласием на обработку персональных данных и принимаю их.",
        body: """
        # Публичная оферта Qarz-Qurs и согласие на обработку персональных данных

        Продолжая, пользователь подтверждает, что ознакомился с настоящей публичной офертой и согласием и принимает их.

        ## Недопустимый контент и оскорбительное поведение

        Qarz-Qurs придерживается политики полной нетерпимости к недопустимому контенту и к оскорбительным пользователям.

        Пользователь обязуется не размещать, не передавать и не отображать любой контент, который является оскорбительным, непристойным, разжигающим ненависть, угрожающим, преследующим, клеветническим, сексуально откровенным либо пропагандирующим насилие или дискриминацию, а также не преследовать, не запугивать и не оскорблять других пользователей через это приложение — в том числе в названиях обязательств, примечаниях, названиях групп и в собственном отображаемом имени.

        Любой пользователь может пожаловаться на контент и заблокировать другого пользователя. Контент, на который поступила жалоба, рассматривается и, если он нарушает настоящие условия, удаляется в течение 24 часов, а ответственная за него учётная запись приостанавливается или закрывается. Qarz-Qurs вправе удалять контент и закрывать учётные записи за нарушение настоящего раздела без предварительного уведомления и по собственному усмотрению.

        Блокировка другого пользователя скрывает написанный им контент и не позволяет создавать новые записи между двумя учётными записями. Она не удаляет и не изменяет существующие финансовые записи: суммы, даты и балансы сохраняются, поскольку именно они служат доказательством для обеих сторон.

        ## Персональные данные

        Qarz-Qurs вправе обрабатывать персональные данные пользователя для оказания услуги, подтверждения личности, защиты учётных записей, поддержки долгов, расходов, запросов на заём, подтверждений наличных платежей, будущих переводов, предотвращения мошенничества, поддержки и соблюдения требований законодательства.

        Персональные данные могут включать номер телефона, полное имя, дату рождения, пол, ПИНФЛ или аналогичный идентификационный номер, данные документа, удостоверяющего личность, данные профиля, возвращаемые поставщиками идентификации, метаданные устройства и сессии, активность в приложении, записи о платежах, долгах и расходах, а также переписку со службой поддержки.

        Для подтверждения личности Qarz-Qurs может использовать сторонних поставщиков идентификации, таких как MyID. Пользователь соглашается, что фотографии, проверки лица и живости, результаты биометрической проверки, оценки сравнения и связанные метаданные проверки могут собираться, обрабатываться, получаться, храниться и использоваться для подтверждения личности и авторизации значимых действий.

        Qarz-Qurs может использовать подтверждённые данные личности и результаты проверки живости для создания учётной записи, её восстановления, подтверждения переводов и платежей, проверок безопасности, разрешения споров, противодействия мошенничеству и проверок соответствия.

        Пользователь вправе запросить информацию о своих данных, потребовать исправления неточных данных и запросить удаление учётной записи в пределах, допускаемых законом и неурегулированными финансовыми обязательствами. Qarz-Qurs может сохранять записи, необходимые для аудита, финансовой истории, разрешения споров, предотвращения мошенничества или соблюдения законодательства.

        Qarz-Qurs может обновлять настоящие условия. При публикации новой обязательной версии пользователь должен принять её, прежде чем продолжить пользоваться защищёнными функциями приложения.
        """
    )
}

/// What a legal-document screen renders, after the bundled translations have
/// had their say.
///
/// Deliberately a separate type from `LegalDocument`: acceptance is recorded
/// from the document (`acceptedRequest` — the English `code`, `version` and
/// `contentHash`), while only this is ever shown. Nothing that reads a
/// `LegalDocumentDisplay` can accidentally post a translation back to the
/// server as the text that was agreed to.
struct LegalDocumentDisplay {
    let title: String
    let summary: [String]?
    let acceptanceText: String?
    let renderableBody: AttributedString?
    /// True when the words on screen are this app's translation rather than the
    /// server's own text — which is what decides between the "English only" and
    /// the "translated, English prevails" notice.
    let isTranslation: Bool
}

extension LegalDocument {
    /// The document as it should appear in `language`, falling back field by
    /// field to whatever the server sent.
    func display(in language: LocalizationManager.Language = LocalizationManager.storedLanguage) -> LegalDocumentDisplay {
        guard let translation = LegalDocumentTranslations.translation(
            forContentHash: contentHash,
            language: language
        ) else {
            return LegalDocumentDisplay(
                title: title,
                summary: summary,
                acceptanceText: acceptanceText,
                renderableBody: renderableBody,
                isTranslation: false
            )
        }

        // Rendered through the same per-paragraph markdown path the server's
        // body uses, so a translated document lays out identically.
        let translated = LegalDocument(
            code: code,
            type: type,
            version: version,
            title: translation.title,
            acceptanceText: translation.acceptanceText,
            summary: translation.summary,
            bodyFormat: bodyFormat,
            body: translation.body,
            contentHash: contentHash,
            requiresReacceptance: requiresReacceptance,
            effectiveAt: effectiveAt,
            publishedAt: publishedAt
        )
        return LegalDocumentDisplay(
            title: translation.title,
            summary: translation.summary,
            acceptanceText: translation.acceptanceText,
            renderableBody: translated.renderableBody,
            isTranslation: true
        )
    }
}
