-- Молдинг sf.* для ru.cuber.youtube.lua. Проверки без телефона.
-- Запуск из папки drafts: lua55 test-youtube.lua
-- Модель: видео с открытым меню параметров, строка скорости с числом, шторка
-- со списком скоростей от 0,25 до 8, у выбранного пункта checked.

local SPEED = 1.75
local STATE = 'video'          -- video | sheet | list
local MISSES = false           -- true: клик по пункту скорости не срабатывает
local TAPS = {}
local SAID = {}
local CLICKS = {}
local MUTE = false
local SPOKEN_MUTED = {}
local FOCUS = nil

local function bounds(l, t, r, b) return { left = l, top = t, right = r, bottom = b } end

local function mkNode(opts)
  local n = {
    id = opts.id, text = opts.text, checked = opts.checked or false,
    clickable = opts.clickable or false, b = opts.b,
  }
  n.click = function()
    CLICKS[#CLICKS + 1] = opts.name or opts.id or opts.text
    if opts.onClick then opts.onClick() end
    return true
  end
  n.parent = function() return opts.parent end
  setmetatable(n, {
    __index = function(_, k)
      if k == 'bounds' then return n.b end
      return nil
    end,
  })
  return n
end

local SPEEDS = { 0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0 }

local function speedText(v)
  local s = string.format('%.2f', v)
  s = s:gsub('0+$', ''):gsub('%.$', ''):gsub('%.', ',')
  return s
end

-- Узлы текущего состояния экрана.
local function nodes()
  if STATE == 'video' then
    local player = mkNode({ id = 'watch_player', name = 'player', b = bounds(0, 139, 1240, 1069) })
    local overflow = mkNode({ id = 'player_overflow_button', name = 'overflow',
      b = bounds(904, 146, 1072, 314), onClick = function() STATE = 'sheet' end })
    local ff = mkNode({ id = 'player_control_fast_forward_button', name = 'ff',
      b = bounds(830, 534, 970, 674) })
    local rew = mkNode({ id = 'player_control_rewind_button', name = 'rew',
      b = bounds(270, 534, 410, 674) })
    return { player, overflow, ff, rew }
  elseif STATE == 'sheet' then
    local button = mkNode({ name = 'speed_row', clickable = true,
      b = bounds(28, 1708, 1212, 1876), onClick = function() STATE = 'list' end })
    local value = mkNode({ id = 'list_item_text', text = speedText(SPEED),
      b = bounds(1011, 1761, 1093, 1824), parent = button })
    return { value }
  else
    local out = {}
    for i, v in ipairs(SPEEDS) do
      local top = 139 + (i - 1) * 168
      local label = mkNode({ id = 'list_item_text', text = speedText(v),
        checked = math.abs(v - SPEED) < 0.001, b = bounds(140, top, 340, top + 168) })
      local row = mkNode({ name = 'row ' .. speedText(v), clickable = true,
        b = bounds(0, top, 1240, top + 168), onClick = function()
          if MISSES then return end
          SPEED = v
          STATE = 'video'
        end })
      label.parent = function() return row end
      out[#out + 1] = label
    end
    return out
  end
end

sf = {
  onCommand = function(id, fn) COMMANDS[id] = fn end,
  onAppEnter = function() end,
  onAppLeave = function() end,
  onFocus = function(fn) FOCUS = fn end,
  screen = {
    find = function(q)
      if type(q) ~= 'table' or not q.id then return nil end
      for _, n in ipairs(nodes()) do
        if n.id == q.id then return n end
      end
      return nil
    end,
    findAll = function(q, limit)
      local out = {}
      for _, n in ipairs(nodes()) do
        local take = false
        if q.id then
          take = n.id == q.id
        elseif q.field == 'text' then
          -- тот же смысл, что у регулярного выражения скрипта
          take = n.text ~= nil and n.text:match('^[0-9]+[.,]?[0-9]*$') ~= nil
        end
        if take then out[#out + 1] = n end
        if limit and #out >= limit then break end
      end
      return out
    end,
    focused = function() return nil end,
  },
  touch = { tap = function(x, y) TAPS[#TAPS + 1] = { x = x, y = y } return true end },
  speak = function(t) SAID[#SAID + 1] = t; SPOKEN_MUTED[#SAID] = MUTE end,
  feedback = {
    mute = function() MUTE = true; return 7 end,
    unmute = function() MUTE = false end,
    release = function() MUTE = false end,
  },
  setTimeout = function(fn) fn() end,
  sleep = function() end,
  clock = function() return os.clock() * 1000 end,
  log = { info = function(t) print('LOG ' .. tostring(t)) end, warn = function() end, error = function() end },
  storage = { get = function() end, set = function() end, remove = function() end },
  commands = { run = function(cmd)
    if cmd == 'BACK' and (STATE == 'list' or STATE == 'sheet') then STATE = 'video' end
  end, list = function() return {} end },
}
COMMANDS = {}
_G.SF_TEST = true

local chunk, err = loadfile('ru.cuber.youtube.lua')
assert(chunk, err)
chunk()

local E = EXPORT
local fails, checks = 0, 0
local function check(ok, what)
  checks = checks + 1
  if not ok then fails = fails + 1; print('ПРОВАЛ: ' .. what) end
end

-- 1. Числа из текста, любой разделитель.
check(E.numOf('1,75') == 1.75, 'число с запятой')
check(E.numOf('1.75') == 1.75, 'число с точкой')
check(E.numOf('2') == 2, 'целое число')
check(E.numOf('360p') == nil, 'не число: 360p')
check(E.numOf(nil) == nil, 'nil это не число')

-- 2. Текст скорости для озвучки.
check(E.speedText(1.5) == '1,5', 'скорость 1,5')
check(E.speedText(2.0) == '2', 'скорость 2')
check(E.speedText(0.25) == '0,25', 'скорость 0,25')

-- 3. «Быстрее» с 1,0 ставит 1,75.
STATE, SPEED = 'video', 1.0
SAID, CLICKS, TAPS = {}, {}, {}
local v = E.changeSpeed('up')
check(math.abs((v or -1) - 1.75) < 0.001, 'быстрее даёт 1,75')
check(math.abs(SPEED - 1.75) < 0.001, 'в приложении стоит 1,75')
check(SAID[#SAID] == 'скорость 1,75', 'озвучено «скорость 1,75», а не ' .. tostring(SAID[#SAID]))
check(SPOKEN_MUTED[#SAID] == false, 'заглушка снята до фразы')
check(#CLICKS == 3, 'три нажатия: меню, строка, пункт (было ' .. #CLICKS .. ')')

-- 4. «Медленнее» с 1,75 ставит 1,0.
STATE, SPEED = 'video', 1.75
SAID = {}
v = E.changeSpeed('down')
check(math.abs((v or -1) - 1.0) < 0.001, 'медленнее даёт 1,0')
check(math.abs(SPEED - 1.0) < 0.001, 'в приложении стоит 1,0')

-- 5. «Быстрее», когда уже 1,75: ничего не жмём и говорим «уже».
STATE, SPEED = 'video', 1.75
SAID, CLICKS = {}, {}
v = E.changeSpeed('up')
check(math.abs((v or -1) - 1.75) < 0.001, 'осталось 1,75')
check(SAID[#SAID] == 'уже 1,75', 'сказано «уже 1,75», а не ' .. tostring(SAID[#SAID]))
check(#CLICKS == 2, 'пункт не нажимался, только меню и строка (было ' .. #CLICKS .. ')')

-- 6. Переключатель с 1,0 уходит на 1,75.
STATE, SPEED = 'video', 1.0
SAID = {}
v = E.changeSpeed('toggle')
check(math.abs((v or -1) - 1.75) < 0.001, 'переключатель: 1,0 -> 1,75')

-- 7. Переключатель с 1,75 уходит на 1,0.
STATE, SPEED = 'video', 1.75
SAID = {}
v = E.changeSpeed('toggle')
check(math.abs((v or -1) - 1.0) < 0.001, 'переключатель: 1,75 -> 1,0')

-- 8. Переключатель с промежуточной скорости поднимает на 1,75.
STATE, SPEED = 'video', 1.5
SAID = {}
v = E.changeSpeed('toggle')
check(math.abs((v or -1) - 1.75) < 0.001, 'переключатель: 1,5 -> 1,75')

-- 9. Перемотка вперёд нажимает штатную кнопку.
STATE, CLICKS = 'video', {}
check(E.seek(true) == true, 'перемотка вперёд получилась')
check(CLICKS[1] == 'ff', 'нажата кнопка вперёд, а не ' .. tostring(CLICKS[1]))

-- 10. Перемотка назад.
STATE, CLICKS = 'video', {}
check(E.seek(false) == true, 'перемотка назад получилась')
check(CLICKS[1] == 'rew', 'нажата кнопка назад')

-- 11. Видео не открыто: команды честно говорят об этом.
STATE = 'video'
local realFind = sf.screen.find
sf.screen.find = function() return nil end
SAID = {}
check(E.seek(true) == false, 'без видео перемотки нет')
check(SAID[1] == 'не вижу кнопки перемотки, открой видео', 'сказано про отсутствие видео')
SAID = {}
check(E.changeSpeed('toggle') == nil, 'без видео скорость не меняется')
check(SAID[1] == 'не получилось сменить скорость', 'сказано про меню')
sf.screen.find = realFind

-- 12. Все команды на месте.
check(COMMANDS.speed_toggle and COMMANDS.speed_up and COMMANDS.speed_down
  and COMMANDS.seek_forward and COMMANDS.seek_back, 'все пять команд зарегистрированы')

-- 13. Повторный жест, когда список скоростей уже открыт: сразу пункт, без меню.
STATE, SPEED = 'list', 1.75
CLICKS, SAID = {}, {}
v = E.changeSpeed('toggle')
check(math.abs((v or -1) - 1.0) < 0.001, 'скорость из уже открытого списка')
check(#CLICKS == 1 and CLICKS[1] == 'row 1',
  'нажат только пункт, без кнопки меню: ' .. table.concat(CLICKS, '|'))
check(SAID[#SAID] == 'скорость 1', 'озвучена скорость из открытого списка')

-- 14. Повторный жест, когда открыта шторка параметров: сразу строка скорости.
STATE, SPEED = 'sheet', 1.0
CLICKS, SAID = {}, {}
v = E.changeSpeed('toggle')
check(math.abs((v or -1) - 1.75) < 0.001, 'скорость из открытой шторки')
check(CLICKS[1] == 'speed_row', 'сразу нажата строка скорости: ' .. table.concat(CLICKS, '|'))

-- 15. Прмах по пункту (клик не закрыл шторку): после трёх подходов шторка всё равно
-- закрыта, а не осталась открытой, и сказано про неудачу.
MISSES, STATE, SPEED = true, 'video', 1.0
SAID, CLICKS = {}, {}
local vm = E.changeSpeed('toggle')
check(vm == nil, 'miss: скорость не сменилась')
check(STATE == 'video', 'miss: шторка НЕ осталась открытой (STATE=' .. tostring(STATE) .. ')')
check(SAID[#SAID] == 'не получилось сменить скорость',
  'miss: сказано про неудачу, было: ' .. tostring(SAID[#SAID]))
MISSES = false

-- 16. Озвучка карточек: название первым (строки с живого дерева YouTube).
-- 16.1 Обычная карточка: название в начало, длительность в конец.
local RU = [[Воспроизвести видео "6 минут 6 секунд" – на канале ""; – продолжительность: САМАЯ ВКУСНАЯ ЯИЧНИЦА с ПОМИДОРАМИ - ШАКШУКА! Выпуск №28 – Andrey Rostovskiy - 2 миллиона просмотров - 10 л. назад]]
local o = E.reformatVideoCell(RU)
check(o == [[САМАЯ ВКУСНАЯ ЯИЧНИЦА с ПОМИДОРАМИ - ШАКШУКА! Выпуск №28, 6 минут 6 секунд – Andrey Rostovskiy - 2 миллиона просмотров - 10 л. назад]],
  'карточка обычная (длительность после названия): ' .. tostring(o))
check(o and o:find('Воспроизвести', 1, true) == nil, 'карточка: без «воспроизвести»')
check(o and o:find('продолжительность', 1, true) == nil, 'карточка: без метки «продолжительность»')
check(o and o:find('на канале', 1, true) == nil, 'карточка: без вставки про канал')
check(o and o:find('№28, 6 минут', 1, true) ~= nil, 'карточка: длительность сразу после названия')
check(o and o:find('назад, 6', 1, true) == nil, 'карточка: длительность НЕ в конце')

-- 16.2 Другая обычная карточка (Rozetked): длинное тире « — » внутри названия не
-- должно резать — режем только по « – » перед каналом.
local RK = [[Воспроизвести видео "18 минут 28 секунд" – на канале ""; – продолжительность: Прощай Ray-Ban? Умные очки от Google и Samsung — топ! – Rozetked - 55 тысяч просмотров - 4 ч назад]]
check(E.reformatVideoCell(RK) == [[Прощай Ray-Ban? Умные очки от Google и Samsung — топ!, 18 минут 28 секунд – Rozetked - 55 тысяч просмотров - 4 ч назад]],
  'карточка rozetked: тире в названии не режет')

-- 16.3 Shorts: остаётся только название.
local SH = [[Воспроизвести короткое видео "Хотел помощь начать новую жизнь Жене, не получилось"]]
local o3 = E.reformatVideoCell(SH)
check(o3 == [[Хотел помощь начать новую жизнь Жене, не получилось]], 'shorts: ' .. tostring(o3))
check(o3 and o3:find('Воспроизвести', 1, true) == nil, 'shorts: без «воспроизвести»')

-- 16.4 Реальная карточка с обычным дефисом как разделителем и ролью «Кнопка»
-- (снята живьём из logcat). Граница название|канал определяется по слову просмотров,
-- а не по знаку тире, поэтому « - » внутри названия не режет ошибочно.
local D2 = [[Воспроизвести видео "9 минут 35 секунд" – на канале ""; – продолжительность: А вы знали этот ТРЮК с яйцом В КОТЛЕТЫ? Только НЕ в фарш! - УХ ТЫ,КУХНЯ и ещё 2 - 711 тысяч просмотров - 1 мес. назад Кнопка]]
check(E.reformatVideoCell(D2) == [[А вы знали этот ТРЮК с яйцом В КОТЛЕТЫ? Только НЕ в фарш!, 9 минут 35 секунд - УХ ТЫ,КУХНЯ и ещё 2 - 711 тысяч просмотров - 1 мес. назад Кнопка]],
  'живая карточка (дефис-разделитель, роль): длительность после названия')

-- 16.5 Кнопка мини-плеера без кавычек и чужие строки не трогаются.
check(E.reformatVideoCell('Воспроизвести видео') == nil, 'мини-плеер: без изменений')
check(E.reformatVideoCell('Подписаться') == nil, 'подписаться: молчим')
check(E.reformatVideoCell('Поиск') == nil, 'поиск: молчим')
check(E.reformatVideoCell('Меню "Навигатор"') == nil, 'меню: молчим')

-- 16.6 Английская система: обычная и короткая.
local EN = [[Play video "2 minutes" – on channel "X"; – duration: Hello – Ch - 1 view - 1 day ago]]
check(E.reformatVideoCell(EN) == [[Hello, 2 minutes – Ch - 1 view - 1 day ago]], 'англ обычная')
check(E.reformatVideoCell('Play short video "Title here"') == 'Title here', 'англ shorts')

-- 16.7 Числовая длительность «3:10» и карточка без слова просмотров: режем по первому
-- разделителю, длительность встаёт после названия.
local NUM = [[Воспроизвести видео "3:10" – на канале ""; – продолжительность: Ролик - 2 г. назад]]
check(E.reformatVideoCell(NUM) == [[Ролик, 3:10 - 2 г. назад]], 'числовая длительность без просмотров')

-- 16.9 Без тире « – » (одного названия) длительность встаёт в конец, не теряется.
local NOSEP = [[Воспроизвести видео "9 минут 40 секунд" – на канале ""; – продолжительность: Просто название без канала]]
check(E.reformatVideoCell(NOSEP) == [[Просто название без канала, 9 минут 40 секунд]], 'без тире: длительность в конце')

-- 16.10 Карточка без канала (сразу просмотры): граница = разделитель перед просмотрами,
-- длительность встаёт после названия, до просмотров и давности.
local NC = [[Воспроизвести видео "5 минут 30 секунд" – на канале ""; – продолжительность: Классный ролик - 1,2 млн просмотров - 3 дня назад]]
check(E.reformatVideoCell(NC) == [[Классный ролик, 5 минут 30 секунд - 1,2 млн просмотров - 3 дня назад]], 'без канала: длительность после названия')

-- 16.11 неразрывный пробел (U+00A0) у тире-разделителя перед каналом — граница всё
-- равно должна найтись (реальная карточка Airbus из logcat).
local NB = string.char(0xC2, 0xA0)
local AIR = 'Воспроизвести видео "28 минут 25 секунд" – на канале ""; – продолжительность: Здесь что-нибудь ещё работает? Airbus A380. Qantas Airways 4 ноября 2010 года.' .. NB .. '– Air Crash Investigation Игорь Зырянов - 437 тысяч просмотров - 7 мес. назад Кнопка'
local oa = E.reformatVideoCell(AIR)
check(oa == 'Здесь что-нибудь ещё работает? Airbus A380. Qantas Airways 4 ноября 2010 года., 28 минут 25 секунд – Air Crash Investigation Игорь Зырянов - 437 тысяч просмотров - 7 мес. назад Кнопка',
  'неразрывный пробел у тире: длительность после названия: ' .. tostring(oa))

-- 16.8 Хук registered и отдаёт speak только для карточки.
check(type(FOCUS) == 'function', 'onFocus зарегистрирован')
local hr = FOCUS(nil, SH)
check(type(hr) == 'table' and hr.speak == [[Хотел помощь начать новую жизнь Жене, не получилось]],
  'хук: для shorts отдаёт speak с названием')
check(FOCUS(nil, 'Поиск') == nil, 'хук: для чужой строки ничего')

print(string.format('%d проверок, провалов: %d', checks, fails))
os.exit(fails == 0 and 0 or 1)
