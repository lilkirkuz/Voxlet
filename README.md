<div align="center">
  <img src="docs/icon.png" width="116" alt="Логотип Voxlet">
  <h1>Voxlet</h1>
  <p><strong>Диктовка и расшифровка встреч на русском языке для Mac</strong></p>
  <p>Говори в любом приложении. Voxlet распознаёт речь прямо на Mac, даже без интернета.</p>
  <p>
    <a href="https://github.com/lilkirkuz/Voxlet/releases/latest"><img alt="Скачать для macOS" src="https://img.shields.io/github/v/release/lilkirkuz/Voxlet?style=for-the-badge&label=macOS&color=087db8"></a>
    <img alt="Apple Silicon" src="https://img.shields.io/badge/Apple-Silicon-212733?style=for-the-badge">
    <a href="https://t.me/lilkirkuz"><img alt="Telegram @lilkirkuz" src="https://img.shields.io/badge/Telegram-%40lilkirkuz-168acd?style=for-the-badge"></a>
  </p>
  <p><a href="https://github.com/lilkirkuz/Voxlet/releases/download/v1.2.3/Voxlet-1.2.3-arm64.dmg"><strong>Скачать Voxlet 1.2.3 для Mac ↓</strong></a>　·　<a href="docs/guide.md">Инструкция</a>　·　<a href="https://github.com/lilkirkuz/Voxlet/releases">Все версии</a></p>
</div>

## Попробовать за минуту

1. На Mac с **Apple Silicon и macOS 26 или новее** открой [DMG](https://github.com/lilkirkuz/Voxlet/releases/download/v1.2.3/Voxlet-1.2.3-arm64.dmg) и перетащи Voxlet в «Программы».
2. Запусти Voxlet и нажми <kbd>⌃ Control</kbd> + <kbd>⌥ Option</kbd> + <kbd>Пробел</kbd>. При первом запуске диктовки разреши доступ к микрофону.
3. Произнеси фразу и повтори сочетание. Для вставки в другие приложения разреши Voxlet доступ в разделе «Универсальный доступ». Если поле не принимает текст, нажми <kbd>⌘ V</kbd>.

> [!IMPORTANT]
> Сборка подписана локально без сертификата Developer ID и нотаризации Apple. macOS может заблокировать первый запуск. Проверь [контрольную сумму SHA-256](https://github.com/lilkirkuz/Voxlet/releases/download/v1.2.3/Voxlet-1.2.3-arm64.dmg.sha256) или собери проект из исходников. Версии для Intel нет.

## Диктовка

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

## Встречи

Выбери микрофон, звук Mac или оба источника. В совместном режиме голоса собеседников и твой голос попадают в одну дорожку. Для захвата звука приложений macOS отдельно запросит разрешение. Используй наушники, чтобы избежать эха, и предупреди участников о записи.

<img src="docs/meetings.png" width="100%" alt="Встречи в Voxlet с демонстрационными данными и таймкодами">

Можно поставить встречу на паузу, перетащить готовое аудио или видео, найти фразу в истории и экспортировать текст. Чтобы перематывать запись по таймкодам, включи хранение аудио встреч до начала записи.

## Что остаётся на Mac

Voxlet использует [TinyASR](https://huggingface.co/TelegramMessenger/TinyASR). Модель уже в приложении. Для распознавания не нужны аккаунт, API-ключ или сеть.

- По умолчанию сохраняется текстовая история. Её можно отключить в настройках.
- Хранение аудио встреч и диктовок включается отдельно. При отключённом хранении временная запись удаляется после обработки.
- Папка данных — `~/Library/Application Support/Voxlet`. При публикации отчёта об ошибке не прикладывай личные записи и историю.

## Сборка и проверка

Нужны Xcode Command Line Tools с SDK macOS 26 и Mac с Apple Silicon.

```bash
git clone https://github.com/lilkirkuz/Voxlet.git
cd Voxlet
./build.sh
bash Tests/mix.sh
open build/Voxlet.app
```

Команда `./package.sh` создаёт DMG и файл SHA-256 в папке `build`. Для сборки используется готовый движок ARM64 из `Assets/run`. [Пересборка движка и настройка клавиш](docs/guide.md).

## Автор и компоненты

**Voxlet разработал [@lilkirkuz](https://t.me/lilkirkuz).** Предложения и ошибки можно оставить в [Issues](https://github.com/lilkirkuz/Voxlet/issues).

- [TinyASR](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84) — движок и модель [Telegram Messenger](https://huggingface.co/TelegramMessenger/TinyASR), [Apache 2.0](Assets/LICENSE).
- [Silero VAD](https://github.com/snakers4/silero-vad) — определение речи, [MIT](Assets/Silero-LICENSE.txt).
