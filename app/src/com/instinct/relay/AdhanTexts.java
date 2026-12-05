package com.instinct.relay;

import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;

/**
 * Texts shown on the adhan screen. Quran texts are copied unchanged from api.alquran.cloud (Arabic: quran-uthmani, basmala removed on 23:1;
 * English: en.sahih, Sahih International); partial verses are exact contiguous pieces. Hadith are exact contiguous excerpts from the
 * fawazahmed0/hadith-api editions (ara-/eng-bukhari, ara-/eng-muslim). Bukhari numbers match the common Fath al-Bari numbering; Muslim is
 * cited by book and hadith as numbered in that source, because its running numbers differ from Abdul-Baqi's.
 * prayer = prayer index it fits (0 Fajr, 2 Dhuhr, 3 Asr, 4 Maghrib, 5 Isha) or -1 for any.
 */
final class AdhanTexts {
    private AdhanTexts() {}
    static final class T { String ar, en, srcAr, srcEn; int prayer; boolean hadith; }

    private static T t(int prayer, boolean hadith, String ar, String en, String srcAr, String srcEn) {
        T x = new T(); x.prayer = prayer; x.hadith = hadith; x.ar = ar; x.en = en; x.srcAr = srcAr; x.srcEn = srcEn; return x;
    }

    static final List<T> ALL = new ArrayList<T>();
    static {
        ALL.add(t(-1, false, "فَسَبِّحْ بِحَمْدِ رَبِّكَ وَكُن مِّنَ ٱلسَّٰجِدِينَ", "So exalt [Allah] with praise of your Lord and be of those who prostrate [to Him].", "الحجر ١٥:٩٨", "Al-Hijr 15:98"));
        ALL.add(t(-1, false, "إِنَّ ٱلصَّلَوٰةَ كَانَتْ عَلَى ٱلْمُؤْمِنِينَ كِتَٰبًۭا مَّوْقُوتًۭا", "Indeed, prayer has been decreed upon the believers a decree of specified times.", "النساء ٤:١٠٣", "An-Nisa 4:103"));
        ALL.add(t(-1, false, "إِنَّنِىٓ أَنَا ٱللَّهُ لَآ إِلَٰهَ إِلَّآ أَنَا۠ فَٱعْبُدْنِى وَأَقِمِ ٱلصَّلَوٰةَ لِذِكْرِىٓ", "Indeed, I am Allah. There is no deity except Me, so worship Me and establish prayer for My remembrance.", "طه ٢٠:١٤", "Taha 20:14"));
        ALL.add(t(-1, false, "وَٱسْتَعِينُوا۟ بِٱلصَّبْرِ وَٱلصَّلَوٰةِ", "And seek help through patience and prayer.", "البقرة ٢:٤٥", "Al-Baqarah 2:45"));
        ALL.add(t(-1, false, "قَدْ أَفْلَحَ ٱلْمُؤْمِنُونَ ۝ ٱلَّذِينَ هُمْ فِى صَلَاتِهِمْ خَٰشِعُونَ", "Certainly will the believers have succeeded: They who are during their prayer humbly submissive.", "المؤمنون ٢٣:١-٢", "Al-Mu'minun 23:1-2"));
        ALL.add(t(0, false, "أَقِمِ ٱلصَّلَوٰةَ لِدُلُوكِ ٱلشَّمْسِ إِلَىٰ غَسَقِ ٱلَّيْلِ وَقُرْءَانَ ٱلْفَجْرِ ۖ إِنَّ قُرْءَانَ ٱلْفَجْرِ كَانَ مَشْهُودًۭا", "Establish prayer at the decline of the sun [from its meridian] until the darkness of the night and [also] the Qur'an of dawn. Indeed, the recitation of dawn is ever witnessed.", "الإسراء ١٧:٧٨", "Al-Isra 17:78"));
        ALL.add(t(-1, false, "وَأَقِمِ ٱلصَّلَوٰةَ ۖ إِنَّ ٱلصَّلَوٰةَ تَنْهَىٰ عَنِ ٱلْفَحْشَآءِ وَٱلْمُنكَرِ", "And establish prayer. Indeed, prayer prohibits immorality and wrongdoing.", "العنكبوت ٢٩:٤٥", "Al-Ankabut 29:45"));
        ALL.add(t(-1, true, "الصَّلاَةُ عَلَى وَقْتِهَا", "To offer the prayers at their early stated fixed times.", "رواه البخاري ٥٢٧", "Sahih al-Bukhari 527"));
        ALL.add(t(-1, true, "صَلُّوا كَمَا رَأَيْتُمُونِي أُصَلِّي", "Pray as you have seen me praying.", "رواه البخاري ٦٣١", "Sahih al-Bukhari 631"));
        ALL.add(t(0, true, "مَنْ صَلَّى الْبَرْدَيْنِ دَخَلَ الْجَنَّةَ", "Whoever prays the two cool prayers (Asr and Fajr) will go to Paradise.", "رواه البخاري ٥٧٤", "Sahih al-Bukhari 574"));
        ALL.add(t(3, true, "مَنْ صَلَّى الْبَرْدَيْنِ دَخَلَ الْجَنَّةَ", "Whoever prays the two cool prayers (Asr and Fajr) will go to Paradise.", "رواه البخاري ٥٧٤", "Sahih al-Bukhari 574"));
        ALL.add(t(-1, true, "الصَّلَوَاتُ الْخَمْسُ وَالْجُمُعَةُ إِلَى الْجُمُعَةِ كَفَّارَاتٌ لِمَا بَيْنَهُنَّ", "The five (daily) prayers and one Friday prayer to (the next) Friday prayer are expiations (for the sins committed in the intervals) between them.", "رواه مسلم (كتاب ٢، حديث ١٨)", "Sahih Muslim, book 2, hadith 18"));
        ALL.add(t(5, true, "مَنْ صَلَّى الْعِشَاءَ فِي جَمَاعَةٍ فَكَأَنَّمَا قَامَ نِصْفَ اللَّيْلِ", "He who observed the 'Isha' prayer in congregation, it was as if he prayed up to midnight.", "رواه مسلم (كتاب ٥، حديث ٣٢٤)", "Sahih Muslim, book 5, hadith 324"));
        ALL.add(t(0, true, "مَنْ صَلَّى الصُّبْحَ فِي جَمَاعَةٍ فَكَأَنَّمَا صَلَّى اللَّيْلَ كُلَّهُ", "He who prayed the morning prayer in congregation, it was as if he prayed the whole night.", "رواه مسلم (كتاب ٥، حديث ٣٢٤)", "Sahih Muslim, book 5, hadith 324"));
    }

    /** One text for today and this prayer: prayer-specific ones first in the pool, same pick all day, changes the next day. */
    static T pick(int prayer) {
        List<T> pool = new ArrayList<T>();
        for (T x : ALL) if (x.prayer == prayer || x.prayer == -1) pool.add(x);
        int day = Calendar.getInstance().get(Calendar.DAY_OF_YEAR);
        return pool.get(Math.abs(day * 31 + prayer) % pool.size());
    }
}
