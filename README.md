<p align="center">
  <img src="Resources/Porgu.svg" alt="پرگو · Porgu logo with a waveform inside the Persian letter پ" width="104" height="104">
</p>

<h1 align="center" dir="rtl">پرگو · Porgu</h1>

<p align="center" dir="rtl" lang="fa">
  تبدیل گفتار فارسی و انگلیسی به متن روی مک، کاملاً آفلاین<br>
  <strong><a href="https://github.com/mohs/Porgu/releases/latest">دانلود پرگو با مدل‌ها</a> · فقط ۷۶ مگابایت</strong>
</p>
<p align="center" dir="ltr" lang="en">
  Offline push-to-talk dictation for Mac in Persian and English<br>
  <strong><a href="https://github.com/mohs/Porgu/releases/latest">Download Porgu with models</a> · Just 76 MB</strong>
</p>
<p align="center" dir="ltr">
  <a href="#راهنمای-فارسی-پرگو">راهنمای فارسی</a> · <a href="#english-guide">English guide</a> · <a href="#install">Install</a> · <a href="#privacy">Privacy</a> · <a href="docs/DEVELOPMENT.md">Development</a>
</p>

<!-- Keep the Persian guide in sync with docs/FA.md, linked from earlier releases. -->
<div dir="rtl" lang="fa">

## راهنمای فارسی پرگو

**پرگو و مدل‌ها در یک فایل ۷۶ مگابایتی جا می‌گیرند.** از همان اجرای اول می‌توانید بدون اینترنت از برنامه استفاده کنید.

پرگو با همهٔ مدل‌ها پس از نصب حدود **۸۷ مگابایت** فضا می‌گیرد. مدل فارسی حدود **۴۰ مگابایت** و مدل انگلیسی حدود **۳۸ مگابایت** حجم دارد.

در کادر متن کلیک کنید. کلید **Option سمت راست** را نگه دارید و صحبت کنید. وقتی کلید را رها کنید، متن در محل نشانگر درج می‌شود. برای لغو، **Esc** را بزنید.

### نصب و راه‌اندازی

به مک مجهز به تراشهٔ اپل (M1 یا جدیدتر) و macOS 14 یا بالاتر نیاز دارید.

۱. به [صفحهٔ آخرین نسخه](https://github.com/mohs/Porgu/releases/latest) بروید. در بخش **Assets** فایلی را دریافت کنید که نامش به `-macOS-arm64.zip` ختم می‌شود. نیازی به کامپایل یا نصب ابزارهای توسعه ندارید.

۲. فایل را از حالت فشرده خارج کنید، **Porgu.app** را به پوشهٔ **Applications** منتقل کنید و از همان‌جا باز کنید.

#### اگر پیام «Porgu.app Not Opened» را دیدید

**روی Done کلیک کنید** تا پنجره بسته شود و برنامه در پوشهٔ Applications بماند. اگر قبلاً **Move to Trash** را زده‌اید، فایل ZIP را دوباره از حالت فشرده خارج کنید و پرگو را به پوشهٔ Applications منتقل کنید.

این نسخه تأییدیهٔ اپل را ندارد. فقط در صورتی ادامه دهید که فایل را از همین مخزن دریافت کرده‌اید، به آن اعتماد دارید و مطمئنید که دست‌کاری نشده است. اگر مک هشدار داد که برنامه به رایانه آسیب می‌زند، حاوی بدافزار است یا فایل خراب است، ادامه ندهید.

۱. از منوی اپل، **System Settings** و سپس **Privacy & Security** را باز کنید.

۲. پایین صفحه، در بخش **Security**، پیام مربوط به **Porgu** را پیدا کنید و روی **Open Anyway** کلیک کنید. اگر ابتدا **Open** را می‌بینید، روی آن و سپس روی **Open Anyway** کلیک کنید.

۳. اگر مک از شما خواست، با **Touch ID** یا رمز ورود به مک تأیید کنید. اگر هشدار دوباره ظاهر شد، **Open** را بزنید.

**گزینهٔ Open Anyway را نمی‌بینید؟** دوباره برنامه را از پوشهٔ **Applications** باز کنید، **Done** را بزنید و به **Privacy & Security** برگردید. این گزینه پس از جلوگیری از اجرای برنامه حدود یک ساعت در دسترس است. اگر مک متعلق به محل کار یا مدرسه است و این گزینه را نمی‌بینید، با مدیر سیستم تماس بگیرید. [راهنمای اپل](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unknown-developer-mh40616/mac)

#### آزمایش تبدیل گفتار به متن

۱. در پنجرهٔ راه‌اندازی پرگو، **Microphone** را برای ضبط صدا و **Accessibility** را برای استفاده از کلید میان‌بر و درج متن فعال کنید. اگر مک درخواست کرد، **Input Monitoring** را هم فعال کنید و پرگو را دوباره باز کنید.

۲. در کادر **Try dictation** کلیک کنید. کلید **Option سمت راست** را نگه دارید، صحبت کنید و کلید را رها کنید تا متن درج شود. برای لغو، **Esc** را بزنید.

۳. روی **Done** کلیک کنید. برای تغییر زبان، میکروفون یا کلید میان‌بر، روی نماد موج صدا در نوار منوی بالای صفحه کلیک کنید.

مک معمولاً اجازهٔ اجرای همین نسخه از پرگو را به خاطر می‌سپارد. دفعهٔ بعد می‌توانید برنامه را از پوشهٔ **Applications** باز کنید.

### انتخاب میان‌بر

از منوی پرگو روی نماد چرخ‌دنده کلیک کنید. در بخش **Hold to talk** می‌توانید کلید سمت چپ یا راست **Option**، **Control**، **Shift** یا **Command** را انتخاب کنید. پیش‌فرض **Option سمت راست** است.

برای تعیین میان‌بر دلخواه، روی **Record Shortcut…** کلیک کنید. یک کلید یا ترکیبی از کلیدها را فشار دهید و رها کنید. مثلاً **Control سمت چپ** و **Shift سمت راست** را نگه دارید و سپس **Space** را فشار دهید. میان‌بر را بررسی کنید و روی **Use Shortcut** کلیک کنید. برای تغییر آن، ترکیب دیگری را امتحان کنید. با **Esc** می‌توانید بدون ذخیره خارج شوید.

هنگام صحبت، همان کلیدها را نگه دارید. با رها کردن اولین کلید، ضبط تمام می‌شود. میان‌بری انتخاب کنید که در برنامه‌های دیگر به آن نیاز ندارید. مثلاً اگر یک حرف را به‌تنهایی انتخاب کنید، تا وقتی پرگو باز است نمی‌توانید با آن کلید حرف را تایپ کنید.

### انتخاب زبان و ویرایش متن

- گزینهٔ **Automatic** برای هر بار ضبط یک زبان انتخاب می‌کند. اگر می‌خواهید زبان را عوض کنید، کلید را رها کنید و دوباره نگه دارید. برای عبارت‌های کوتاه می‌توانید زبان **فارسی** یا **English** را مستقیماً انتخاب کنید.
- گزینهٔ **Smart formatting** فاصله‌ها و برخی نشانه‌های نگارشی فارسی را اصلاح می‌کند. برای نام‌ها یا کد می‌توانید آن را خاموش کنید.
- پرگو روش درج متن را بر اساس امکانات کادر فعال در مک انتخاب می‌کند. اگر کادر از درج مستقیم پشتیبانی کند، پرگو می‌تواند متن را بدون استفاده از کلیپ‌بورد درج کند. در ویرایشگرهایی که به چسباندن متن نیاز دارند، گزینهٔ **Allow paste fallback** را روشن بگذارید.
- در برخی ویرایشگرها مانند Zed، مک فقط پنجرهٔ برنامه را به پرگو نشان می‌دهد. پرگو فعال بودن میان‌بر چسباندن متن و ثابت ماندن پنجره را بررسی می‌کند، اما همیشه نمی‌تواند کادر جست‌وجو را از ویرایشگر تشخیص دهد. تا پایان درج متن کلیک یا تایپ نکنید و مکان‌نما را جابه‌جا نکنید.
- اگر متن پس از چسباندن ظاهر نشد، روی نماد موج صدا کلیک کنید و **Copy last dictation** را بزنید. سپس با **⌘V** متن را در کادر دلخواه بچسبانید. این گزینه تا یک دقیقه یا تا شروع ضبط بعدی در دسترس است.
- اگر پیش از درج متن به پنجره یا کادر دیگری بروید، پرگو متن را تا یک دقیقه برای کپی دستی نگه می‌دارد. گزینهٔ **Copy** متن را کپی می‌کند و **Dismiss** آن را کنار می‌گذارد.
- هر بار ضبط باید کمتر از پنج دقیقه باشد. با رسیدن به این حد، ضبط لغو می‌شود.

### حریم خصوصی

تبدیل صدا به متن روی مک انجام می‌شود. پرگو فایل صوتی یا تاریخچهٔ گفتار ذخیره نمی‌کند. با روشن بودن **Allow paste fallback**، پرگو در صورت نیاز برای چسباندن متن، متن را موقتاً در کلیپ‌بورد می‌گذارد. اگر محتوای کلیپ‌بورد در این فاصله تغییر نکند، پرگو آن را پس از حدود یک ثانیه به حالت قبل برمی‌گرداند. برنامه‌های مدیریت کلیپ‌بورد ممکن است این متن را ببینند. برای جلوگیری از این کار، این گزینه را خاموش کنید.

از گفتن گذرواژه یا اطلاعات محرمانه خودداری کنید. پرگو کلید Enter را نمی‌زند. پیش از اجرای دستور در ترمینال، متن را بررسی کنید.

[راهنمای انگلیسی](#english-guide) · [راهنمای توسعه](docs/DEVELOPMENT.md)

</div>

## English guide

**One 76 MB download includes Porgu and its models.** Dictation works offline from the first launch, with no extra downloads.

Porgu takes up about **87 MB** on your Mac. The Persian model takes about **40 MB** and the English model about **38 MB**.

Click in a text field, hold **Right Option (⌥)**, speak, then release. Porgu inserts the finished transcript at the cursor or replaces the selected text. Press **Esc** to cancel before insertion.

Porgu lives in the menu bar. Speech recognition, voice detection and language selection all run on your Mac.

### Install

**[Download Porgu for Apple Silicon](https://github.com/mohs/Porgu/releases/latest)** · macOS 14 or later · M1 or newer

1. In the latest release, expand **Assets** and download the file ending in `-macOS-arm64.zip`. You can skip the source archives.
2. Double-click the ZIP in Finder. Drag **Porgu.app** into **Applications**, then double-click it there.
3. If Porgu opens, skip to [Try dictation](#try-dictation).

#### If you see “Porgu.app” Not Opened

**Click Done** to close the alert and keep Porgu in Applications. If you already clicked **Move to Trash**, extract the ZIP again and move Porgu back to Applications.

Apple hasn’t notarized this version. Continue only if you trust the download from this repository and are confident it hasn’t been modified. If macOS says the app **will damage your computer**, contains malware, or is damaged, stop here.

1. Choose **Apple menu → System Settings → Privacy & Security**.
2. Scroll down to **Security**. Find the message about **Porgu** and click **Open Anyway**. If you see **Open** first, click it, then **Open Anyway**.
3. Confirm with Touch ID or your Mac login password if asked. If the warning returns, click **Open**.

**Can’t find Open Anyway?** Try opening Porgu from Applications again, click **Done**, and return to Privacy & Security. The option appears for about an hour after a blocked launch. On a work or school Mac, ask your administrator if the option is unavailable. [Apple’s instructions](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unknown-developer-mh40616/mac)

#### Try dictation

1. In Porgu’s setup window, enable **Microphone** for recording and **Accessibility** for the shortcut and text insertion. If prompted, enable **Input Monitoring** and reopen Porgu.
2. Click **Try dictation**, hold **Right Option (⌥)**, speak, then release to insert the text. Press **Esc** to cancel.
3. Click **Done**. Look for the waveform icon in the menu bar at the top of the screen. Use it to change languages, microphones or shortcuts.

macOS normally remembers your approval for this copy of Porgu. You can open it from Applications next time.

To verify your download, save the release's `SHA256SUMS.txt` beside the ZIP and run `shasum -a 256 -c SHA256SUMS.txt` in that folder.

<details>
<summary>Build from source instead</summary>

The repository includes the models and the Apple Silicon speech engine. Once you have the source and Apple’s developer tools, you can build offline.

Install Apple’s Command Line Tools with `xcode-select --install`. Clone the repository and run the build script.

```bash
git clone https://github.com/mohs/Porgu.git
cd Porgu
/bin/bash "Build Porgu.command"
```

You can also extract **Code → Download ZIP** and double-click **Build Porgu.command**. The script verifies the models, compiles the app, signs it locally and reveals `dist/Porgu.app` in Finder. Move it to Applications and follow the same setup steps.

</details>

### Using Porgu

| Control | Behavior |
| --- | --- |
| Hold to talk | Choose left or right **Option**, **Control**, **Shift** or **Command**, or [record your own shortcut](#record-a-shortcut). The default is **Right Option**. |
| Language | **Automatic** picks English or Farsi once per recording. For short phrases or names, choose **English** or **فارسی** directly. Release and start again to switch languages. |
| Smart formatting | Tidies spacing, common English hesitations, Persian characters and punctuation. Turn it off for more literal output. Automatic punctuation still applies. |
| Allow paste fallback | Lets Porgu briefly use the clipboard when the focused control needs a paste event. |
| Open at login | Starts Porgu in the menu bar when you sign in. |

The floating meter shows the microphone level and elapsed time. Release before the five-minute safety limit, after which the recording is discarded.

#### Record a shortcut

1. Click the waveform in the menu bar, open **Settings** with the gear button and click **Record Shortcut…** next to **Hold to talk**.
2. Press and release a key or combination. For example, hold **Left Control** and **Right Shift**, then press **Space**. Porgu remembers which side you used. You can also use modifiers alone.
3. Check the preview. Press another combination to retry, **Esc** to cancel, or click **Use Shortcut** to save it on this Mac.

Hold the same keys to dictate. Releasing any one of them ends recording. Choose a shortcut you can spare across apps. A letter used alone, for example, will stop typing that letter while Porgu is running. Some shortcuts are reserved by macOS.

#### How text reaches the cursor

Porgu chooses how to insert text from the focused control’s macOS Accessibility information. A writable text field with a reliable selection can receive the text directly. Web editors and other controls that need a paste event get a single **⌘V** when **Allow paste fallback** is on. These rules apply across apps. Porgu never sends Return.

Some editors, including Zed, expose only a window. Porgu checks for an enabled Paste shortcut and an unchanged, focused editor window. It cannot always distinguish the document from another pane. Keep the cursor in place until the meter disappears. If you click, type or change windows while Porgu is finishing, it can offer **Copy** instead.

When Porgu cannot confirm the target, **Copy** and **Dismiss** remain available for one minute. If an editor ignores a paste, open the waveform menu and choose **Copy last dictation** within a minute, before your next recording. Review commands in Terminal before running them.

### Privacy

- **Audio and text** stay in memory during recognition. Porgu saves preferences, keeps no dictation history and sends no audio or text to a server.
- **Keyboard events** let Porgu handle the shortcut and cancellation. It does not log keystrokes. It skips recognized password fields and secure input. Avoid dictating secrets in custom controls.
- **Clipboard fallback** temporarily places text on this Mac’s clipboard and restores the previous contents after about one second if nothing else has changed. Clipboard managers may see temporary text. Disable fallback for direct insertion only. Using **Copy** explicitly replaces the clipboard.
- **Other apps** control what happens to text after they receive it, including any syncing they perform.

### Troubleshooting

| Symptom | What to check |
| --- | --- |
| The shortcut does nothing | Check that the menu says **Ready**. If you rebuilt the app, re-enable the copy in Applications under Privacy & Security. For a function key, you may need to hold Fn. Try another combination if macOS handles it first. |
| The meter stays flat | Check Microphone permission and select a connected input from the waveform menu. |
| The language is wrong | Choose a fixed language. Automatic detection uses one language per key hold. |
| The meter disappears but a browser or chat box stays empty | In Settings, enable **Allow paste fallback**. To recover your last attempt, click the waveform, choose **Copy last dictation**, then click the field and press **⌘V**. |
| The Copy panel appears | Keep the original field focused until insertion finishes. Enable paste fallback for custom editors or copy the result manually. |
| A checksum fails | Restore the matching file from a clean checkout and run `shasum -a 256 -c Checksums.txt` from the project root. |
| The build reports SwiftUIMacros.StateMacro | Update to the latest source and rebuild. The current test field binds directly to the app model. |

## Development and credits

Run `./Scripts/test.sh` to check the engine, sample recordings and shortcut behavior. On macOS the script also type-checks the app. The [developer guide](docs/DEVELOPMENT.md) covers project structure, model provenance, manual checks and release packaging.

Porgu uses [TinyASR and TinyLID](https://github.com/dkaraush/tinyasr), [Telegram’s quantized models](https://huggingface.co/TelegramMessenger/TinyASR) and [Silero VAD](https://github.com/snakers4/silero-vad). Read the [third-party notices](Resources/ThirdParty.txt), [GPL terms](Vendor/tinyasr/LICENSE), [additional app store permission](Vendor/tinyasr/LICENSE-EXCEPTION.md), [Silero MIT license](Resources/Silero-License.txt) and [FLEURS sample credits](Tests/Fixtures/README.md) before redistribution.
