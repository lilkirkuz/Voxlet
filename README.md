<div align="center">
  <img src="docs/icon.png" width="116" alt="Логотип Voxlet">
  <h1>Voxlet</h1>
  <p><strong>Русская диктовка и расшифровка встреч для Windows и macOS</strong></p>
  <p>Voxlet распознаёт речь на твоём компьютере. Модель уже внутри, интернет и аккаунт не нужны.</p>
  <p>
    <a href="https://github.com/lilkirkuz/Voxlet/releases/download/windows-v0.8/Voxlet-0.8-Windows-x64-Setup.exe"><img alt="Скачать для Windows x64" src="https://img.shields.io/badge/Windows_x64-0.8-7055cf?style=for-the-badge"></a>
    <a href="https://github.com/lilkirkuz/Voxlet/releases/download/windows-v0.8/Voxlet-Classic-0.6-Windows-x64-Setup.exe"><img alt="Скачать Classic для Windows x64" src="https://img.shields.io/badge/Windows_Classic-0.6-444653?style=for-the-badge"></a>
    <a href="https://github.com/lilkirkuz/Voxlet/releases/download/v1.2.6/Voxlet-1.2.6-arm64.dmg"><img alt="Скачать для Mac" src="https://img.shields.io/badge/macOS-1.2.6-087db8?style=for-the-badge"></a>
  </p>
  <p><a href="https://github.com/lilkirkuz/Voxlet/releases">Все версии</a> · <a href="docs/guide.md">Инструкция для Mac</a> · <a href="https://t.me/lilkirkuz">Telegram</a></p>
</div>

## Скачать Voxlet

| Версия | Возможности | Скачать |
| --- | --- | --- |
| **Windows 0.8** | Диктовка, запись звука ПК и микрофона вместе, пауза, импорт аудио и видео, воспроизведение по таймкодам | [**Установщик EXE**](https://github.com/lilkirkuz/Voxlet/releases/download/windows-v0.8/Voxlet-0.8-Windows-x64-Setup.exe) · [Portable ZIP](https://github.com/lilkirkuz/Voxlet/releases/download/windows-v0.8/Voxlet-0.8-Windows-x64.zip) |
| **Windows Classic 0.6** | Диктовка, запись встреч с микрофона, импорт WAV, экспорт текста с таймкодами. Работает без WebView2 | [**Установщик EXE**](https://github.com/lilkirkuz/Voxlet/releases/download/windows-v0.8/Voxlet-Classic-0.6-Windows-x64-Setup.exe) · [Portable ZIP](https://github.com/lilkirkuz/Voxlet/releases/download/windows-v0.8/Voxlet-Classic-0.6-Windows-x64.zip) |
| **macOS 1.2.6** | Диктовка и встречи на Mac с Apple Silicon и macOS 26 или новее | [DMG для Mac ↓](https://github.com/lilkirkuz/Voxlet/releases/download/v1.2.6/Voxlet-1.2.6-arm64.dmg) |

## Как диктовать без открытого окна

Закрой **главное окно** крестиком. Voxlet останется в фоне и по-прежнему будет реагировать на горячую клавишу. Само по себе закрытие окна не запускает и не останавливает запись.

- **Windows и Classic:** дважды щёлкни значок Voxlet рядом с часами, чтобы вернуть окно. Если его не видно, раскрой скрытые значки стрелкой вверх.
- **Mac:** нажми значок звуковой волны в строке меню и выбери «Открыть Voxlet». Скрыть окно также можно через ⌘W.

Для полного выхода в меню значка выбери **«Завершить Voxlet»** на Windows или **«Выйти из Voxlet»** на Mac. Настройка фонового запуска влияет только на то, откроется ли окно при старте. Крестик на самом индикаторе записи, в отличие от крестика главного окна, отменяет запись.

## Windows

[Скачать Voxlet 0.8](https://github.com/lilkirkuz/Voxlet/releases/download/windows-v0.8/Voxlet-0.8-Windows-x64-Setup.exe) · [Скачать Classic 0.6](https://github.com/lilkirkuz/Voxlet/releases/download/windows-v0.8/Voxlet-Classic-0.6-Windows-x64-Setup.exe)

### Как обновиться

Начиная с **Voxlet 0.7** и **Classic 0.5** программа при запуске сама проверяет стабильные релизы Windows на GitHub. Если есть новая версия твоей редакции, нажми **«Обновить»**. Voxlet скачает установщик, сверит размер и SHA-256 с данными GitHub и перезапустится после установки. Можно нажать «Позже» и вернуться через **«Что нового» → «Проверить обновления»**.

Обновление сохраняет папку `Data` с историей, записями, словарём и настройками. Portable остаётся в своей папке без регистрации в Windows. Перед установкой заверши запись и распознавание. Без сети диктовка продолжает работать. Проверка обращается к GitHub, записи и расшифровки туда не отправляются.

**Если у тебя более ранняя версия или Voxlet не подключается к GitHub**, один раз обновись вручную. Заверши Voxlet через значок рядом с часами и запусти установщик своей редакции из таблицы выше. Удалять предыдущую версию не нужно. Для старой Portable распакуй новый ZIP в отдельную папку и при закрытой программе скопируй туда папку `Data` до первого запуска.

### Что изменилось

- В обеих редакциях крестик и Alt+F4 скрывают главное окно в трей. Для полного выхода используй меню значка.
- При проверке обновлений Voxlet использует настройки TLS Windows. При ошибке показывает причину, например недоступность DNS или лимит запросов GitHub.

- Чтобы назначить только правый Ctrl, открой «Настройки» → «Горячая клавиша», нажми и отпусти правый Ctrl. Также можно выбрать левый Ctrl, левый или правый Shift или Alt.
- После успешного назначения окно выбора закрывается. Если сочетание занято, можно сразу попробовать другое.
- «Речь не обнаружена» появляется вверху экрана на три секунды. Нажимать «ОК» не нужно.

### Какую версию выбрать

Для записи звонков со звуком собеседников выбирай **Voxlet 0.8**. Если нужны только микрофон и WAV, подойдёт **Classic**. Обе версии используют одну и ту же русскую модель TinyASR.

| Voxlet 0.8 | Voxlet Classic 0.6 |
| --- | --- |
| [![Диктовка в Voxlet 0.8](docs/windows.png)](docs/windows.png) | [![Главная страница Classic с тестовой диктовкой](docs/windows-classic.png)](docs/windows-classic.png) |

### Первый запуск

1. Скачай **установщик EXE** и запусти его. Мастер добавит Voxlet в меню «Пуск» для текущего пользователя. Ярлык на рабочем столе можно отключить. Права администратора не требуются.
2. Если предпочитаешь **Portable ZIP**, распакуй архив целиком в отдельную папку и запусти `Voxlet.exe`. Обеим версиям нужны Windows 10 или новее, x64 и .NET Framework 4.8. Для 0.8 также нужен [Microsoft Edge WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/).
3. Нажми <kbd>Ctrl</kbd> + <kbd>Alt</kbd> + <kbd>V</kbd>, произнеси фразу и нажми сочетание ещё раз. При диктовке из другого приложения вставь результат через <kbd>Ctrl</kbd> + <kbd>V</kbd>.

История и настройки хранятся в папке `Data` рядом с программой. Не передавай её вместе с приложением. В версии 0.8 хранение аудио по умолчанию выключено. Чтобы слушать встречу по таймкодам, включи «Хранить аудио встреч» до начала записи.

[Инструкция для Windows 0.8](Windows/README.txt) · [Инструкция для Classic](Windows/Classic/README.txt)

Установленные версии можно удалить через «Параметры» → «Приложения». История остаётся в папке `Data` внутри `%LOCALAPPDATA%\Programs\Voxlet` или `%LOCALAPPDATA%\Programs\Voxlet Classic`. История из portable-версии автоматически не переносится.

Файлы Windows без цифровой подписи. Проверь SHA-256 перед запуском — [установщики EXE](https://github.com/lilkirkuz/Voxlet/releases/download/windows-v0.8/SHA256-Setup.txt) · [архивы ZIP](https://github.com/lilkirkuz/Voxlet/releases/download/windows-v0.8/SHA256SUMS.txt).

## macOS

### Первый запуск

1. На Mac с **Apple Silicon и macOS 26 или новее** открой [DMG](https://github.com/lilkirkuz/Voxlet/releases/download/v1.2.6/Voxlet-1.2.6-arm64.dmg) и перетащи Voxlet в «Программы».
2. Запусти Voxlet и нажми <kbd>⌃ Control</kbd> + <kbd>⌥ Option</kbd> + <kbd>Пробел</kbd>. При первом запуске диктовки разреши доступ к микрофону.
3. Произнеси фразу и повтори сочетание. Для вставки в другие приложения разреши Voxlet доступ в разделе «Универсальный доступ». В настройках включи «Автоматически вставлять текст в активное поле». При выключенной автовставке, смене поля или неподтверждённой вставке текст попадёт в буфер. Если его нет в поле, нажми <kbd>⌘ V</kbd>.

> [!IMPORTANT]
> Сборка подписана локально без сертификата Developer ID и нотаризации Apple. macOS может заблокировать первый запуск. Проверь [контрольную сумму SHA-256](https://github.com/lilkirkuz/Voxlet/releases/download/v1.2.6/Voxlet-1.2.6-arm64.dmg.sha256) или собери проект из исходников. Версии для Intel нет.

### Обновления на Mac

В разделе «Что нового» или «Настройки» нажми **«Проверить обновления»**. Когда доступна новая версия, кнопка **«Обновить»** загружает DMG с GitHub, сверяет SHA-256 и открывает образ. Заверши Voxlet, перетащи приложение в «Программы» и открой его снова. История хранится отдельно от приложения.

Проверка при запуске включается по желанию. Voxlet запрашивает только список релизов, без записей и расшифровок. При замене версии с личной подписью на публичную macOS может повторно запросить разрешения.

### Диктовка

<table>
  <tr>
    <td width="43%" align="center"><img src="docs/indicator.png" alt="Три размера индикатора записи"></td>
    <td>
      <strong>Одна клавиша для записи</strong><br>
      Выбери левый или правый Option, своё сочетание или клавишу микрофона F5. Записывай при удержании или по двум нажатиям.<br><br>
      <strong>Три размера индикатора</strong><br>
      Волна показывает уровень звука. Крестик отменяет запись, квадрат завершает её.<br><br>
      <strong>Словарь и форматирование</strong><br>
      Настрой написание имён и терминов. Выбери обычный текст, сообщение или список.
    </td>
  </tr>
</table>

### Встречи

Выбери микрофон, звук Mac или оба источника. В совместном режиме голоса собеседников и твой голос попадают в одну дорожку. Для захвата звука приложений macOS отдельно запросит разрешение. Используй наушники, чтобы избежать эха, и предупреди участников о записи.

<img src="docs/mac-meetings.png" width="100%" alt="Встречи в Voxlet с демонстрационными данными и таймкодами">

Можно поставить встречу на паузу, перетащить готовое аудио или видео, найти фразу в истории и экспортировать текст. Чтобы перематывать запись по таймкодам, включи хранение аудио встреч до начала записи.

### Что остаётся на Mac

Voxlet использует [TinyASR](https://huggingface.co/TelegramMessenger/TinyASR). Модель уже в приложении. Для распознавания не нужны аккаунт, API-ключ или сеть.

- По умолчанию сохраняется текстовая история. Её можно отключить в настройках.
- Хранение аудио встреч и диктовок включается отдельно. При отключённом хранении временная запись удаляется после обработки.
- Папка данных — `~/Library/Application Support/Voxlet`. При публикации отчёта об ошибке не прикладывай личные записи и историю.

## Сборка и проверка

### Windows x64

Нужны компилятор C# из .NET Framework 4.8 и Rust с Cargo для `stable-x86_64-pc-windows-gnu`. В PowerShell из корня репозитория запусти нужный скрипт.

```powershell
.\Windows\build.ps1          # Voxlet 0.8
.\Windows\Classic\build.ps1  # Voxlet Classic 0.6
```

Сборки появятся в `Windows\build\Voxlet` и `Windows\Classic\build\Voxlet`. Для переноса скопируй всю папку соответствующей версии.

Для создания установщиков собери обе версии, затем запусти `.\Windows\Installer\build.ps1` с компилятором [Inno Setup 6.7.4](https://jrsoftware.org/isinfo.php) в PATH. Путь к `ISCC.exe` можно указать через `-Compiler`. Оба EXE появятся в `Windows\build\installers`.

### macOS

Нужны Xcode Command Line Tools с SDK macOS 26 и Mac с Apple Silicon.

```bash
git clone https://github.com/lilkirkuz/Voxlet.git
cd Voxlet
./build.sh
bash Tests/dictation.sh
bash Tests/mix.sh
bash Tests/modifiers.sh
bash Tests/updates.sh
bash Tests/screens.sh
open build/Voxlet.app
```

Команда `./package.sh` создаёт DMG и файл SHA-256 в папке `build`. Для сборки используется готовый движок ARM64 из `Assets/run`. [Пересборка движка и настройка клавиш](docs/guide.md).

## Автор и компоненты

**Voxlet разработал [@lilkirkuz](https://t.me/lilkirkuz).** Предложения и ошибки можно оставить в [Issues](https://github.com/lilkirkuz/Voxlet/issues).

- [TinyASR](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84) — движок и модель [Telegram Messenger](https://huggingface.co/TelegramMessenger/TinyASR), [Apache 2.0](Assets/LICENSE).
- [Silero VAD](https://github.com/snakers4/silero-vad) — определение речи, [MIT](Assets/Silero-LICENSE.txt).

- Лицензии компонентов Windows, включая WebView2, NAudio, Lucide, Feather и Manrope, доступны в [Windows/lib](Windows/lib).
