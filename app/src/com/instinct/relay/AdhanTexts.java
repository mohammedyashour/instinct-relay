package com.instinct.relay;

import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;

/**
 * Short, well-known texts shown on the adhan screen. Quran verses carry surah:ayah; English for the Quran is the Sahih International
 * translation. Hadith carry the collection and number (Sahih al-Bukhari / Sahih Muslim, Fath al-Bari / Muhammad Fuad Abdul-Baqi numbering);
 * the English of the hadith is our own plain translation. prayer = prayer index it fits (0 Fajr, 2 Dhuhr, 3 Asr, 4 Maghrib, 5 Isha) or -1 for any.
 */
final class AdhanTexts {
    private AdhanTexts() {}
    static final class T { String ar, en, srcAr, srcEn; int prayer; boolean hadith; }

    private static T t(int prayer, boolean hadith, String ar, String en, String srcAr, String srcEn) {
        T x = new T(); x.prayer = prayer; x.hadith = hadith; x.ar = ar; x.en = en; x.srcAr = srcAr; x.srcEn = srcEn; return x;
    }

    static final List<T> ALL = new ArrayList<T>();
    static {
        ALL.add(t(-1, false, "فَسَبِّحْ بِحَمْدِ رَبِّكَ وَكُن مِّنَ السَّاجِدِينَ", "So exalt [Allah] with praise of your Lord and be of those who prostrate [to Him].", "الحجر ٩٨", "Al-Hijr 15:98"));
        ALL.add(t(-1, false, "إِنَّ الصَّلَاةَ كَانَتْ عَلَى الْمُؤْمِنِينَ كِتَابًا مَّوْقُوتًا", "Indeed, prayer has been decreed upon the believers a decree of specified times.", "النساء ١٠٣", "An-Nisa 4:103"));
        ALL.add(t(-1, false, "إِنَّنِي أَنَا اللَّهُ لَا إِلَٰهَ إِلَّا أَنَا فَاعْبُدْنِي وَأَقِمِ الصَّلَاةَ لِذِكْرِي", "Indeed, I am Allah. There is no deity except Me, so worship Me and establish prayer for My remembrance.", "طه ١٤", "Taha 20:14"));
        ALL.add(t(-1, false, "وَاسْتَعِينُوا بِالصَّبْرِ وَالصَّلَاةِ", "And seek help through patience and prayer.", "البقرة ٤٥", "Al-Baqarah 2:45"));
        ALL.add(t(-1, false, "قَدْ أَفْلَحَ الْمُؤْمِنُونَ ۝ الَّذِينَ هُمْ فِي صَلَاتِهِمْ خَاشِعُونَ", "Certainly will the believers have succeeded: they who are during their prayer humbly submissive.", "المؤمنون ١-٢", "Al-Mu'minun 23:1-2"));
        ALL.add(t(0, false, "أَقِمِ الصَّلَاةَ لِدُلُوكِ الشَّمْسِ إِلَىٰ غَسَقِ اللَّيْلِ وَقُرْآنَ الْفَجْرِ ۖ إِنَّ قُرْآنَ الْفَجْرِ كَانَ مَشْهُودًا", "Establish prayer at the decline of the sun until the darkness of the night and [also] the Quran of dawn. Indeed, the recitation of dawn is ever witnessed.", "الإسراء ٧٨", "Al-Isra 17:78"));
        ALL.add(t(-1, false, "وَأَقِمِ الصَّلَاةَ ۖ إِنَّ الصَّلَاةَ تَنْهَىٰ عَنِ الْفَحْشَاءِ وَالْمُنكَرِ", "And establish prayer. Indeed, prayer prohibits immorality and wrongdoing.", "العنكبوت ٤٥", "Al-Ankabut 29:45"));
        ALL.add(t(-1, true, "أَحَبُّ الْأَعْمَالِ إِلَى اللَّهِ الصَّلَاةُ عَلَى وَقْتِهَا", "The most beloved of deeds to Allah is prayer at its proper time.", "رواه البخاري ٥٢٧ ومسلم ٨٥", "Sahih al-Bukhari 527, Sahih Muslim 85"));
        ALL.add(t(-1, true, "الصَّلَوَاتُ الْخَمْسُ وَالْجُمُعَةُ إِلَى الْجُمُعَةِ كَفَّارَاتٌ لِمَا بَيْنَهُنَّ مَا لَمْ تُغْشَ الْكَبَائِرُ", "The five prayers, and Friday to Friday, are expiation for what is between them as long as major sins are avoided.", "رواه مسلم ٢٣٣", "Sahih Muslim 233"));
        ALL.add(t(-1, true, "صَلُّوا كَمَا رَأَيْتُمُونِي أُصَلِّي", "Pray as you have seen me praying.", "رواه البخاري ٦٣١", "Sahih al-Bukhari 631"));
        ALL.add(t(0, true, "مَنْ صَلَّى الْبَرْدَيْنِ دَخَلَ الْجَنَّةَ", "Whoever prays the two cool prayers (Fajr and Asr) will enter Paradise.", "رواه البخاري ٥٧٤ ومسلم ٦٣٥", "Sahih al-Bukhari 574, Sahih Muslim 635"));
        ALL.add(t(3, true, "مَنْ صَلَّى الْبَرْدَيْنِ دَخَلَ الْجَنَّةَ", "Whoever prays the two cool prayers (Fajr and Asr) will enter Paradise.", "رواه البخاري ٥٧٤ ومسلم ٦٣٥", "Sahih al-Bukhari 574, Sahih Muslim 635"));
        ALL.add(t(5, true, "مَنْ صَلَّى الْعِشَاءَ فِي جَمَاعَةٍ فَكَأَنَّمَا قَامَ نِصْفَ اللَّيْلِ", "Whoever prays Isha in congregation, it is as if he stood in prayer for half the night.", "رواه مسلم ٦٥٦", "Sahih Muslim 656"));
    }

    /** One text for today and this prayer: prayer-specific ones first in the pool, same pick all day, changes the next day. */
    static T pick(int prayer) {
        List<T> pool = new ArrayList<T>();
        for (T x : ALL) if (x.prayer == prayer || x.prayer == -1) pool.add(x);
        int day = Calendar.getInstance().get(Calendar.DAY_OF_YEAR);
        return pool.get(Math.abs(day * 31 + prayer) % pool.size());
    }
}
