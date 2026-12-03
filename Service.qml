import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.Commons as Commons
import "Quotes.en.js" as QuotesEn
import "Quotes.ru.js" as QuotesRu

Item {
  id: root
  property var data: ({
    phase: "focus", remaining: 3000, total: 3000, cycles: 0,
    quote_en: 0, quote_ru: 0, running: false, sound: true, notify: true,
    in_overtime: false, overtime: 0, overtime_mode: true, breakPromptIdx: 0,
    atlas_goal: "", atlas_direction: "Deep Work", directions: ["Deep Work", "Coding", "Learning"],
    streak: 0, longest: 0, dailyAvg: 0, calendarAvg: 0, recentAvg: 0,
    activeDays: 0, calendarDays: 0, firstDay: "", dailyGoal: 7200,
    favoriteQuotesEn: [], favoriteQuotesRu: [], heatmap: [], heatmapMonths: [],
    achievements: [], freezeTokens: 1, todayFrozen: false, frozenDays: [],
    focus_duration: 3000, short_duration: 600, long_duration: 1800,
    durations: { focus: 3000, short: 600, long: 1800 },
    nickname: Quickshell.env("USER") || "Focus", avatar: "monogram",
    lang: "auto", showBarQuote: true, recent: [], atlasHours: ({})
  })
  property bool connected: false

  readonly property string pluginDir: String(Qt.resolvedUrl(".")).replace(/^file:\/\//, "").replace(/\/+$/, "")

  Commons.Translations {
    id: sysStrings
    directory: Qt.resolvedUrl("i18n")
  }

  FileView { id: enCatalogFile; path: root.pluginDir + "/i18n/en.json"; blockLoading: true; printErrors: false }
  FileView { id: ruCatalogFile; path: root.pluginDir + "/i18n/ru.json"; blockLoading: true; printErrors: false }

  readonly property var enCatalog: parseJson(enCatalogFile.text())
  readonly property var ruCatalog: parseJson(ruCatalogFile.text())

  function parseJson(raw) {
    try { return JSON.parse(raw || "{}") } catch (e) { return ({}) }
  }

  readonly property string effectiveLang: {
    var pref = data.lang || "auto"
    if (pref === "en" || pref === "ru") return pref
    return String(Commons.I18n.language || "en").startsWith("ru") ? "ru" : "en"
  }

  function t(key) {
    var pref = data.lang || "auto"
    if (pref === "ru") return ruCatalog[key] || enCatalog[key] || key
    if (pref === "en") return enCatalog[key] || key
    return sysStrings.t(key, enCatalog[key] || key)
  }

  readonly property var quotes: effectiveLang === "ru" ? QuotesRu.entries : QuotesEn.entries
  readonly property int quoteIndex: {
    var rawIdx = effectiveLang === "ru" ? (data.quote_ru || 0) : (data.quote_en || 0)
    return quotes.length > 0 ? (rawIdx % quotes.length) : 0
  }
  readonly property var quote: quotes[quoteIndex] || ({ text: t("quote.fallback"), author: "", work: "", reference: "", source: "", note: "" })
  readonly property var favoriteQuotes: effectiveLang === "ru" ? (data.favoriteQuotesRu || []) : (data.favoriteQuotesEn || [])
  readonly property string breakPrompt: t("break." + (data.breakPromptIdx || 0))

  function isFavorite(idx) {
    return favoriteQuotes.indexOf(idx) >= 0
  }
  function nextQuote() { root.command("quote"); quoteTimer.restart() }
  function setQuote(idx) { root.command("set_quote " + idx + " " + root.effectiveLang); quoteTimer.restart() }
  function toggleFavorite(idx) { root.command("toggle_favorite " + (idx !== undefined ? idx : root.quoteIndex) + " " + root.effectiveLang) }
  function nextBreakPrompt() { root.command("next_break_prompt") }
  function command(name) { if (engine.running && connected) engine.write(name + "\n") }
  function finishFocus() { root.command("break") }
  function resetCycles() { root.command("reset_cycles") }
  function setPreset(f, s, l) { root.command("preset " + f + " " + s + " " + (l || (s * 3))) }
  function setDuration(phase, mins) { root.command("duration " + phase + " " + mins) }
  function toggleOvertime() { root.command("overtime_mode") }
  function setAtlasDirection(name) { root.command("atlas_direction " + name) }
  function addDirection(name) { if (name && name.trim()) root.command("add_direction " + name.trim()) }
  function removeDirection(name) { if (name && name.trim()) root.command("remove_direction " + name.trim()) }
  function setAtlasGoal(text) { root.command(text.trim() ? "atlas_goal " + text.trim() : "atlas_goal_clear") }
  function completeAtlasGoal() { root.command("atlas_complete") }
  function setDailyGoal(mins) { root.command("daily_goal " + mins) }
  function toggleFreeze() { root.command("toggle_freeze") }
  function setNickname(name) { if (name && name.trim()) root.command("set_nickname " + name.trim()) }
  function setAvatar(val) { if (val && val.trim()) root.command("set_avatar " + val.trim()) }
  function cycleLang() {
    var cur = data.lang || "auto"
    var next = cur === "auto" ? "en" : (cur === "en" ? "ru" : "auto")
    root.command("set_lang " + next)
  }
  function toggleBarQuote() { root.command("toggle_bar_quote") }

  function formatDuration(seconds) {
    var v = Math.floor(seconds || 0)
    return Math.floor(v / 3600) + " " + t("unit.h") + " " + Math.floor((v % 3600) / 60) + " " + t("unit.m")
  }
  function formatDate(iso) {
    if (!iso || iso.length < 10) return ""
    var p = iso.slice(0, 10).split("-")
    if (p.length !== 3) return iso
    return effectiveLang === "ru" ? (p[2] + "." + p[1] + "." + p[0]) : iso.slice(0, 10)
  }
  function achievementDetail(a) {
    if (!a) return ""
    if (a.unit === "pct") return a.unlocked ? t("unit.done") : (a.val + "%")
    if (a.unit === "m") return a.unlocked ? t("unit.done") : (a.val + " / " + a.maxVal + " " + t("unit.m"))
    if (a.unit === "h" || a.unit === "h1") return a.val + " / " + a.maxVal + " " + t("unit.h")
    if (a.unit === "d") return a.val + " / " + a.maxVal + " " + t("unit.d")
    if (a.unit === "ses") return a.val + " / " + a.maxVal + " " + t("unit.ses")
    return a.val + " / " + a.maxVal
  }
  function timerText() {
    if (data.in_overtime) {
      var ov = Math.floor(data.overtime || 0)
      return "+" + String(Math.floor(ov / 60)).padStart(2, "0") + ":" + String(ov % 60).padStart(2, "0")
    }
    var seconds = data.remaining || 0
    return String(Math.floor(seconds / 60)).padStart(2, "0") + ":" + String(seconds % 60).padStart(2, "0")
  }

  Process {
    id: engine
    command: ["python3", "-u", root.pluginDir + "/engine.py"]
    stdinEnabled: true
    running: true
    stdout: SplitParser {
      onRead: line => {
        try { root.data = JSON.parse(line); root.connected = true } catch (e) {}
      }
    }
    onExited: { root.connected = false; restart.restart() }
  }

  IpcHandler {
    target: "better-pomodoro"
    function toggle(): void { root.command("toggle") }
    function reset(): void { root.command("reset") }
    function skip(): void { root.command("skip") }
    function nextQuote(): void { root.nextQuote() }
    function toggleFavorite(): void { root.toggleFavorite() }
    function toggleFreeze(): void { root.toggleFreeze() }
    function setPreset(f: int, s: int, l: int): void { root.setPreset(f, s, l) }
    function setDailyGoal(mins: int): void { root.setDailyGoal(mins) }
    function breakNow(): void { root.finishFocus() }
    function status(): string {
      return JSON.stringify({
        connected: root.connected,
        lang: root.effectiveLang,
        quote: root.quoteIndex,
        text: root.quote.text,
        count: root.quotes.length,
        running: root.data.running,
        in_overtime: root.data.in_overtime,
        overtime: root.data.overtime,
        cycles: root.data.cycles,
        dailyGoal: root.data.dailyGoal || 7200,
        dailyAvg: root.data.dailyAvg || 0,
        freezeTokens: root.data.freezeTokens || 0,
        todayFrozen: !!root.data.todayFrozen,
        achievementsCount: (root.data.achievements || []).length
      })
    }
  }

  Timer { id: restart; interval: 5000; onTriggered: engine.running = true }
  Timer { id: quoteTimer; interval: 60000; running: root.connected; repeat: true; onTriggered: root.command("quote") }
}
