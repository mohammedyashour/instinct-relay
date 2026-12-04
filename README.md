# Instinct Relay

تطبيق مرافق عربي بواجهات Flutter ودعم RTL. يشمل الاتصال بالخدمة، المحادثة، الذاكرة، العادات، التذكيرات والإعدادات.

## بناء التطبيق

يتطلب Flutter 3.13 أو أحدث وAndroid SDK. من مجلد المشروع:

```sh
flutter pub get
flutter run
```

لبناء APK:

```sh
flutter build apk
```

معرّف Android محفوظ كما هو: `com.instinct.relay`، والإصدار `2.26`.

## طبقة Android

شاشات التطبيق الأساسية مكتوبة بـDart وFlutter. أبقينا مكوّنات Android اللازمة للتكامل مع النظام، مثل خدمات الخلفية والمنبّه والصوت والمشاركة فوق التطبيقات، ووصلناها بالواجهات عبر `MethodChannel`. توجد الشيفرات الأصلية لهذه المكوّنات في `app/src`، وواجهة Flutter الأصلية في `lib/main.dart`.

## إعدادات الخدمة

أدخل القيم الخاصة بك قبل البناء في الملفات التالية:

| الملف | القيمة المطلوبة |
|---|---|
| `app/src/com/instinct/relay/PollService.java` | `YOUR_RELAY_FILE_ID` و`YOUR_RELAY_TOKEN` |
| `app/src/com/instinct/relay/Memory.java` | `YOUR_MEMORY_FILE_ID` ومفتاح AES-256 من 64 خانة hex |
| `android/app/src/main/java/com/instinct/relay/FlutterBridgeActivity.java` | رقم واتساب المساعد داخل `WA` |

لا تضف مفاتيح التوقيع أو كلمات السر إلى المستودع. حافظ على ملف التوقيع نفسه لإصدارات التحديث.
