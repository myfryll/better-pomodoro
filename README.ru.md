<div align="center">

# ⏳ Better Pomodoro

**Полноценный Pomodoro-таймер и трекер личного прогресса для [Omarchy](https://omarchy.org/)**

[![Omarchy](https://img.shields.io/badge/Omarchy-Shell%20Plugin-7aa2f7?style=flat-square)](https://omarchy.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-3dc474?style=flat-square)](LICENSE)
[![Languages](https://img.shields.io/badge/i18n-EN%20%7C%20RU-ff9e64?style=flat-square)](i18n/)
[![Local First](https://img.shields.io/badge/Privacy-100%25%20Local%20SQLite-bb9af7?style=flat-square)](#приватность-и-хранение-данных)

[English](README.md) · **Русский**

<br/>

![Better Pomodoro Preview](preview.png)

</div>

---

## ✨ Возможности

- **Виджет в баре** — Кольцо прогресса, таймер / овертайм режима потока, огонёк серии (или голубой щит заморозки) и отключаемая цитата или текущая цель прямо в верхней панели Omarchy.
- **Режим потока (Overtime)** — Когда время фокуса заканчивается, таймер мягко переходит в тихий овертайм (`+MM:SS`), чтобы ты спокойно довёл мысль до конца.
- **Календарь-теплокарта за 16 недель** — Сетка активности в стиле GitHub на вкладке **«Активность»** с плавными анимациями, деталями каждого дня при наведении и подсветкой замороженных дней.
- **30 достижений** — Система ачивок с живыми прогресс-барами: суммарные часы (`10 ч` → `1000 ч`), серии (`3 дн.` → `100 дн.`), рекорды дня (`2 ч` → `8 ч`), сессии, активные дни, ночной спринт, направления и любимые цитаты.
- **Заморозка серии (`Streak Freeze`)** — Автоматическая защита одного пропущенного дня + ручной щит (`❄ Заморозить`), чтобы один загруженный день не сжигал серию (1 щит выдаётся каждый понедельник, до 2 в запасе).
- **Цель дня и аналитика** — Настраиваемая дневная цель с анимированным прогресс-баром, анимированные столбики за последние 7 дней, среднее время в день (по активным дням, за 7 дней и с первого дня учёбы).
- **Настраиваемый профиль и направления** — RPG-уровни (каждые 5 часов = +1 уровень), редактируемый ник, аватар на выбор (монограмма, иконки или своя картинка) и свободное добавление/удаление направлений фокуса.
- **Коллекция цитат и `★` Избранное** — Случайный порядок без повторов (`1 008` русских и `120` английских цитат: философия, наука, инженерия, хакинг, литература, саморазвитие, персидская мудрость) с сохранением любимых по кнопке `★`.
- **Два языка (`EN / RU`)** — Поддерживает нативную локализацию Omarchy (`Commons.Translations` / `i18n/`) и мгновенное переключение `Авто / EN / RU` прямо внутри плагина.
- **Нативный дизайн Omarchy** — Подстраивается под любую тему системы через `Color.accent`, `Color.background`, `Color.foreground` и учитывает `omarchy toggle animations` через `Style.duration()`.

---

## 📸 Обзор интерфейса

<table>
  <tr>
    <td align="center" width="33%"><b>Главная · Таймер и прогресс</b></td>
    <td align="center" width="33%"><b>Активность · Теплокарта и ачивки</b></td>
    <td align="center" width="33%"><b>Профиль · Уровень и направления</b></td>
  </tr>
  <tr>
    <td><img src="assets/screen-home.png" alt="Вкладка Главная" /></td>
    <td><img src="assets/screen-activity.png" alt="Вкладка Активность" /></td>
    <td><img src="assets/screen-profile.png" alt="Вкладка Профиль" /></td>
  </tr>
</table>

---

## 🚀 Установка

### В одну команду через Omarchy CLI

```bash
omarchy plugin add https://github.com/myfryll/better-pomodoro --enable
```

### Вручную

```bash
git clone https://github.com/myfryll/better-pomodoro ~/.config/omarchy/plugins/myfryll.better-pomodoro
omarchy plugin enable myfryll.better-pomodoro
```

### Зависимости

- **Обязательно**: `python3` (только стандартная библиотека — `sqlite3`, `json`, `fcntl`)
- **Опционально**: `notify-send` (уведомления), `pw-play` (звуковой сигнал)

### Удаление

```bash
omarchy plugin remove myfryll.better-pomodoro
```

Чтобы также удалить локальную статистику: `rm -rf ~/.local/state/omarchy/better-pomodoro`

---

## 🖱️ Управление и IPC

| Действие | Как выполнить |
|---|---|
| Открыть / закрыть панель | **ЛКМ** по виджету в баре |
| Старт / пауза таймера | **ПКМ** по виджету в баре |
| Следующая цитата / совет | **Клик** по карточке цитаты |
| Добавить цитату в избранное | **Клик по `★`** на карточке |
| Изменить ник, аватар и направления | Вкладка профиля → **`✎ Изменить`** |
| Переключить язык (`Авто / EN / RU`) | Низ главной вкладки → кнопка **`Язык`** |
| Скрыть / показать цитату в баре | Низ главной вкладки → **`Цитата в баре`** |

### IPC-команды (для биндов Hyprland и скриптов)

```bash
omarchy-shell better-pomodoro status
omarchy-shell better-pomodoro toggle
omarchy-shell better-pomodoro reset
omarchy-shell better-pomodoro skip
omarchy-shell better-pomodoro nextQuote
omarchy-shell better-pomodoro toggleFavorite
omarchy-shell better-pomodoro toggleFreeze
omarchy-shell better-pomodoro setDailyGoal 120
omarchy-shell better-pomodoro-panel open
omarchy-shell better-pomodoro-panel activity
omarchy-shell better-pomodoro-panel profile
```

---

## 🔒 Приватность и хранение данных

- **100% локально и офлайн** — никаких сетевых запросов и телеметрии.
- Вся статистика, цели, избранные цитаты и настройки хранятся в локальной базе SQLite WAL: `~/.local/state/omarchy/better-pomodoro/data.sqlite3`.
- Автоматически используется системный часовой пояс; при уходе компьютера в сон таймер ставится на паузу.

---

## 📄 Лицензия

[MIT](LICENSE) © [myfryll](https://github.com/myfryll)
