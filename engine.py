#!/usr/bin/env python3
"""Local Pomodoro focus engine. JSON lines over stdio; SQLite accounting in seconds."""
import datetime as dt
import fcntl
import json
import math
import os
from pathlib import Path
import random
import select
import shutil
import signal
import sqlite3
import subprocess
import sys
import time

DEFAULT_DURATIONS = {'focus': 3000, 'short': 600, 'long': 1800}
DEFAULT_DIRECTIONS = ['Deep Work', 'Coding', 'Learning']
BREAK_PROMPT_COUNT = 10

_QUOTE_COUNT_CACHE = {}


def local_now():
    return dt.datetime.now().astimezone()


def load_quote_count(lang='en'):
    filename = 'Quotes.ru.js' if lang == 'ru' else 'Quotes.en.js'
    quotes_file = Path(__file__).with_name(filename)
    try:
        mtime_ns = quotes_file.stat().st_mtime_ns
        cached = _QUOTE_COUNT_CACHE.get(filename)
        if cached and cached[0] == mtime_ns:
            return cached[1]
        raw = quotes_file.read_text(encoding='utf-8')
        entries = json.loads(raw[raw.index('['):raw.rindex(']') + 1])
        if isinstance(entries, list) and entries:
            _QUOTE_COUNT_CACHE[filename] = (mtime_ns, len(entries))
            return len(entries)
    except (OSError, ValueError, TypeError):
        pass
    return 1008 if lang == 'ru' else 120


def system_lang():
    lang_file = Path.home() / '.config/omarchy/language'
    try:
        code = lang_file.read_text(encoding='utf-8').strip().lower()
        if code.startswith('ru'):
            return 'ru'
    except OSError:
        pass
    return 'en'


def safe_play_sound(sound_path):
    if shutil.which('pw-play') and Path(sound_path).exists():
        subprocess.Popen(['pw-play', sound_path], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def safe_notify(title, message, urgency='normal'):
    if shutil.which('notify-send'):
        subprocess.Popen(
            ['notify-send', '-a', 'Better Pomodoro', '-u', urgency, title, message],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
        )


def ensure_private_dir(folder):
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    try:
        os.chmod(folder, 0o700)
    except OSError:
        pass


def harden_state_files(folder):
    for name in ('data.sqlite3', 'data.sqlite3-wal', 'data.sqlite3-shm', 'data.sqlite3-journal', 'engine.lock'):
        p = folder / name
        if p.exists() and not p.is_symlink():
            try:
                os.chmod(p, 0o600)
            except OSError:
                pass


class Engine:
    def __init__(self, folder, alarm=True):
        self.folder = Path(folder)
        ensure_private_dir(self.folder)
        db_path = self.folder / 'data.sqlite3'
        flags = os.O_CREAT | os.O_RDWR | getattr(os, 'O_NOFOLLOW', 0)
        fd = os.open(db_path, flags, 0o600)
        try:
            os.fchmod(fd, 0o600)
        finally:
            os.close(fd)
        self.db = sqlite3.connect(db_path, check_same_thread=False)
        self.db.execute('PRAGMA journal_mode=WAL')
        self.db.execute('CREATE TABLE IF NOT EXISTS daily(day TEXT PRIMARY KEY, seconds REAL NOT NULL DEFAULT 0, sessions INTEGER NOT NULL DEFAULT 0)')
        self.db.execute('CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)')
        self.db.execute('CREATE TABLE IF NOT EXISTS direction_focus(direction TEXT PRIMARY KEY, seconds REAL NOT NULL DEFAULT 0)')
        harden_state_files(self.folder)

        now = local_now()
        today = now.date()
        default_nick = (os.environ.get('USER') or 'Focus')[:32]
        self.state = self.get('timer') or {
            'phase': 'focus',
            'remaining': DEFAULT_DURATIONS['focus'],
            'cycles': 0,
            'quote_en': random.randrange(load_quote_count('en')),
            'quote_ru': random.randrange(load_quote_count('ru')),
            'sound': True,
            'notify': True,
        }
        self.quote_bags = {'en': [], 'ru': []}

        if 'durations' not in self.state:
            self.state['durations'] = dict(DEFAULT_DURATIONS)
        if 'in_overtime' not in self.state:
            self.state['in_overtime'] = False
        if 'overtime' not in self.state:
            self.state['overtime'] = 0.0
        if 'overtime_mode' not in self.state:
            self.state['overtime_mode'] = True
        if 'atlas_goal' not in self.state:
            self.state['atlas_goal'] = ''
        if not isinstance(self.state.get('directions'), list) or not self.state['directions']:
            self.state['directions'] = list(DEFAULT_DIRECTIONS)
        if self.state.get('atlas_direction') not in self.state['directions']:
            self.state['atlas_direction'] = self.state['directions'][0]
        if 'break_prompt_idx' not in self.state:
            self.state['break_prompt_idx'] = random.randrange(BREAK_PROMPT_COUNT)
        if 'daily_goal' not in self.state:
            self.state['daily_goal'] = 7200
        if not isinstance(self.state.get('favorite_quotes_en'), list):
            self.state['favorite_quotes_en'] = []
        if not isinstance(self.state.get('favorite_quotes_ru'), list):
            self.state['favorite_quotes_ru'] = []
        if 'quote_en' not in self.state:
            self.state['quote_en'] = random.randrange(load_quote_count('en'))
        if 'quote_ru' not in self.state:
            self.state['quote_ru'] = random.randrange(load_quote_count('ru'))
        if 'night_seconds' not in self.state:
            self.state['night_seconds'] = 0.0
        if 'night_sprint' not in self.state:
            self.state['night_sprint'] = False
        if not isinstance(self.state.get('frozen_days'), list):
            self.state['frozen_days'] = []
        if 'freeze_tokens' not in self.state:
            self.state['freeze_tokens'] = 1
        if 'freeze_week' not in self.state:
            iso = today.isocalendar()
            self.state['freeze_week'] = f'{iso.year}-W{iso.week:02d}'
        if 'goal_reached_ever' not in self.state:
            self.state['goal_reached_ever'] = False
        if not isinstance(self.state.get('nickname'), str) or not self.state['nickname'].strip():
            self.state['nickname'] = default_nick
        if not isinstance(self.state.get('avatar'), str) or not self.state['avatar'].strip():
            self.state['avatar'] = 'monogram'
        if self.state.get('lang') not in ('auto', 'en', 'ru'):
            self.state['lang'] = 'auto'
        if 'show_bar_quote' not in self.state:
            self.state['show_bar_quote'] = True

        today_str = today.isoformat()
        if 'date' not in self.state:
            self.state['date'] = today_str
        elif self.state['date'] != today_str:
            self.state['date'] = today_str
            self.state['cycles'] = 0
            self.state['in_overtime'] = False
            self.state['overtime'] = 0.0
            self.state['phase'] = 'focus'
            self.state['remaining'] = self.state['durations'].get('focus', 3000)

        self.running = False
        self.last = time.monotonic()
        self.boot = time.clock_gettime(time.CLOCK_BOOTTIME)
        self.alarm = alarm
        self.save()

    def active_lang(self):
        pref = self.state.get('lang', 'auto')
        return system_lang() if pref == 'auto' else pref

    def get(self, key):
        row = self.db.execute('SELECT value FROM meta WHERE key=?', (key,)).fetchone()
        return json.loads(row[0]) if row else None

    def put(self, key, value):
        self.db.execute('INSERT OR REPLACE INTO meta VALUES (?,?)', (key, json.dumps(value, ensure_ascii=False)))

    def save(self):
        self.put('timer', self.state)
        self.db.commit()
        harden_state_files(self.folder)

    def get_duration(self, phase):
        return self.state.get('durations', DEFAULT_DURATIONS).get(phase, DEFAULT_DURATIONS.get(phase, 3000))

    def add(self, start, seconds):
        while seconds > 0:
            midnight = dt.datetime.combine(start.date() + dt.timedelta(days=1), dt.time.min, start.tzinfo)
            part = min(seconds, (midnight - start).total_seconds())
            if part <= 0:
                break
            day = start.date().isoformat()
            self.db.execute(
                'INSERT INTO daily(day,seconds) VALUES (?,?) ON CONFLICT(day) DO UPDATE SET seconds=seconds+excluded.seconds',
                (day, part)
            )
            direction = self.state.get('atlas_direction') or self.state['directions'][0]
            self.db.execute(
                'INSERT INTO direction_focus(direction,seconds) VALUES (?,?) ON CONFLICT(direction) DO UPDATE SET seconds=seconds+excluded.seconds',
                (direction, part)
            )
            start += dt.timedelta(seconds=part)
            seconds -= part

    def enter_overtime(self, now):
        self.state['in_overtime'] = True
        self.state['overtime'] = 0.0
        self.state['remaining'] = 0
        self.save()
        if self.alarm:
            lang = self.active_lang()
            if self.state.get('notify', True):
                if lang == 'ru':
                    safe_notify('Better Pomodoro · Режим потока ⏳', 'Время вышло — таймер перешёл в тихий овертайм.', 'low')
                else:
                    safe_notify('Better Pomodoro · Flow Mode ⏳', 'Focus block complete — counting overtime quietly.', 'low')
            if self.state.get('sound', True):
                safe_play_sound('/usr/share/sounds/freedesktop/stereo/bell.oga')

    def advance(self, elapsed, now):
        if not self.running or elapsed <= 0:
            return
        if self.state.get('in_overtime', False):
            self.state['overtime'] = self.state.get('overtime', 0.0) + elapsed
            self.add(now - dt.timedelta(seconds=elapsed), elapsed)
            if now.hour >= 23 or now.hour < 5:
                self.state['night_seconds'] = self.state.get('night_seconds', 0.0) + elapsed
                if self.state['night_seconds'] >= 600:
                    self.state['night_sprint'] = True
            return

        used = min(elapsed, self.state['remaining'])
        if self.state['phase'] == 'focus':
            self.add(now - dt.timedelta(seconds=elapsed), used)
            if now.hour >= 23 or now.hour < 5:
                self.state['night_seconds'] = self.state.get('night_seconds', 0.0) + used
                if self.state['night_seconds'] >= 600:
                    self.state['night_sprint'] = True
        self.state['remaining'] = max(0, self.state['remaining'] - used)
        if self.state['remaining'] <= 0.001:
            if self.state['phase'] == 'focus' and self.state.get('overtime_mode', True):
                self.enter_overtime(now)
            else:
                self.finish(now - dt.timedelta(seconds=elapsed - used))

    def check_date(self, now):
        today_str = now.date().isoformat()
        if self.state.get('date') != today_str:
            self.state['date'] = today_str
            self.state['cycles'] = 0
            if not self.running:
                self.state['in_overtime'] = False
                self.state['overtime'] = 0.0
                self.state['phase'] = 'focus'
                self.state['remaining'] = self.get_duration('focus')
            self.save()

    def tick(self):
        mono = time.monotonic()
        boot = time.clock_gettime(time.CLOCK_BOOTTIME)
        elapsed = mono - self.last
        now = local_now()
        self.check_date(now)
        if boot - self.boot - elapsed > 2:
            self.running = False
        else:
            self.advance(elapsed, now)
        self.last, self.boot = mono, boot

    def next_quote_for(self, lang):
        key = 'quote_ru' if lang == 'ru' else 'quote_en'
        count = load_quote_count(lang)
        current = int(self.state.get(key, 0) or 0) % count
        bag = [idx for idx in self.quote_bags[lang] if 0 <= idx < count and idx != current]
        if not bag:
            bag = [idx for idx in range(count) if idx != current] or [0]
            random.shuffle(bag)
        self.state[key] = bag.pop()
        self.quote_bags[lang] = bag

    def next_quote(self):
        self.next_quote_for('en')
        self.next_quote_for('ru')

    def finish(self, now):
        phase = self.state['phase']
        self.state['in_overtime'] = False
        self.state['overtime'] = 0.0
        durations = self.state.get('durations', DEFAULT_DURATIONS)
        lang = self.active_lang()
        if phase == 'focus':
            if now.hour >= 23 or now.hour < 5:
                self.state['night_sprint'] = True
            self.db.execute(
                'INSERT INTO daily(day,sessions) VALUES (?,1) ON CONFLICT(day) DO UPDATE SET sessions=sessions+1',
                (now.date().isoformat(),)
            )
            self.state['cycles'] += 1
            next_phase = 'long' if self.state['cycles'] % 4 == 0 else 'short'
            self.state['break_prompt_idx'] = random.randrange(BREAK_PROMPT_COUNT)
            minutes = str(round(durations.get(next_phase, 600) / 60))
            if lang == 'ru':
                title = 'Better Pomodoro · Время отдыха ☕'
                message = f'Отличная работа! Отдых {minutes} мин.'
            else:
                title = 'Better Pomodoro · Break Time ☕'
                message = f'Great focus! Take a {minutes} min break.'
        else:
            next_phase = 'focus'
            if lang == 'ru':
                title = 'Better Pomodoro · Время фокуса 🎯'
                message = 'Отдых завершён. Готов продолжить?'
            else:
                title = 'Better Pomodoro · Focus Time 🎯'
                message = 'Break finished. Ready for the next session?'
        self.state['phase'] = next_phase
        self.state['remaining'] = durations.get(next_phase, 3000)
        self.next_quote()
        self.running = False
        self.save()
        if self.alarm:
            if self.state.get('notify', True):
                safe_notify(title, message)
            if self.state.get('sound', True):
                safe_play_sound('/usr/share/sounds/freedesktop/stereo/complete.oga')

    def sync_freeze_tokens(self, today):
        iso = today.isocalendar()
        wk = f'{iso.year}-W{iso.week:02d}'
        prev_wk = self.state.get('freeze_week')
        if prev_wk != wk:
            if prev_wk and wk > prev_wk:
                tokens = int(self.state.get('freeze_tokens', 0) or 0)
                self.state['freeze_tokens'] = min(2, tokens + 1)
            self.state['freeze_week'] = wk

    def command(self, name):
        name = name.strip()
        durations = self.state.get('durations', DEFAULT_DURATIONS)
        if name == 'toggle':
            self.running = not self.running
        elif name == 'start':
            self.running = True
        elif name == 'pause':
            self.running = False
        elif name in ('break', 'finish_focus'):
            if self.state['phase'] == 'focus':
                self.finish(local_now())
        elif name == 'reset':
            self.running = False
            self.state['in_overtime'] = False
            self.state['overtime'] = 0.0
            self.state['remaining'] = durations.get(self.state['phase'], 3000)
        elif name in ('reset_cycles', 'reset_cycle'):
            self.running = False
            self.state['cycles'] = 0
            self.state['in_overtime'] = False
            self.state['overtime'] = 0.0
            self.state['phase'] = 'focus'
            self.state['remaining'] = durations.get('focus', 3000)
        elif name.startswith('preset '):
            parts = name.split()
            try:
                if len(parts) >= 2:
                    if '/' in parts[1]:
                        f_m, s_m = map(int, parts[1].split('/'))
                        l_m = s_m * 3
                    else:
                        f_m = int(parts[1])
                        s_m = int(parts[2]) if len(parts) > 2 else 5
                        l_m = int(parts[3]) if len(parts) > 3 else s_m * 3
                    new_d = {'focus': max(60, f_m * 60), 'short': max(60, s_m * 60), 'long': max(60, l_m * 60)}
                    self.state['durations'] = new_d
                    if not self.running and not self.state.get('in_overtime', False):
                        self.state['remaining'] = new_d[self.state['phase']]
            except (ValueError, IndexError):
                pass
        elif name.startswith('duration '):
            parts = name.split()
            try:
                if len(parts) >= 3:
                    phase = parts[1]
                    mins = int(parts[2])
                    if phase in ('focus', 'short', 'long') and 1 <= mins <= 240:
                        self.state.setdefault('durations', dict(DEFAULT_DURATIONS))[phase] = mins * 60
                        if not self.running and self.state['phase'] == phase and not self.state.get('in_overtime', False):
                            self.state['remaining'] = mins * 60
            except (ValueError, IndexError):
                pass
        elif name == 'skip':
            self.running = False
            self.state['in_overtime'] = False
            self.state['overtime'] = 0.0
            self.state['phase'] = 'short' if self.state['phase'] == 'focus' else 'focus'
            self.state['remaining'] = durations.get(self.state['phase'], 3000)
            if self.state['phase'] in ('short', 'long'):
                self.state['break_prompt_idx'] = random.randrange(BREAK_PROMPT_COUNT)
        elif name == 'quote':
            self.next_quote()
            if self.state['phase'] in ('short', 'long'):
                self.state['break_prompt_idx'] = random.randrange(BREAK_PROMPT_COUNT)
        elif name.startswith('set_quote '):
            parts = name.split()
            try:
                lang = parts[2] if len(parts) > 2 and parts[2] in ('en', 'ru') else self.active_lang()
                count = load_quote_count(lang)
                key = 'quote_ru' if lang == 'ru' else 'quote_en'
                self.state[key] = int(parts[1]) % count
            except (ValueError, IndexError):
                pass
        elif name == 'toggle_favorite' or name.startswith('toggle_favorite '):
            parts = name.split()
            lang = parts[2] if len(parts) > 2 and parts[2] in ('en', 'ru') else self.active_lang()
            count = load_quote_count(lang)
            qkey = 'quote_ru' if lang == 'ru' else 'quote_en'
            fkey = 'favorite_quotes_ru' if lang == 'ru' else 'favorite_quotes_en'
            try:
                idx = (int(parts[1]) if len(parts) > 1 else int(self.state.get(qkey, 0) or 0)) % count
            except ValueError:
                idx = int(self.state.get(qkey, 0) or 0) % count
            favs = [int(x) % count for x in self.state.get(fkey, []) if isinstance(x, int)]
            favs = [x for x in favs if x != idx] if idx in favs else favs + [idx]
            self.state[fkey] = favs
        elif name.startswith('daily_goal '):
            try:
                mins = max(15, min(720, int(name.split()[1])))
                self.state['daily_goal'] = mins * 60
            except (ValueError, IndexError):
                pass
        elif name in ('toggle_freeze', 'streak_freeze'):
            today = local_now().date()
            self.sync_freeze_tokens(today)
            today_str = today.isoformat()
            frozen = [d for d in self.state.get('frozen_days', []) if isinstance(d, str)]
            tokens = int(self.state.get('freeze_tokens', 0) or 0)
            if today_str in frozen:
                frozen = [d for d in frozen if d != today_str]
                tokens = min(2, tokens + 1)
            elif tokens > 0:
                frozen.append(today_str)
                tokens -= 1
            self.state['frozen_days'] = sorted(set(frozen))
            self.state['freeze_tokens'] = tokens
        elif name == 'next_break_prompt':
            cur = int(self.state.get('break_prompt_idx', 0) or 0)
            choices = [i for i in range(BREAK_PROMPT_COUNT) if i != cur]
            self.state['break_prompt_idx'] = random.choice(choices)
        elif name.startswith('atlas_goal '):
            self.state['atlas_goal'] = name[len('atlas_goal '):].strip()[:200]
        elif name in ('atlas_goal_clear', 'atlas_complete'):
            self.state['atlas_goal'] = ''
        elif name.startswith('atlas_direction '):
            direction = name[len('atlas_direction '):].strip()
            if direction in self.state['directions']:
                self.state['atlas_direction'] = direction
        elif name.startswith('add_direction '):
            direction = name[len('add_direction '):].strip()[:40]
            if direction and direction not in self.state['directions'] and len(self.state['directions']) < 12:
                self.state['directions'] = self.state['directions'] + [direction]
        elif name.startswith('remove_direction '):
            direction = name[len('remove_direction '):].strip()
            if direction in self.state['directions'] and len(self.state['directions']) > 1:
                self.state['directions'] = [d for d in self.state['directions'] if d != direction]
                if self.state['atlas_direction'] not in self.state['directions']:
                    self.state['atlas_direction'] = self.state['directions'][0]
        elif name.startswith('set_nickname '):
            nick = name[len('set_nickname '):].strip()[:32]
            if nick:
                self.state['nickname'] = nick
        elif name.startswith('set_avatar '):
            val = name[len('set_avatar '):].strip()[:300]
            if val:
                self.state['avatar'] = val
        elif name.startswith('set_lang '):
            val = name.split()[1] if len(name.split()) > 1 else 'auto'
            if val in ('auto', 'en', 'ru'):
                self.state['lang'] = val
        elif name == 'toggle_bar_quote':
            self.state['show_bar_quote'] = not self.state.get('show_bar_quote', True)
        elif name == 'overtime_mode':
            self.state['overtime_mode'] = not self.state.get('overtime_mode', True)
        elif name in ('sound', 'notify'):
            self.state[name] = not self.state[name]
        self.save()

    def snapshot(self, today=None):
        today = today or local_now().date()
        self.sync_freeze_tokens(today)
        rows = {d: {'seconds': s, 'sessions': c} for d, s, c in self.db.execute('SELECT day,seconds,sessions FROM daily ORDER BY day')}
        week = today - dt.timedelta(days=today.weekday())
        total = lambda a, b: sum(r['seconds'] for d, r in rows.items() if a <= d <= b)
        best = max(rows.items(), key=lambda item: item[1]['seconds'], default=('', {'seconds': 0}))
        days = sorted(dt.date.fromisoformat(d) for d, r in rows.items() if r['seconds'] >= 60 and d <= today.isoformat())
        active = set(days)
        frozen_set = set()
        for d_str in self.state.get('frozen_days', []):
            if isinstance(d_str, str):
                try:
                    frozen_set.add(dt.date.fromisoformat(d_str))
                except ValueError:
                    pass
        yest = today - dt.timedelta(days=1)
        day_before = today - dt.timedelta(days=2)
        tokens = int(self.state.get('freeze_tokens', 0) or 0)
        if yest not in active and yest not in frozen_set and day_before in (active | frozen_set) and tokens > 0:
            frozen_set.add(yest)
            self.state['frozen_days'] = sorted(d.isoformat() for d in frozen_set)
            self.state['freeze_tokens'] = tokens - 1
            self.save()

        timeline = sorted(d for d in (active | frozen_set) if d <= today)
        longest = run = 0
        prev = None
        for d in timeline:
            if prev and (d - prev).days == 1:
                if d in active:
                    run += 1
            else:
                run = 1 if d in active else 0
            longest = max(longest, run)
            prev = d
        day = today if (today in active or today in frozen_set) else today - dt.timedelta(days=1)
        streak = 0
        while day in active or day in frozen_set:
            if day in active:
                streak += 1
            day -= dt.timedelta(days=1)

        recent = []
        for offset in range(6, -1, -1):
            d = today - dt.timedelta(days=offset)
            recent.append({'day': d.isoformat(), 'weekday': d.weekday(), 'seconds': rows.get(d.isoformat(), {}).get('seconds', 0)})

        active_days = len(days)
        total_up_to_today = total('', today.isoformat())
        daily_avg = (total_up_to_today / active_days) if active_days else 0.0
        first_day = min((dt.date.fromisoformat(d) for d, r in rows.items() if r['seconds'] > 0 and d <= today.isoformat()), default=None)
        calendar_days = ((today - first_day).days + 1) if first_day else 0
        calendar_avg = (total_up_to_today / calendar_days) if calendar_days else 0.0
        recent_avg = sum(d['seconds'] for d in recent) / 7
        all_seconds = sum(r['seconds'] for r in rows.values())
        all_sessions = sum(r['sessions'] for r in rows.values())
        best_seconds = best[1]['seconds']
        daily_goal = int(self.state.get('daily_goal', 7200) or 7200)

        fav_en = [int(x) for x in self.state.get('favorite_quotes_en', []) if isinstance(x, int)]
        fav_ru = [int(x) for x in self.state.get('favorite_quotes_ru', []) if isinstance(x, int)]
        total_favs = len(fav_en) + len(fav_ru)

        hm_start = week - dt.timedelta(weeks=15)
        heatmap = []
        heatmap_months = []
        prev_month = None
        for col in range(16):
            col_monday = hm_start + dt.timedelta(weeks=col)
            col_sunday = col_monday + dt.timedelta(days=6)
            col_month = col_sunday.month if col == 0 or col_monday.month != col_sunday.month else col_monday.month
            if col_month != prev_month:
                heatmap_months.append(col_month)
                prev_month = col_month
            else:
                heatmap_months.append(0)
            for row_i in range(7):
                d = col_monday + dt.timedelta(days=row_i)
                iso = d.isoformat()
                rec = rows.get(iso, {})
                sec = float(rec.get('seconds', 0) or 0)
                sess = int(rec.get('sessions', 0) or 0)
                if d > today or sec <= 0:
                    lvl = 0
                elif sec < 1800:
                    lvl = 1
                elif sec < 5400:
                    lvl = 2
                elif sec < 10800:
                    lvl = 3
                else:
                    lvl = 4
                heatmap.append({'day': iso, 'seconds': sec, 'sessions': sess, 'level': lvl, 'frozen': d in frozen_set, 'future': d > today, 'today': d == today, 'col': col, 'row': row_i})

        directions = list(self.state.get('directions', DEFAULT_DIRECTIONS))
        atlas_hours = {d: 0.0 for d in directions}
        for direction, seconds in self.db.execute('SELECT direction, seconds FROM direction_focus'):
            if direction in atlas_hours:
                atlas_hours[direction] += seconds
        max_dir_sec = max(atlas_hours.values(), default=0.0)
        dirs_1h = sum(1 for v in atlas_hours.values() if v >= 3600)
        night_unlocked = bool(self.state.get('night_sprint', False)) or float(self.state.get('night_seconds', 0.0) or 0.0) >= 600
        night_mins = min(10, int(float(self.state.get('night_seconds', 0.0) or 0.0) // 60))
        today_sec = total(today.isoformat(), today.isoformat())
        if today_sec >= daily_goal and not self.state.get('goal_reached_ever', False):
            self.state['goal_reached_ever'] = True
        goal_unlocked = bool(self.state.get('goal_reached_ever', False)) or today_sec >= daily_goal

        achievements = [
            {'id': 'first_step', 'icon': '🌱', 'unlocked': all_sessions >= 1, 'progress': min(all_sessions, 1), 'target': 1, 'unit': 'ses', 'val': min(all_sessions, 1), 'maxVal': 1},
            {'id': 'goal_today', 'icon': '🎯', 'unlocked': goal_unlocked, 'progress': daily_goal if goal_unlocked else min(int(today_sec), daily_goal), 'target': daily_goal, 'unit': 'pct', 'val': 100 if goal_unlocked else int(min(today_sec, daily_goal) * 100 // max(1, daily_goal)), 'maxVal': 100},
            {'id': 'streak_3', 'icon': '✨', 'unlocked': longest >= 3, 'progress': min(longest, 3), 'target': 3, 'unit': 'd', 'val': min(longest, 3), 'maxVal': 3},
            {'id': 'streak_7', 'icon': '🔥', 'unlocked': longest >= 7, 'progress': min(longest, 7), 'target': 7, 'unit': 'd', 'val': min(longest, 7), 'maxVal': 7},
            {'id': 'streak_14', 'icon': '🔥', 'unlocked': longest >= 14, 'progress': min(longest, 14), 'target': 14, 'unit': 'd', 'val': min(longest, 14), 'maxVal': 14},
            {'id': 'streak_30', 'icon': '☄️', 'unlocked': longest >= 30, 'progress': min(longest, 30), 'target': 30, 'unit': 'd', 'val': min(longest, 30), 'maxVal': 30},
            {'id': 'streak_60', 'icon': '🛡️', 'unlocked': longest >= 60, 'progress': min(longest, 60), 'target': 60, 'unit': 'd', 'val': min(longest, 60), 'maxVal': 60},
            {'id': 'streak_100', 'icon': '🐉', 'unlocked': longest >= 100, 'progress': min(longest, 100), 'target': 100, 'unit': 'd', 'val': min(longest, 100), 'maxVal': 100},
            {'id': 'day_2h', 'icon': '☀️', 'unlocked': best_seconds >= 7200, 'progress': min(int(best_seconds), 7200), 'target': 7200, 'unit': 'h1', 'val': round(min(best_seconds / 3600, 2.0), 1), 'maxVal': 2},
            {'id': 'day_4h', 'icon': '⚡', 'unlocked': best_seconds >= 14400, 'progress': min(int(best_seconds), 14400), 'target': 14400, 'unit': 'h1', 'val': round(min(best_seconds / 3600, 4.0), 1), 'maxVal': 4},
            {'id': 'day_6h', 'icon': '🚀', 'unlocked': best_seconds >= 21600, 'progress': min(int(best_seconds), 21600), 'target': 21600, 'unit': 'h1', 'val': round(min(best_seconds / 3600, 6.0), 1), 'maxVal': 6},
            {'id': 'day_8h', 'icon': '⚔️', 'unlocked': best_seconds >= 28800, 'progress': min(int(best_seconds), 28800), 'target': 28800, 'unit': 'h1', 'val': round(min(best_seconds / 3600, 8.0), 1), 'maxVal': 8},
            {'id': 'total_10h', 'icon': '⏱️', 'unlocked': all_seconds >= 36000, 'progress': min(int(all_seconds), 36000), 'target': 36000, 'unit': 'h', 'val': min(int(all_seconds // 3600), 10), 'maxVal': 10},
            {'id': 'total_25h', 'icon': '🧭', 'unlocked': all_seconds >= 90000, 'progress': min(int(all_seconds), 90000), 'target': 90000, 'unit': 'h', 'val': min(int(all_seconds // 3600), 25), 'maxVal': 25},
            {'id': 'total_50h', 'icon': '🎯', 'unlocked': all_seconds >= 180000, 'progress': min(int(all_seconds), 180000), 'target': 180000, 'unit': 'h', 'val': min(int(all_seconds // 3600), 50), 'maxVal': 50},
            {'id': 'total_100h', 'icon': '🏆', 'unlocked': all_seconds >= 360000, 'progress': min(int(all_seconds), 360000), 'target': 360000, 'unit': 'h', 'val': min(int(all_seconds // 3600), 100), 'maxVal': 100},
            {'id': 'total_250h', 'icon': '💎', 'unlocked': all_seconds >= 900000, 'progress': min(int(all_seconds), 900000), 'target': 900000, 'unit': 'h', 'val': min(int(all_seconds // 3600), 250), 'maxVal': 250},
            {'id': 'total_500h', 'icon': '👑', 'unlocked': all_seconds >= 1800000, 'progress': min(int(all_seconds), 1800000), 'target': 1800000, 'unit': 'h', 'val': min(int(all_seconds // 3600), 500), 'maxVal': 500},
            {'id': 'total_1000h', 'icon': '🌌', 'unlocked': all_seconds >= 3600000, 'progress': min(int(all_seconds), 3600000), 'target': 3600000, 'unit': 'h', 'val': min(int(all_seconds // 3600), 1000), 'maxVal': 1000},
            {'id': 'sessions_25', 'icon': '📦', 'unlocked': all_sessions >= 25, 'progress': min(all_sessions, 25), 'target': 25, 'unit': 'n', 'val': min(all_sessions, 25), 'maxVal': 25},
            {'id': 'sessions_100', 'icon': '🧱', 'unlocked': all_sessions >= 100, 'progress': min(all_sessions, 100), 'target': 100, 'unit': 'n', 'val': min(all_sessions, 100), 'maxVal': 100},
            {'id': 'sessions_250', 'icon': '🏛️', 'unlocked': all_sessions >= 250, 'progress': min(all_sessions, 250), 'target': 250, 'unit': 'n', 'val': min(all_sessions, 250), 'maxVal': 250},
            {'id': 'sessions_500', 'icon': '🗿', 'unlocked': all_sessions >= 500, 'progress': min(all_sessions, 500), 'target': 500, 'unit': 'n', 'val': min(all_sessions, 500), 'maxVal': 500},
            {'id': 'active_30', 'icon': '📅', 'unlocked': active_days >= 30, 'progress': min(active_days, 30), 'target': 30, 'unit': 'd', 'val': min(active_days, 30), 'maxVal': 30},
            {'id': 'active_100', 'icon': '🗓️', 'unlocked': active_days >= 100, 'progress': min(active_days, 100), 'target': 100, 'unit': 'd', 'val': min(active_days, 100), 'maxVal': 100},
            {'id': 'night_sprint', 'icon': '🌙', 'unlocked': night_unlocked, 'progress': 10 if night_unlocked else night_mins, 'target': 10, 'unit': 'm', 'val': 10 if night_unlocked else night_mins, 'maxVal': 10},
            {'id': 'dir_all_3', 'icon': '🔺', 'unlocked': dirs_1h >= 3, 'progress': min(dirs_1h, 3), 'target': 3, 'unit': 'n', 'val': min(dirs_1h, 3), 'maxVal': 3},
            {'id': 'dir_25h', 'icon': '🧠', 'unlocked': max_dir_sec >= 90000, 'progress': min(int(max_dir_sec), 90000), 'target': 90000, 'unit': 'h', 'val': min(int(max_dir_sec // 3600), 25), 'maxVal': 25},
            {'id': 'collector', 'icon': '★', 'unlocked': total_favs >= 5, 'progress': min(total_favs, 5), 'target': 5, 'unit': 'n', 'val': min(total_favs, 5), 'maxVal': 5},
            {'id': 'collector_20', 'icon': '🌟', 'unlocked': total_favs >= 20, 'progress': min(total_favs, 20), 'target': 20, 'unit': 'n', 'val': min(total_favs, 20), 'maxVal': 20},
        ]

        durations = self.state.get('durations', DEFAULT_DURATIONS)
        total_duration = durations.get(self.state['phase'], 3000)
        return dict(
            self.state,
            total=total_duration,
            durations=durations,
            focus_duration=durations.get('focus', 3000),
            short_duration=durations.get('short', 600),
            long_duration=durations.get('long', 1800),
            in_overtime=self.state.get('in_overtime', False),
            overtime=math.floor(self.state.get('overtime', 0.0)),
            overtime_mode=self.state.get('overtime_mode', True),
            breakPromptIdx=int(self.state.get('break_prompt_idx', 0) or 0),
            running=self.running,
            remaining=math.ceil(self.state['remaining']),
            today=today_sec,
            week=total(week.isoformat(), today.isoformat()),
            month=total(today.replace(day=1).isoformat(), today.isoformat()),
            all=all_seconds,
            sessions=all_sessions,
            best=best_seconds,
            bestDay=best[0],
            firstDay=first_day.isoformat() if first_day else '',
            dailyGoal=daily_goal,
            favoriteQuotesEn=fav_en,
            favoriteQuotesRu=fav_ru,
            heatmap=heatmap,
            heatmapMonths=heatmap_months,
            achievements=achievements,
            freezeTokens=int(self.state.get('freeze_tokens', 0) or 0),
            todayFrozen=today in frozen_set,
            frozenDays=sorted(d.isoformat() for d in frozen_set),
            streak=streak,
            longest=longest,
            dailyAvg=daily_avg,
            calendarAvg=calendar_avg,
            recentAvg=recent_avg,
            activeDays=active_days,
            calendarDays=calendar_days,
            recent=recent,
            directions=directions,
            atlasHours=atlas_hours,
            nickname=self.state.get('nickname', 'Focus'),
            avatar=self.state.get('avatar', 'monogram'),
            lang=self.state.get('lang', 'auto'),
            showBarQuote=bool(self.state.get('show_bar_quote', True)),
        )


def main():
    os.umask(0o077)
    folder = Path.home() / '.local/state/omarchy/better-pomodoro'
    ensure_private_dir(folder)
    lock_flags = os.O_CREAT | os.O_WRONLY | getattr(os, 'O_NOFOLLOW', 0)
    lock_fd = os.open(folder / 'engine.lock', lock_flags, 0o600)
    os.fchmod(lock_fd, 0o600)
    lock = os.fdopen(lock_fd, 'w')
    fcntl.flock(lock, fcntl.LOCK_EX)
    engine = Engine(folder)

    def shutdown(*_):
        engine.tick()
        engine.save()
        raise SystemExit

    signal.signal(signal.SIGTERM, shutdown)
    signal.signal(signal.SIGINT, shutdown)
    last_save = time.monotonic()
    next_emit = 0
    buf = b''
    try:
        while True:
            engine.tick()
            now = time.monotonic()
            if now - last_save >= 5:
                engine.save()
                last_save = now
            if now >= next_emit:
                print(json.dumps(engine.snapshot(), ensure_ascii=False), flush=True)
                next_emit = now + 1
            ready, _, _ = select.select([sys.stdin], [], [], max(0, min(0.2, next_emit - now)))
            if ready:
                chunk = os.read(sys.stdin.fileno(), 4096)
                if not chunk:
                    break
                buf += chunk
                while b'\n' in buf:
                    line, buf = buf.split(b'\n', 1)
                    engine.tick()
                    engine.command(line.decode(errors='ignore').strip())
                    next_emit = 0
    except BrokenPipeError:
        pass
    finally:
        engine.tick()
        engine.save()
        engine.db.close()


if __name__ == '__main__':
    main()
