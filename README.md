<div align="center">
<img src="docs/icon.png" width="110" alt="أيقونة دورك">

# دورك · Dorak

**تطبيق في شريط قوائم الماك، يخبرك أيُّ محادثات Claude تنتظر ردّك.**

**A Mac menu bar app that tells you which of your Claude chats is waiting for you.**

[تحميل · Download](https://github.com/zarkawy/dorak/releases/latest) · [العربية](#arabic) · [English](#english)

<img src="docs/cards-dark.png" width="420" alt="لوحة دورك: بطاقة لكل محادثة تنتظر الرد، وتحتها يوتيوب ومواقيت الصلاة والمحادثات الجارية">
</div>

<a id="arabic"></a>
<div dir="rtl">

## ما وظيفته؟

عند تشغيل عدة محادثات في Claude Code في الوقت نفسه، يسهل أن تنسى محادثة انتهت أو توقفت في انتظار موافقتك. يقرأ «دورك» جلساتك من جهازك، ويعرض في شريط القوائم عدد المحادثات التي تنتظرك. انقر عليه لتجد بطاقة لكل محادثة، توضح ما يحتاجه Claude منك، وفيها زر يفتحها مباشرة.

## المميزات

**متابعة محادثات Claude**
- بطاقة لكل محادثة تنتظر ردّك أو موافقتك أو مراجعتك، تبيّن المطلوب ومدة الانتظار.
- فتح المحادثة نفسها في تطبيق Claude بنقرة واحدة.
- تأجيل المحادثة ساعةً أو إلى الليلة أو إلى الغد، لتعود إليك في موعدها بإشعار. ويمكنك سحب البطاقة جانبًا لتأجيلها إلى الغد.
- إزالة المحادثة من القائمة عند الانتهاء منها، وتظهر مجددًا إذا احتاجك Claude فيها مرة أخرى.
- إشعار فور احتياج محادثة إليك، مع زر لفتحها وزر لتأجيلها ساعة.
- عرض المحادثات التي يعمل عليها Claude الآن.
- عرض المهام المجدولة وعدد مرات تشغيلها خلال آخر 24 ساعة.
- قسم مستقل للمحادثات التي تنتظر منذ أكثر من أسبوع.
- عرض على هيئة بطاقات أو قائمة، مع دعم الوضعين الداكن والفاتح.

**يوتيوب دون متصفح**
- ابحث أو ألصق رابطًا ليعمل الفيديو داخل اللوحة.
- عند إغلاق اللوحة أثناء التشغيل، ينتقل الفيديو إلى نافذة صغيرة في زاوية الشاشة ويستمر.
- إمكانية فتحه في نافذة مستقلة، أو العودة إلى آخر فيديو.

**الصلاة والأذكار**
- مواقيت الصلاة محسوبة على جهازك دون إنترنت، لتسع مدن سعودية والقاهرة والإسكندرية.
- تنبيه عند دخول وقت الصلاة، وتنبيه قبله بعشر دقائق.
- تذكير صامت بالأذكار كل 15 أو 30 أو 60 دقيقة، يظهر أثناء استخدامك الجهاز فقط.
- عدّاد للتسبيح: 33 و33 و33 ثم تمام المئة.

## صور

</div>

| تأجيل · Snooze | قائمة · List |
|:---:|:---:|
| <img src="docs/snooze.png" width="380" alt="اختيار موعد التأجيل"> | <img src="docs/list.png" width="380" alt="العرض على هيئة قائمة"> |
| **الصلاة والتسبيح · Prayer times** | **يوتيوب داخل اللوحة · YouTube** |
| <img src="docs/prayer.png" width="380" alt="مواقيت الصلاة وعدّاد التسبيح"> | <img src="docs/youtube.png" width="380" alt="فيديو يعمل داخل اللوحة"> |

<div dir="rtl">

المهام الظاهرة في الصور تجريبية. الفيديو: Big Buck Bunny من Blender Foundation، برخصة CC BY 3.0.

## التثبيت

يتطلب macOS 14 أو أحدث، وتطبيق Claude على الماك.

1. نزّل `Dorak.dmg` من [صفحة الإصدارات](https://github.com/zarkawy/dorak/releases/latest)، وافتحه، ثم اسحب Dorak إلى مجلد Applications.
2. افتح التطبيق. سيمنعه النظام في المرة الأولى لأنه غير موثّق من Apple. اضغط Done.
3. افتح System Settings ثم Privacy & Security، وانتقل إلى أسفل الصفحة، واضغط **Open Anyway**.
4. اسمح بالإشعارات.

يمكنك تغيير المدينة ومواعيد الأذكار وتفعيل التشغيل مع بدء النظام من زر ⋯ أعلى اللوحة.

## الخصوصية

- يقرأ التطبيق ملفات جلسات Claude فقط، ولا يعدّلها.
- لا يرسل أي بيانات من جهازك. الاتصال الوحيد بالإنترنت هو يوتيوب، وعندما تفتحه أنت.
- تُحفظ المحادثات المؤجلة والمنتهية في `~/Library/Application Support/Dorak/marks.json`.

## البناء من المصدر

لا يلزم سوى Xcode Command Line Tools.

</div>

```bash
git clone https://github.com/zarkawy/dorak.git
cd dorak
./build.sh          # build/Dorak.app
./dmg.sh            # out/Dorak.dmg
```

<div dir="rtl">

لإظهار مشاريعك بصورها، ضع الصورة في `Resources` وأضف سطرًا إلى `Project.all` في `Sources/Model.swift`، وستجد مثالًا هناك.

## ملاحظات

- واجهة التطبيق متاحة حاليًا بالعامية المصرية فقط.
- جُرّب التطبيق على جهاز Intel. يتضمن ملف التثبيت نسخة لمعالجات Apple، لكنها لم تُجرَّب بعد على جهاز فعلي.
- صيغة ملفات جلسات Claude غير موثّقة رسميًا، لذا قد يتطلب تحديث Claude تحديثًا هنا.
- مشروع مستقل، غير تابع لـAnthropic أو YouTube.

## الرخصة

[MIT](LICENSE): يمكنك استخدام الكود وتعديله ونشره، بشرط الإبقاء على نص الرخصة واسم صاحبه.

</div>

---

<a id="english"></a>

## What it does

When you run several Claude Code chats at once, it is easy to forget one that finished or stopped for your approval. Dorak reads the sessions on your Mac and shows how many are waiting in the menu bar. Click it and each chat is a card that says what Claude needs from you, with a button that opens it.

## Features

**Claude chats**
- A card for every chat waiting for your answer, approval or review, with what it needs and since when.
- Open the chat in the Claude app in one click.
- Snooze for an hour, until tonight or until tomorrow; it comes back with a notification. Dragging a card aside snoozes it until tomorrow.
- Mark as done. If Claude needs you again in the same chat, it reappears.
- A notification when a chat starts needing you, with Open and "in an hour" buttons.
- Chats Claude is working on right now, and scheduled tasks with their runs over the last 24 hours.
- Chats waiting for more than a week are kept in their own section.
- Cards or list, light and dark.

**YouTube without a browser**
- Search or paste a link and it plays inside the panel.
- Close the panel mid-video and it moves to a small floating window and keeps playing.
- Pop it out into its own window, or reopen the last video.

**Prayer times and dhikr**
- Prayer times worked out on your Mac, offline, for 9 Saudi cities, Cairo and Alexandria.
- An alert at prayer time and one 10 minutes before.
- A silent dhikr reminder every 15, 30 or 60 minutes, only while you are at the Mac.
- A tasbih counter (33, 33, 33, 1).

The [pictures above](#arabic) show made-up tasks. Video: Big Buck Bunny by the Blender Foundation, CC BY 3.0.

## Install

Needs macOS 14 or later and the Claude app.

1. Download `Dorak.dmg` from [Releases](https://github.com/zarkawy/dorak/releases/latest), open it and drag Dorak to Applications.
2. Open it. macOS blocks it the first time because it is not notarized by Apple. Click Done.
3. In System Settings → Privacy & Security, scroll down and click **Open Anyway**.
4. Allow notifications.

City, reminders and opening at login are under the ⋯ button.

## Privacy

- Claude's session files are only read, never written.
- Nothing is sent from your Mac. The only network use is YouTube, when you open it.
- Snoozed and done marks are kept in `~/Library/Application Support/Dorak/marks.json`.

## Build it yourself

Only the Xcode Command Line Tools are needed.

```bash
git clone https://github.com/zarkawy/dorak.git
cd dorak
./build.sh          # build/Dorak.app
./dmg.sh            # out/Dorak.dmg
```

To give your projects their own pictures, put an image in `Resources` and add a line to `Project.all` in `Sources/Model.swift`; there is an example there.

## Good to know

- The interface is in Egyptian Arabic only for now.
- Tested on an Intel Mac. The download also contains an Apple silicon build, which has not been tried on a real machine yet.
- Claude's session files are not a documented format, so a Claude update may need an update here.
- An independent project, not affiliated with Anthropic or YouTube.

## License

[MIT](LICENSE)
