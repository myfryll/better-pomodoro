<div align="center">

# ⏳ Better Pomodoro

**A theme-aware Pomodoro focus timer & personal progress tracker for [Omarchy](https://omarchy.org/)**

[![Omarchy](https://img.shields.io/badge/Omarchy-Shell%20Plugin-7aa2f7?style=flat-square)](https://omarchy.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-3dc474?style=flat-square)](LICENSE)
[![Languages](https://img.shields.io/badge/i18n-EN%20%7C%20RU-ff9e64?style=flat-square)](i18n/)
[![Local First](https://img.shields.io/badge/Privacy-100%25%20Local%20SQLite-bb9af7?style=flat-square)](#privacy--storage)

**English** · [Русский](README.ru.md)

<br/>

![Better Pomodoro Preview](preview.png)

</div>

---

## ✨ Features

- **Bar Widget** — Circular progress ring, live countdown / Flow overtime counter, streak flame (or icy freeze shield), and an optional rotating focus quote or active goal right in the Omarchy status bar.
- **Flow (Overtime) Mode** — When a focus block finishes, smoothly transitions into quiet overtime (`+MM:SS`) so you can finish your thought without breaking momentum.
- **16-Week Activity Heatmap** — GitHub-style contribution grid on the **Activity** tab with smooth hover animations, daily focus breakdown, and frozen-day highlights.
- **30 Achievements** — Unlockable milestones with live progress bars across total hours (`10h` → `1000h`), streaks (`3d` → `100d`), single-day records (`2h` → `8h`), sessions, active days, night sprints, directions, and favorite quotes.
- **Streak Freeze** — Automatic single-day protection plus a manual freeze shield (`❄ Freeze`) so one busy day never breaks your streak (1 shield granted each Monday, up to 2 stored).
- **Daily Goal & Analytics** — Adjustable daily goal with animated progress bar, animated 7-day bar chart, daily averages (active days, 7-day rolling, and calendar average since day one).
- **Customizable Profile & Directions** — RPG-style leveling (every 5 hours = +1 level), editable nickname, monogram / icon / custom local image avatar, and fully customizable focus directions.
- **Curated Quotes & `★` Favorites** — Non-repeating shuffled quote deck (`120` English + `1,008` Russian curated quotes across philosophy, science, engineering, hacking, literature, and self-mastery) with one-click `★` favorites.
- **Native Bilingual Support (`EN / RU`)** — Follows Omarchy's language setting via `Commons.Translations` (`i18n/`) with an instant in-panel `Auto / EN / RU` toggle.
- **Theme-Native & Smooth** — Automatically adapts to every Omarchy theme via `Color.accent`, `Color.background`, `Color.foreground`, and respects `omarchy toggle animations` via `Style.duration()`.

---

## 📸 Interface Tour

<table>
  <tr>
    <td align="center" width="33%"><b>Home · Timer & Progress</b></td>
    <td align="center" width="33%"><b>Activity · Heatmap & Achievements</b></td>
    <td align="center" width="33%"><b>Profile · Level & Directions</b></td>
  </tr>
  <tr>
    <td><img src="assets/screen-home.png" alt="Home tab" /></td>
    <td><img src="assets/screen-activity.png" alt="Activity tab" /></td>
    <td><img src="assets/screen-profile.png" alt="Profile tab" /></td>
  </tr>
</table>

---

## 🚀 Installation

### One-command install via Omarchy CLI

```bash
omarchy plugin add https://github.com/myfryll/better-pomodoro --enable
```

### Manual installation

```bash
git clone https://github.com/myfryll/better-pomodoro ~/.config/omarchy/plugins/myfryll.better-pomodoro
omarchy plugin enable myfryll.better-pomodoro
```

### Dependencies

- **Required**: `python3` (standard library only — `sqlite3`, `json`, `fcntl`)
- **Optional**: `notify-send` (desktop notifications), `pw-play` (completion sound)

### Removal

```bash
omarchy plugin remove myfryll.better-pomodoro
```

To also remove local statistics: `rm -rf ~/.local/state/omarchy/better-pomodoro`

---

## 🖱️ Controls & IPC

| Action | Control |
|---|---|
| Open / close panel | **Left-click** bar widget |
| Start / pause timer | **Right-click** bar widget |
| Next quote / break tip | **Click** quote card |
| Save quote to favorites | **Click `★`** on quote card |
| Edit nickname, avatar & directions | Open Profile tab → **`✎ Edit`** |
| Switch language (`Auto / EN / RU`) | Bottom of Home tab → **`Lang`** button |
| Hide / show quote in bar | Bottom of Home tab → **`Bar quote`** button |

### IPC Commands (for Hyprland keybindings & scripts)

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

## 🔒 Privacy & Storage

- **100% local & offline** — zero network requests, zero telemetry.
- All history, goals, favorites, and settings are stored in a local SQLite WAL database at `~/.local/state/omarchy/better-pomodoro/data.sqlite3`.
- Uses your system's local timezone automatically and pauses focus accounting across system suspend.

---

## 📄 License

[MIT](LICENSE) © [myfryll](https://github.com/myfryll)
