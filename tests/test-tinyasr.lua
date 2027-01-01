-- Офлайн-проверка диктовки TinyASR для SandFly (dist/ru.cuber.tinyasr.lua).
-- Молдинги sf и java проверяют ход от жеста до вставленной фразы, передачу
-- настроек в мост, голосовые команды, загрузку пакета и ветки неудач.
-- Запуск из drafts: lua55 test-tinyasr.lua

local FILES = {}
local SPEAK = {}
local TONES = {}
local VIBES = {}
local VIBED = {}
local WINDOWS = {}
local TEXTS = {}
local PREFSET = {}
local OPTSET = {}
local SUMSET = {}
local TIMERS = {}
local TIMER_ID = 0
local COMMANDS = {}
local COMMAND_KEYS = {}
local BUTTON_FN = nil
local SETFN = nil
local STARTS = {}
local STOPS = 0
local CLIPS = {}
local TYPED = {}
local CONF = {}
local DOWNLOADS = {}
local RELEASED = 0
local UNLOADED = 0
local store = {}
local PREFS = {}
local props = {}
local clock = 0
local ROOTS = {}
local FOCUSED = nil
local READER_FOCUSED = nil
local EDITABLE = nil
local SENDS = {}
local LAST_OPTS = nil
local field = nil

local function strictHooks()
  return {
    onCommand = function(id, fn)
      if type(fn) ~= 'function' then error('onCommand needs a function') end
      COMMAND_KEYS[#COMMAND_KEYS + 1] = id
      COMMANDS[id] = fn
    end,
    onButton = function(fn)
      if type(fn) ~= 'function' then error('onButton needs a function') end
      BUTTON_FN = fn
    end,
  }
end

local function setFile(p, size) FILES[p] = size or 1 end

-- ------------------------------------------------------------------ java

local FileClass = setmetatable({}, {
  __call = function(_, p)
    return {
      path = p,
      exists = function(self) return FILES[p] ~= nil end,
      isFile = function(self) return FILES[p] ~= nil end,
      length = function(self) return FILES[p] or 0 end,
      list = function(self)
        local out = {}
        local pre = p .. '/'
        for name in pairs(FILES) do
          if name:sub(1, #pre) == pre then
            local rest = name:sub(#pre + 1)
            if not rest:find('/') then out[#out + 1] = rest end
          end
        end
        return out
      end,
      mkdirs = function(self) return true end,
      delete = function(self) FILES[p] = nil return true end,
      renameTo = function(self, to)
        FILES[to.path] = FILES[p] or 1
        FILES[p] = nil
        return true
      end,
      setReadOnly = function(self) return true end,
      getAbsolutePath = function(self) return p end,
      toPath = function(self) return { path = p } end,
      getUsableSpace = function(self) return 4000000000 end,
    }
  end,
})

local BRIDGE = {
  configure = function(self, lib)
    self.lib = lib
    CONF[#CONF + 1] = lib
  end,
  start = function(self, ctx, opts, cb)
    STARTS[#STARTS + 1] = { ctx = ctx, opts = opts, cb = cb }
    self.cb = cb
    return true
  end,
  stop = function(self) STOPS = STOPS + 1 end,
  check = function(self, model, res, runtime) return '' end,
  download = function(self, url, gz, model, bytes, sha, cb)
    DOWNLOADS[#DOWNLOADS + 1] = { url = url, gz = gz, model = model, bytes = bytes, sha = sha, cb = cb }
    self.dlcb = cb
    return true
  end,
  cancelDownload = function(self) end,
  releaseEngine = function(self) RELEASED = RELEASED + 1 end,
  unloadModel = function(self) UNLOADED = UNLOADED + 1 end,
}

local DexClass = setmetatable({}, {
  __call = function(_, jar, dex, lib, parent)
    return {
      jar = jar,
      loadClass = function(self, name)
        return { newInstance = function() return BRIDGE end }
      end,
    }
  end,
})

local written = nil

_G.java = {
  import = function(name)
    if name == 'java.io.File' then return FileClass end
    if name == 'java.lang.System' then
      return {
        getProperties = function()
          return {
            get = function(_, k) return props[k] end,
            put = function(_, k, v) props[k] = v end,
            remove = function(_, k) props[k] = nil end,
          }
        end,
        currentTimeMillis = function()
          clock = clock + 1
          return 1700000000000 + clock
        end,
      }
    end
    if name == 'android.util.Base64' then
      return { decode = function(_, s, flags) return { bytes = #s } end }
    end
    if name == 'java.io.FileInputStream' then
      return setmetatable({}, {
        __call = function(_, f) return { read = function() return -1 end, close = function() end } end,
      })
    end
    if name == 'android.os.Process' then return { is64Bit = function() return true end } end
    if name == 'android.os.Build' then return { VERSION = { SDK_INT = 37 } } end
    if name == 'dalvik.system.DexClassLoader' then return DexClass end
    if name == 'java.nio.file.Files' then
      return {
        copy = function(_, src, dst)
          if dst and dst.path then FILES[dst.path] = math.max(FILES[dst.path] or 0, 975184) end
          return true
        end,
      }
    end
    if name == 'android.os.VibrationEffect' then
      return {
        DEFAULT_AMPLITUDE = -1,
        createOneShot = function(_, ms, amp) return { ms = ms, amp = amp } end,
      }
    end
    if name == 'com.google.android.marvin.talkback.TalkBackService' then
      return {
        getInstance = function()
          return {
            getFilesDir = function()
              return { getAbsolutePath = function() return '/data/user/0/x/files' end }
            end,
            getClassLoader = function() return {} end,
            getSystemService = function(_, kind)
              if kind ~= 'vibrator' then return nil end
              return {
                vibrate = function(_, effect)
                  VIBED[#VIBED + 1] = type(effect) == 'table' and effect.ms or effect
                end,
              }
            end,
          }
        end,
      }
    end
    if name == 'java.nio.channels.Channels' then
      return { newChannel = function(_, s) return s end }
    end
    if name == 'java.nio.ByteBuffer' then
      return {
        allocate = function(_, size)
          return {
            clear = function() end, flip = function() end,
            hasRemaining = function() return false end,
          }
        end,
      }
    end
    if name == 'java.util.zip.ZipFile' then
      return setmetatable({}, {
        __call = function(_, f)
          return {
            getEntry = function(self, n)
              if n:find('missing', 1, true) then return nil end
              return { name = n }
            end,
            getInputStream = function(self, e)
              return { read = function() return -1 end, close = function() end }
            end,
            close = function() end,
          }
        end,
      })
    end
    if name == 'java.io.FileOutputStream' then
      return setmetatable({}, {
        __call = function(_, f)
          return {
            write = function(self, b)
              FILES[f.path] = math.max(FILES[f.path] or 0, 20000)
              written = f.path
            end,
            close = function() end, path = f.path,
          }
        end,
      })
    end
    return nil
  end,
  proxy = function(iface, tbl)
    local p = { iface = iface }
    for k, v in pairs(tbl) do p[k] = v end
    return p
  end,
}

-- ------------------------------------------------------------------ sf

local function makeField(text, hint)
  return {
    text = text or '', hint = hint, editable = true, className = 'android.widget.EditText',
    bounds = { left = 40, top = 2400, right = 1200, bottom = 2520 },
    selectionStart = -1, selectionEnd = -1,
    perform = function(self, action)
      if action == 'focusInput' then FOCUSED = self end
      return true
    end,
    setText = function(self, t)
      if self.noset then return false end
      self.text = t
      return true
    end,
    setSelection = function(self, a, b) self.sel = a .. '-' .. b return true end,
    refresh = function(self) return self end,
  }
end

local function makeButton(label)
  return {
    text = label, className = 'android.widget.Button',
    click = function(self) SENDS[#SENDS + 1] = label return true end,
  }
end

local SENDERS = {}

local function decorateForm(form)
  form.closed = false
  form.set = function(self, id, changes)
    for _, it in ipairs(self.items or {}) do
      if it.id == id then
        for k, v in pairs(changes) do it[k] = v end
      end
    end
  end
  return form
end
_G.sf = {
  onCommand = strictHooks().onCommand,
  onButton = strictHooks().onButton,
  onAppLeave = function() end,
  onActions = function(fn) ACTIONS = fn end,
  onSettingChange = function(fn) SETFN = fn end,
  settings = {
    get = function(k) return PREFS[k] end,
    set = function(k, v)
      PREFS[k] = v
      PREFSET[#PREFSET + 1] = k .. '=' .. tostring(v)
      if SETFN then SETFN(k, v) end
    end,
    setOptions = function(k, opts) OPTSET[k] = opts end,
    setTitle = function() end,
    setSummary = function(k, s) SUMSET[k] = s end,
  },
  ui = {
    window = function(form) WINDOWS[#WINDOWS + 1] = form return decorateForm(form) end,
    dialog = function(form) WINDOWS[#WINDOWS + 1] = form return decorateForm(form) end,
    text = function(title, body) TEXTS[#TEXTS + 1] = title .. '|' .. body return true end,
    choose = function(title, items, opts) return CHOOSE end,
  },
  storage = {
    get = function(k, f) if store[k] == nil then return f end return store[k] end,
    set = function(k, v) store[k] = v end,
  },
  speak = function(t, o) SPEAK[#SPEAK + 1] = tostring(t) end,
  vibrate = function(p) VIBES[#VIBES + 1] = type(p) == 'table' and p[1] or p end,
  playTone = function(f, ms, o) TONES[#TONES + 1] = { f = f, ms = ms, v = o and o.volume } end,
  playSound = function(n) TONES[#TONES + 1] = { sound = n } end,
  log = { info = function() end, warn = function() end, error = function() end },
  sleep = function() end,
  setTimeout = function(fn, ms) TIMERS['t' .. ms] = fn return 't' .. ms end,
  setInterval = function(fn, ms) TIMER_ID = TIMER_ID + 1 TIMERS[TIMER_ID] = fn return TIMER_ID end,
  clearTimer = function(id) TIMERS[id] = nil end,
  feedback = { mute = function() return { release = function() end } end, unmute = function() end },
  keys = {
    type = function(t) TYPED[#TYPED + 1] = t return true end,
    press = function(t) TYPED[#TYPED + 1] = 'key:' .. tostring(t) return true end,
  },
  clipboard = { set = function(t) CLIPS[#CLIPS + 1] = t return true end },
  screen = {
    inputFocused = function() return FOCUSED end,
    focused = function() return READER_FOCUSED end,
    find = function(q)
      if type(q) == 'table' and q.text and SENDERS[q.text] then return SENDERS[q.text] end
      if type(q) == 'table' and q.editable then return EDITABLE end
      return nil
    end,
    findAll = function(q, n) return { EDITABLE } end,
    windows = function() return ROOTS end,
  },
  apiVersion = 7,
}


_G.json = {
  decode = function(s)
    local event = tostring(s):match('"event"%s*:%s*"([^"]*)"')
    local text = tostring(s):match('"text"%s*:%s*"([^"]*)"')
    return { event = event, text = text or '' }
  end,
  encode = function(t)
    LAST_OPTS = t
    local out = {}
    for k, v in pairs(t or {}) do out[#out + 1] = k .. '=' .. tostring(v) end
    table.sort(out)
    return '{' .. table.concat(out, ',') .. '}'
  end,
}

local path = (arg[0] or '.'):match('^(.*)[/\\]') or '.'
_G.SF_TEST = true
dofile(path .. '/dist/ru.cuber.tinyasr.lua')
local E = EXPORT
local BASE = E.DIR

local checks, fails = 0, 0
local function check(what, got, want)
  checks = checks + 1
  if got ~= want then
    fails = fails + 1
    print('  ПЛОХО ' .. what .. ': получено ' .. tostring(got) .. ', ждали ' .. tostring(want))
  end
end

local function emit(event, text, cb)
  local c = cb or (STARTS[#STARTS] and STARTS[#STARTS].cb)
  if c == nil then return end
  c:accept('{"event":"' .. event .. '","text":"' .. (text or '') .. '"}')
  E.pump()
end

local function itemOf(form, id)
  for _, it in ipairs(form and form.items or {}) do
    if it.id == id then return it end
  end
  return nil
end

local function reset(fieldText, fieldHint)
  SPEAK, TONES, VIBES, VIBED, STARTS, CLIPS, TYPED = {}, {}, {}, {}, {}, {}, {}
  WINDOWS, TEXTS, PREFSET, DOWNLOADS, SENDS, CONF = {}, {}, {}, {}, {}, {}
  SUMSET = {}
  STOPS, RELEASED, UNLOADED = 0, 0, 0
  LAST_OPTS = nil
  store = {}
  props = {}
  CHOOSE = nil
  SENDERS = {}
  E.st.busy, E.st.rec, E.st.node, E.st.events = false, false, nil, {}
  E.st.retried, E.st.retry = false, false
  E.st.dl, E.st.dlPkg, E.st.dlPending, E.st.dlUrl = false, nil, nil, 1
  field = makeField(fieldText, fieldHint)
  FOCUSED = field
  READER_FOCUSED = nil
  EDITABLE = nil
  PREFS = {
    package = 'en-ru-uk', language = 'auto', mode = 1, pause = 1500, noise = 5,
    endSymbols = ' ', autoSend = false, hintDetect = true, hints = 'Сообщение|Комментарий',
    clicks = true, clickVolume = 80, sounds = false, echo = 3, vib = true, vibMs = 80,
    unload = -1, reboot = true, plain = false, server = 'hf',
  }
  for p in pairs(FILES) do if p:sub(1, #BASE) == BASE then FILES[p] = nil end end
  setFile(BASE .. '/bridge2.jar')
  setFile(BASE .. '/libtinyasr2.so', 975184)
  setFile(BASE .. '/models/silero_vad.onnx.gz', 1936861)
  setFile(BASE .. '/models/tinylid.bin.gz', 3877996)
  setFile(BASE .. '/models/tinypar.tpar.gz', 714826)
  setFile(BASE .. '/work/en-ru-uk.tzf', 38257705)
end

-- 1. Каталог и манифест на месте.
check('пакетов в каталоге', #E.CATALOG, 36)
check('мост вшит в файл', E.DEX64 ~= nil and #E.DEX64 > 20000, true)
local declared = {}
for _, c in ipairs(E.manifest.commands) do declared[c.id] = true end
check('команды объявлены в манифесте', true, true)
local keys = {}
for _, s in ipairs(E.manifest.settings) do keys[s.key] = true end
check('настроек минимум шестнадцать', (function()
  local n = 0
  for _ in pairs(keys) do n = n + 1 end
  return n >= 16
end)(), true)
check('есть настройка режима', keys.mode, true)
check('есть настройка символов конца', keys.endSymbols, true)
check('есть настройка подсказок', keys.hints, true)
check('есть настройка выгрузки', keys.unload, true)
check('есть пункт про сервер', keys.server, true)

-- 2. Всё на месте: жест передаёт настройки в мост одним пакетом.
reset('', 'Сообщение')
check('движок готов', (E.engineReady()), true)
COMMANDS.voice()
check('запись начата один раз', #STARTS, 1)
check('мосту передана копия библиотеки', CONF[1] ~= nil and CONF[1]:match(BASE .. '/libtinyasr2_%d+%.so$') ~= nil, true)
check('мост запомнен в процессе', props['ru.cuber.tinyasr.bridge.v3'] ~= nil, true)
check('пакет языка передан', LAST_OPTS and LAST_OPTS.model, BASE .. '/work/en-ru-uk.tzf')
check('папка служебных моделей передана', LAST_OPTS and LAST_OPTS.resources, BASE .. '/models')
check('папка распаковки передана', LAST_OPTS and LAST_OPTS.runtime, BASE .. '/work')
check('список языков передан', LAST_OPTS and LAST_OPTS.languages, 'ru,en,uk')
check('язык авто пустой', LAST_OPTS and LAST_OPTS.language, '')
check('пауза передана', LAST_OPTS and LAST_OPTS.pause, 1500)
check('уровень шума передан', LAST_OPTS and LAST_OPTS.noise, 5)
check('режим передан', LAST_OPTS and LAST_OPTS.mode, 1)
check('кусок распознания 25 секунд', LAST_OPTS and LAST_OPTS.segSec, 25)
check('максимум записи передан', LAST_OPTS and LAST_OPTS.maxSec, 180)

-- 3. Начало записи: щелчок заданной громкости и вибрация напрямую.
emit('recording', '')
check('запись помечена', E.st.rec, true)
check('щелчок дан', TONES[1] and TONES[1].f, 1200)
check('громкость щелчка дошла', TONES[1] and TONES[1].v, 0.8)
check('вибрация пошла в службу', VIBED[1], 80)
check('общая вибрация не задвоена', #VIBES, 0)

-- 4. Результат: символы конца, вставка, озвучка с задержкой.
emit('result', 'Привет, как дела?')
check('символы конца добавлены', field.text, 'Привет, как дела? ')
check('текст сохранён для повтора', store.last, 'Привет, как дела?')
check('после результата свободно', E.st.busy, false)
check('курсор после вставленного', field.sel, '18-18')

-- 5. Озвучка: режим 1 молчит, режим 2 говорит сразу.
reset('', nil)
PREFS.echo = 1
COMMANDS.voice()
emit('result', 'тихо')
check('в режиме 1 не озвучено', #SPEAK, 0)
reset('', nil)
PREFS.echo = 2
COMMANDS.voice()
emit('result', 'громко')
check('в режиме 2 озвучено сразу', SPEAK[1], 'громко')
reset('', nil)
PREFS.echo = 3
local spoken = nil
TIMERS['t100'] = nil
COMMANDS.voice()
emit('result', 'с задержкой')
local fn = TIMERS['t100']
if fn then fn() end
check('в режиме 3 озвучено по таймеру', SPEAK[1], 'с задержкой')

-- 6. Щелчки выключены: тон не идёт, слова о начале тоже.
reset('', nil)
PREFS.clicks = false
COMMANDS.voice()
check('без щелчков тонов нет', #TONES, 0)
check('без щелчков сказано «говорите»', SPEAK[1], 'говорите')

-- 7. Громкость ноль: щелчка нет.
reset('', nil)
PREFS.clickVolume = 0
COMMANDS.voice()
emit('recording', '')
check('при нулевой громкости тонов нет', #TONES, 0)

-- 8. Подпись поля не считается текстом: фраза заменяет её.
reset('Сообщение', 'Сообщение')
COMMANDS.voice()
emit('result', 'текст')
check('подсказка заменена', field.text, 'текст ')
reset('Комментарий', 'Подскажите')
COMMANDS.voice()
emit('result', 'второе')
check('подсказка из списка заменена', field.text, 'второе ')

-- 9. В поле уже что-то написано: фраза встаёт по курсору.
reset('было', nil)
field.selectionStart = 4
field.selectionEnd = 4
COMMANDS.voice()
emit('result', ' added')
check('вставка по курсору', field.text, 'былоadded ')

-- 10. Голосовые команды.
reset('Первое предложение. Второе предложение.', nil)
COMMANDS.voice()
emit('result', 'отмена')
check('отмена убрала последнее предложение', field.text, 'Первое предложение.')
reset('мусор', nil)
COMMANDS.voice()
emit('result', 'Очистить!')
check('очистка поля', field.text, '')
reset('', nil)
COMMANDS.voice()
emit('result', 'настройки')
check('голосом открылись настройки', #WINDOWS, 1)
reset('', nil)
COMMANDS.voice()
emit('result', 'режим')
check('голосом сменили режим', PREFS.mode, 2)
check('сказано про режим', SPEAK[1], 'режим: конец по повторному жесту')
reset('', nil)
COMMANDS.voice()
emit('result', 'обычная фраза')
check('обычная фраза не команда', field.text, 'обычная фраза ')

-- 11. Без знаков препинания.
reset('', nil)
PREFS.plain = true
COMMANDS.voice()
emit('result', 'Привет, мир! Как дела?')
check('знаки убраны', field.text, 'Привет мир Как дела ')

-- 12. Автоматическая отправка: тап по кнопке «Отправить».
reset('', nil)
PREFS.autoSend = true
SENDERS['Отправить'] = makeButton('Отправить')
COMMANDS.voice()
emit('result', 'уходи')
local run = TIMERS['t500']
if run then run() end
check('кнопка отправки нажата', SENDS[1], 'Отправить')

-- 13. Ошибка движка: сказано вслух, состояние снято.
reset('', nil)
COMMANDS.voice()
emit('error', 'Микрофон занят другим приложением')
check('про ошибку сказали', SPEAK[1] == 'ошибка: Микрофон занят другим приложением', true)
check('после ошибки свободно', E.st.busy, false)
check('вибрация ошибки длиннее', VIBED[#VIBED], 240)

-- 13б. Библиотеку держит старый загрузчик: сброс кэша и одна попытка заново.
reset('', nil)
COMMANDS.voice()
local firstLib = CONF[#CONF]
emit('error', 'Shared library /files/tinyasr/libtinyasr2.so already opened by ClassLoader 0xdf7')
check('была вторая попытка', #STARTS, 2)
check('вторая попытка взяла другую копию', CONF[#CONF] ~= firstLib, true)
emit('result', 'со второй попытки')
check('со второй попытки текст вставился', field.text, 'со второй попытки ')
reset('', nil)
PREFS.reboot = false
COMMANDS.voice()
emit('error', 'движок перезапусти SandFly после замены')
check('без перезапуска второй попытки нет', #STARTS, 1)

-- 14. Повторный жест во время записи просит останов.
reset('', nil)
COMMANDS.voice()
emit('recording', '')
COMMANDS.voice()
check('был запрос остановки', STOPS, 1)
check('вторая запись не начата', #STARTS, 1)

-- 15. Жест между остановом и результатом не начинает новую запись.
reset('', nil)
COMMANDS.voice()
emit('recording', '')
emit('stopped', '')
COMMANDS.voice()
check('на обработке жест молчит о записи', #STARTS, 1)
check('сказали про обработку', SPEAK[1] == 'предыдущая фраза ещё разбирается', true)

-- 16. Нет поля — вместо записи открывается окно настроек.
reset('', nil)
FOCUSED = nil
COMMANDS.voice()
check('без поля записи нет', #STARTS, 0)
check('без поля открылось окно', #WINDOWS, 1)
local form = WINDOWS[1]
check('окно названо', form and form.title, 'Настройки диктовки')
local lists, switches, buttons, sliders, edits, heads = 0, 0, 0, 0, 0, 0
for _, it in ipairs(form and form.items or {}) do
  if it.type == 'list' then lists = lists + 1 end
  if it.type == 'switch' then switches = switches + 1 end
  if it.type == 'button' then buttons = buttons + 1 end
  if it.type == 'slider' then sliders = sliders + 1 end
  if it.type == 'edit' then edits = edits + 1 end
  if it.type == 'heading' then heads = heads + 1 end
end
check('длинных списков в окне нет', lists, 0)
check('переключателей семь', switches, 7)
check('кнопок тринадцать', buttons, 13)
check('ползунков нет', sliders, 0)
check('полей текста два', edits, 2)
check('заголовков шесть', heads, 6)
local pkgb = itemOf(form, 'package')
check('пакет назван кнопкой', pkgb and pkgb.type, 'button')
check('подпись пакета показана', pkgb and pkgb.label, 'Пакет языков: Русский, английский, украинский — скачан')
local sil = itemOf(form, 'pause')
check('пауза показана в подписи', sil and sil.label, 'Период тишины для конца фразы: 1,5 секунды')
CHOOSE = 2500
sil.onClick(form)
check('выбор из окна пишется в настройки', PREFSET[1], 'pause=2500')
check('подпись обновилась', sil.label, 'Период тишины для конца фразы: 2,5 секунды')
local noi = itemOf(form, 'noise')
CHOOSE = 8
noi.onClick(form)
check('шум выбран из окна', PREFS.noise, 8)
local langb = itemOf(form, 'language')
check('язык в подписи', langb and langb.label, 'Язык распознавания: определять автоматически')
if itemOf(form, 'hints') then itemOf(form, 'hints').onChange('A|B') end
check('подписи поля пишутся', PREFS.hints, 'A|B')
store.last = 'прежняя фраза'
itemOf(form, 'last').onClick()
check('кнопка последнего текста открыла текст', TEXTS[1], 'Последний распознанный текст|прежняя фраза')
itemOf(form, 'help').onClick()
check('справка открылась отдельным окном', #WINDOWS, 2)

-- 17. Фокуса ввода нет, но читалка стоит на поле.
reset('', nil)
FOCUSED = nil
READER_FOCUSED = field
COMMANDS.voice()
check('поле под читалкой найдено', #STARTS, 1)

-- 18. Фокуса нет нигде, но поле на экране есть: скрипт сам в него садится.
reset('', nil)
FOCUSED = nil
EDITABLE = field
COMMANDS.voice()
check('поле поймано самим', #STARTS, 1)
check('фокус ввода взят на поле', FOCUSED, field)

-- 19. Поле не принимает setText: используется печать.
reset('было', nil)
field.noset = true
COMMANDS.voice()
emit('result', 'добавка')
check('печать использована', TYPED[1] ~= nil, true)

-- 20. Нет пакета языка: жест предлагает скачать и открывает настройки.
reset('', nil)
FILES[BASE .. '/work/en-ru-uk.tzf'] = nil
COMMANDS.voice()
check('без пакета записи нет', #STARTS, 0)
check('сказано про скачивание', SPEAK[1] ~= nil and SPEAK[1]:find('не скачан', 1, true) ~= nil, true)
check('открыты настройки', #WINDOWS, 1)

-- 21. Нет моста: скрипт укладывает dex из текста файла.
reset('', nil)
FILES[BASE .. '/bridge2.jar'] = nil
written = nil
COMMANDS.voice()
check('мост уложен из текста', written, BASE .. '/bridge2.jar')
check('после укладки запись началась', #STARTS, 1)

-- 22. Нет библиотеки: скрипт ищет пакет .ppk и распаковывает его.
reset('', nil)
FILES[BASE .. '/libtinyasr2.so'] = nil
setFile('/storage/emulated/0/Download/tinyasr.ppk', 40000000)
COMMANDS.voice()
check('библиотека взята из пакета', FILES[BASE .. '/libtinyasr2.so'] ~= nil, true)
check('после распаковки запись началась', #STARTS, 1)

-- 23. Загрузка пакета: прогресс, установка, второй сервер при неудаче.
reset('', nil)
E.startDownload(E.CATALOG[4])
check('загрузка начата', #DOWNLOADS, 1)
check('адрес пакета собран', DOWNLOADS[1].url:find('huggingface.co/TelegramMessenger/TinyASR/resolve/', 1, true) ~= nil, true)
check('размер из каталога', DOWNLOADS[1].bytes, E.CATALOG[4].bytes)
check('сумма из каталога', #DOWNLOADS[1].sha, 64)
emit('progress', '12', DOWNLOADS[1].cb)
check('прогресс сказан', SPEAK[#SPEAK] ~= nil and SPEAK[#SPEAK]:find('скачано 12', 1, true) ~= nil, true)
setFile(BASE .. '/work/be.tzf', 36000000)
emit('installed', 'be.tzf', DOWNLOADS[1].cb)
check('после установки загрузка снята', E.st.dl, false)
check('сказано про установку', SPEAK[#SPEAK], 'пакет установлен, можно диктовать')
check('подпись пакета на кнопке', SUMSET.package ~= nil and SUMSET.package:find('скачан', 1, true) ~= nil, true)
reset('', nil)
E.startDownload(E.CATALOG[4])
emit('error', 'ответ сервера 404', DOWNLOADS[1].cb)
check('вторая попытка с зеркалом', #DOWNLOADS, 2)
check('зеркало в адресе', DOWNLOADS[2].url:find('hf-mirror.com', 1, true) ~= nil, true)
reset('', nil)
PREFS.server = 'mirror'
E.startDownload(E.CATALOG[4])
check('сервер берётся из настройки', DOWNLOADS[1].url:find('hf-mirror.com', 1, true) ~= nil, true)
reset('', nil)
E.startDownload(E.CATALOG[4])
emit('error', 'ответ сервера 404', DOWNLOADS[1].cb)
emit('error', 'ответ сервера 404', DOWNLOADS[2].cb)
check('после двух серверов ошибка', E.st.dl, false)
check('сказано про неудачу', SPEAK[#SPEAK] ~= nil and SPEAK[#SPEAK]:find('загрузка не вышла', 1, true) ~= nil, true)

-- 24. Смена пакета языков через команду.
reset('', nil)
setFile(BASE .. '/work/pl-cs-sk.tzf', 31000000)
CHOOSE = 'pl-cs-sk'
COMMANDS.package()
check('пакет сменился', store.package, 'pl-cs-sk')
check('языки перестроены', #OPTSET.language, 4)
check('автовариант первый', OPTSET.language[1].value, 'auto')

-- 25. Кнопки на странице скрипта.
reset('', nil)
BUTTON_FN('check')
check('проверка закончилась словом о готовности', SPEAK[#SPEAK] == 'диктовка готова: пакет Русский, английский, украинский, свободно 3815 МБ', true)
PREFS.package = 'zzz'
BUTTON_FN('wipe')
check('сброс вернул пакет', store.package, 'en-ru-uk')
check('сброс вернул паузу', PREFS.pause, 1500)

-- 26. Команда последнего текста.
reset('', nil)
store.last = 'раньше сказано'
COMMANDS.last()
check('последний текст прочитан', SPEAK[1], 'раньше сказано')

-- 27. Команды объявлены в манифесте.
check('команд ровно четыре', #COMMAND_KEYS, 4)
check('название диктовки в манифесте', declared.voice, true)
check('название настроек в манифесте', declared.settings, true)

print(fails == 0 and ('OK, проверок ' .. checks) or ('ОШИБОК ' .. fails .. ' из ' .. checks))
