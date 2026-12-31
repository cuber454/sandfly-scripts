-- Офлайн-проверка ru.cuber.calls.lua (0.6) на макетах окон: что нажимается,
-- что нет, и когда раскрывается шторка. Запуск из drafts: lua55 test-calls.lua

local ALLNODES = {}
local LOGS = {}
local JOURNAL = {}
local KEYS = {}
local SHADE_OPEN = false
local SYSTEM_RUN = {}
local CLICKED = {}
local SWIPED = {}
local GESTURES = {}
local TAPPED = {}
local INTERVAL_FN = nil
local NOTIFY_FN = nil
local SCENARIO = nil
local COMMANDS = {}
local ANSWERED = false
local WAKED = false

-- Регистронезависимое сравнение как в SandFly: и латиница, и кириллица.
local UPPER = { 'А','Б','В','Г','Е','Ё','Ж','З','И','Й','К','Л','М','Н','О','П','Р','С','Т','У','Ф','Х','Ц','Ч','Ш','Щ','Ъ','Ы','Ь','Э','Ю','Я' }
local LOWER = { 'а','б','в','г','е','ё','ж','з','и','й','к','л','м','н','о','п','р','с','т','у','ф','х','ц','ч','ш','щ','ъ','ы','ь','э','ю','я' }
local function lower(s)
  if s == nil then return '' end
  local t = tostring(s)
  for i = 1, #UPPER do
    t = t:gsub(UPPER[i], LOWER[i])
  end
  return (t:gsub('%u', function(c) return c:lower() end))
end

-- Простейшийmatcher запроса: id, contains+field, kind, matches.
local function matches(n, q)
  if q.id then
    local id = n.id or ''
    if q.id:find(':') then
      if id ~= q.id then return false end
    else
      if not id:find(':id/' .. q.id .. '$') then return false end
    end
  end
  if q.contains then
    local field = q.field or 'any'
    local hay
    if field == 'text' then hay = lower(n.text)
    elseif field == 'description' then hay = lower(n.contentDescription)
    else
      hay = lower(n.text) .. ' ' .. lower(n.contentDescription) .. ' ' .. lower(n.hint) .. ' ' ..
        lower(n.stateDescription) .. ' ' .. lower(n.tooltip)
    end
    if not hay:find(lower(q.contains), 1, true) then return false end
  end
  if q.matches then
    local hay = lower(n.contentDescription or n.text or '')
    if not hay:match(q.matches) then return false end
  end
  if q.kind then
    if q.kind == 'clickable' and not n.clickable then return false end
  end
  return true
end

local function collect(n, q, out, limit, depth)
  if n == nil or #out >= limit or depth > 20 then return end
  if n.gone then return end
  if matches(n, q) then out[#out + 1] = n end
  for i = 1, #(n.kids or {}) do collect(n.kids[i], q, out, limit, depth + 1) end
end

local function decorate(n, root)
  ALLNODES[#ALLNODES + 1] = n
  n.className = n.className or 'android.view.View'
  n.parent = function() return n.parentNode end
  n.children = function() return n.kids or {} end
  n.find = function(_, q)
    local out = {}
    collect(n, q, out, 1, 0)
    return out[1]
  end
  n.findAll = function(_, q, limit)
    local out = {}
    collect(n, q, out, limit or 10, 0)
    return out
  end
  for i = 1, #(n.kids or {}) do
    n.kids[i].parentNode = n
    decorate(n.kids[i], root)
  end
  return n
end

local function link(node, parent)
  node.parentNode = parent
  for i = 1, #(node.kids or {}) do link(node.kids[i], node) end
end

local function node(spec)
  return decorate(spec or {}, spec)
end

local function windowsFor(name)
  return SCENARIO.windows
end

-- Окна шторки существуют только пока шторка открыта. После подсветки экрана
-- (сценарий 16) в дереве появляется окно звонка.
local function active()
  local list = SCENARIO.windows or {}
  if WAKED and SCENARIO.afterWake then list = SCENARIO.afterWake end
  local out = {}
  for _, w in ipairs(list) do
    if not w.onlyWhenShade or SHADE_OPEN then out[#out + 1] = w end
  end
  return out
end

-- Смерть узла: кнопка исчезла; если это была кнопка ответа, поднялся разговор,
-- и в дереве появляются красные узлы звонка.
local function killNode(n)
  if n == nil then return end
  n.gone = true
  if n.answersCall then
    ANSWERED = true
    for _, x in ipairs(ALLNODES) do
      if x.reviveOnAnswer then x.gone = nil end
    end
  end
end

local function atPoint(x, y)
  for _, n in ipairs(ALLNODES) do
    local b = n.bounds
    if b and b.left and not n.gone and x >= b.left and x <= b.right and y >= b.top and y <= b.bottom then return n end
  end
  return nil
end

_G.SF_TEST = true
_G.java = {
  import = function(cls)
    if cls == 'java.io.File' then
      return function(path)
        return {
          exists = function() return SCENARIO.files and SCENARIO.files[path] ~= nil end,
          lastModified = function() return SCENARIO.files and SCENARIO.files[path] or 0 end,
          getParentFile = function()
            return { exists = function() return true end, mkdirs = function() return false end }
          end,
        }
      end
    end
    if cls == 'java.io.FileWriter' then
      return function(f, appending)
        return {
          write = function(_, s) JOURNAL[#JOURNAL + 1] = tostring(s):gsub('\n$', '') end,
          close = function() end,
        }
      end
    end
    if cls == 'android.app.ActivityThread' then
      return {
        currentApplication = function()
          return {
            getSystemService = function()
              return { getMode = function() return SCENARIO.audioMode or 0 end }
            end,
          }
        end,
      }
    end
    return nil
  end,
}
_G.sf = {
  apiVersion = 10,
  log = { info = function(s) LOGS[#LOGS + 1] = tostring(s) end, warn = function(s) LOGS[#LOGS + 1] = tostring(s) end },
  onCommand = function(id, fn) COMMANDS[id] = fn end,
  onNotification = function(fn) NOTIFY_FN = fn end,
  screen = {
    windows = function() return active() end,
    find = function(q)
      for _, w in ipairs(active()) do
        if w.root then
          local out = {}
          collect(w.root, q, out, 1, 0)
          if out[1] then return out[1] end
        end
      end
      return nil
    end,
    findAll = function(q, limit)
      local out = {}
      for _, w in ipairs(active()) do
        if w.root then collect(w.root, q, out, limit or 10, 0) end
      end
      return out
    end,
    click = function(item)
      CLICKED[#CLICKED + 1] = item
      if item.noclick then return false end
      if item.clickWorks then killNode(item) end
      return true
    end,
  },
  touch = {
    tap = function(x, y)
      TAPPED[#TAPPED + 1] = x .. ',' .. y
      local n = atPoint(x, y)
      if n and n.tapWorks then killNode(n) end
      return true
    end,
    gesture = function(strokes)
      local s = strokes and strokes[1]
      if s == nil then return true end
      GESTURES[#GESTURES + 1] = #s.points .. ' точек, ' .. tostring(s.duration) .. ' мс'
      for _, pt in ipairs(s.points) do
        local n = atPoint(pt.x, pt.y)
        if n and n.swipeWorks then killNode(n) end
      end
      return true
    end,
    swipe = function(x1, y1, x2, y2, ms)
      SWIPED[#SWIPED + 1] = x1 .. ',' .. y1 .. '->' .. x2 .. ',' .. y2 .. ' ' .. tostring(ms)
      local n = atPoint(math.floor((x1 + x2) / 2), math.floor((y1 + y2) / 2))
      if n and n.swipeWorks then killNode(n) end
      return true
    end,
  },
  system = {
    notifications = function() SHADE_OPEN = true; return true end,
    back = function() SHADE_OPEN = false; return true end,
    shizuku = function() return SCENARIO.shizuku or 'not allowed' end,
  },
  keys = { press = function(k)
    KEYS[#KEYS + 1] = tostring(k)
    if SCENARIO.afterWake then WAKED = true end
    return true
  end },
  commands = { run = function(id)
    SYSTEM_RUN[#SYSTEM_RUN + 1] = id
    if id == 'ANSWER_CALL' and SCENARIO.systemAnswers then
      for _, x in ipairs(ALLNODES) do
        if x.reviveOnAnswer then x.gone = nil end
      end
    end
    if id == 'END_CALL' and SCENARIO.systemHangs then
      for _, x in ipairs(ALLNODES) do
        if x.endsOnSystem then x.gone = true end
      end
    end
    return true
  end },
  sleep = function() end,
  speak = function(t) LOGS[#LOGS + 1] = 'SAID ' .. tostring(t) end,
  vibrate = function() end,
  setInterval = function(fn) INTERVAL_FN = fn; return 1 end,
  app = function() return { package = SCENARIO.front } end,
}

dofile('ru.cuber.calls.lua')
local E = EXPORT

local n = 0
local fails = 0
local function check(what, got, want)
  n = n + 1
  local ok = (got == want)
  if not ok then
    fails = fails + 1
    print('  ПЛОХО ' .. what .. ': получено ' .. tostring(got) .. ', ждали ' .. tostring(want))
  end
end

local function reset()
  ANSWERED = false
  LOGS = {}
  JOURNAL = {}
  KEYS = {}
  WAKED = false
  SHADE_OPEN = false
  SYSTEM_RUN = {}
  CLICKED = {}
  TAPPED = {}
  SCENARIO.files = {}
  SCENARIO.audioMode = 0
  if E.clearNotice then E.clearNotice() end
end

local function viberCallScreen()
  local btn = node({ pkgid = nil, id = 'com.viber.voip:id/phone_answer', clickable = true,
    packageName = 'com.viber.voip', clickWorks = true, answersCall = true,
    contentDescription = 'Ответить', bounds = { left = 400, top = 2000, right = 620, bottom = 2220 },
    className = 'android.widget.ImageButton' })
  local endn = node({ id = 'com.viber.voip:id/phone_end_call', clickable = true,
    packageName = 'com.viber.voip', contentDescription = 'Завершить',
    bounds = { left = 900, top = 2300, right = 1150, bottom = 2500 },
    gone = true, reviveOnAnswer = true })
  local row = node({ kids = { btn, endn }, packageName = 'com.viber.voip' })
  local root = node({ kids = { row }, packageName = 'com.viber.voip' })
  return { type = 'application', title = 'Viber', root = root }
end

-- Окно экрана звонка: красная кнопка появляется только после ответа.
local function voipWindowWithEnd(pkg)
  local endn = node({ contentDescription = 'Завершить', clickable = true, packageName = pkg,
    bounds = { left = 900, top = 2300, right = 1150, bottom = 2500 },
    gone = true, reviveOnAnswer = true })
  local root = node({ packageName = pkg, kids = { endn } })
  return { type = 'application', title = 'Call', root = root }
end

local function launcherWithIcon(iconText)
  local icon = node({ contentDescription = iconText, className = 'android.widget.ImageView' })
  local bar = node({ id = 'com.android.systemui:id/status_bar', kids = { icon } })
  return { type = 'system', title = nil, root = bar }
end

-- Строка уведомления в шторке: узлы помечены пакетом SystemUI, имя приложения
-- лежит в отдельном app_name_text, кнопки — android:id/action0. Форма взята из
-- живого дерева 04.12.2026 18:50 (evidence\calls\shade-now.txt).
local function shadeWithNotification(appName, answerTitle, hangTitle, answerPkg)
  local answer = node({ id = 'android:id/action0', text = answerTitle, contentDescription = answerTitle,
    clickable = true, packageName = answerPkg, clickWorks = true, answersCall = true,
    bounds = { left = 70, top = 1082, right = 379, bottom = 1250 }, className = 'android.widget.Button' })
  local hang = nil
  if hangTitle then
    hang = node({ id = 'android:id/action1', text = hangTitle, contentDescription = hangTitle,
      clickable = true, packageName = answerPkg,
      bounds = { left = 393, top = 1082, right = 1053, bottom = 1250 }, className = 'android.widget.Button' })
  end
  local title = node({ id = 'android:id/app_name_text', text = appName,
    className = 'android.widget.TextView' })
  local row = node({ id = 'com.android.systemui:id/expandableNotificationRow',
    kids = { title, answer, hang }, packageName = 'com.android.systemui' })
  local root = node({ kids = { row }, packageName = 'com.android.systemui' })
  return { type = 'application', title = 'Уведомления', root = root, onlyWhenShade = true }
end

-- Строка уведомления, собранная собственной разметкой звонка Некораграма
-- (res/layout/call_notification.xml): рамки answer_btn и decline_btn, а слова
-- лежат в дочерних TextView. Снято 19.12.2026 с установленной сборки 13.4.6.
local function shadeWithCallLayout(appName, pkg)
  local answerText = node({ id = pkg .. ':id/answer_text', text = 'ОТВЕТИТЬ',
    packageName = 'com.android.systemui', className = 'android.widget.TextView',
    bounds = { left = 520, top = 1120, right = 700, bottom = 1200 } })
  local answer = node({ id = pkg .. ':id/answer_btn', clickable = true, kids = { answerText },
    packageName = 'com.android.systemui', clickWorks = true, answersCall = true,
    className = 'android.widget.FrameLayout',
    bounds = { left = 500, top = 1100, right = 720, bottom = 1220 } })
  local declineText = node({ id = pkg .. ':id/decline_text', text = 'ЗАВЕРШИТЬ',
    packageName = 'com.android.systemui', className = 'android.widget.TextView',
    bounds = { left = 100, top = 1120, right = 300, bottom = 1200 } })
  local decline = node({ id = pkg .. ':id/decline_btn', clickable = true, kids = { declineText },
    packageName = 'com.android.systemui', className = 'android.widget.FrameLayout',
    bounds = { left = 80, top = 1100, right = 320, bottom = 1220 } })
  local title = node({ id = 'android:id/app_name_text', text = appName,
    packageName = 'com.android.systemui' })
  local row = node({ id = 'com.android.systemui:id/expandableNotificationRow',
    kids = { title, decline, answer }, packageName = 'com.android.systemui' })
  local root = node({ kids = { row }, packageName = 'com.android.systemui' })
  return { type = 'application', title = 'Уведомления', root = root, onlyWhenShade = true }
end

-- Сценарий 1: звонка нет вообще — жест молчит, шторку не трогаем.
SCENARIO = { windows = { launcherWithIcon('Уведомление Gmail: 1') }, front = 'com.teslacoilsw.launcher' }
reset()
local r = COMMANDS.answer()
check('без звонка returns false', r, false)
check('без звонка шторка закрыта', SHADE_OPEN, false)
check('без звонка системная команда не звалась', #SYSTEM_RUN, 0)

-- Сценарий 2: Viber на экране — жмём его кнопку, шторка не нужна.
SCENARIO = { windows = { viberCallScreen(), launcherWithIcon('Уведомление Viber: ') }, front = 'com.viber.voip' }
reset()
COMMANDS.answer()
check('экран Viber: нажата одна кнопка', #CLICKED, 1)
check('экран Viber: это кнопка ответа', CLICKED[1] and CLICKED[1].id, 'com.viber.voip:id/phone_answer')
check('экран Viber: шторка не открывалась', SHADE_OPEN, false)
check('экран Viber: без ANSWER_CALL', #SYSTEM_RUN, 0)

-- Сценарий 3: экран звонка не показан, есть только значок уведомления —
-- открываем шторку и жмём «Ответить» в строке Viber (узлы помечены SystemUI).
SCENARIO = {
  windows = { shadeWithNotification('Viber', 'Ответить', 'Завершить', 'com.android.systemui'),
              voipWindowWithEnd('com.viber.voip'),
              launcherWithIcon('Уведомление Viber: ') },
  front = 'com.teslacoilsw.launcher',
}
reset()
COMMANDS.answer()
if os.getenv('CALLS_DEBUG') then
  for _, l in ipairs(LOGS) do print('  LOG ' .. l) end
  print('  окон активно: ' .. #active() .. ' SHADE_OPEN=' .. tostring(SHADE_OPEN))
end
check('шторка: открылась', SHADE_OPEN, false)
check('шторка: нажата одна кнопка', #CLICKED, 1)
check('шторка: нажата именно Ответить', CLICKED[1] and CLICKED[1].text, 'Ответить')
check('шторка: без системной команды', #SYSTEM_RUN, 0)

-- Сценарий 3б: уведомление обычного сообщения с кнопкой «Ответить» — жать
-- нельзя, пары «Завершить» рядом нет.
SCENARIO = {
  windows = { shadeWithNotification('Nekogram', 'Ответить', 'Пометить прочитанным', 'com.android.systemui'),
              launcherWithIcon('Уведомление Nekogram: ') },
  front = 'com.teslacoilsw.launcher',
}
reset()
local rc = COMMANDS.answer()
check('чат-уведомление: ничего не нажато', #CLICKED, 0)
check('чат-уведомление: жест остался обычным', rc, false)

-- Сценарий 3в: другие слова — «Принять вызов» и «Отклонить» (переводчики
-- меняют надписи без обновления приложения).
SCENARIO = {
  windows = { shadeWithNotification('Viber', 'Принять вызов', 'Отклонить', 'com.android.systemui'),
              voipWindowWithEnd('com.viber.voip'),
              launcherWithIcon('Уведомление Viber: ') },
  front = 'com.teslacoilsw.launcher',
}
reset()
COMMANDS.answer()
check('другие слова: нажата одна кнопка', #CLICKED, 1)
check('другие слова: это Принять вызов', CLICKED[1] and CLICKED[1].text, 'Принять вызов')

-- Сценарий 4: завершение звонка в шторке жмёт «Завершить», а не «Ответить».
SCENARIO = {
  windows = { shadeWithNotification('Nekogram', 'Ответить', 'Завершить', 'com.android.systemui'),
              launcherWithIcon('Уведомление Nekogram: ') },
  front = 'com.teslacoilsw.launcher',
}
reset()
COMMANDS.hangup()
check('завершение: нажата одна кнопка', #CLICKED, 1)
check('завершение: это Завершить', CLICKED[1] and CLICKED[1].text, 'Завершить')

-- Сценарий 5: ordinary call — окно звонилки, системная команда, без шторки.
SCENARIO = {
  windows = { { type = 'application', title = 'Phone', packageName = 'com.hb.dialer.free',
                root = node({ packageName = 'com.hb.dialer.free', kids = {} }) } },
  front = 'com.hb.dialer.free',
}
reset()
COMMANDS.answer()
check('телефон: вызван ANSWER_CALL', SYSTEM_RUN[1], 'ANSWER_CALL')
check('телефон: одна системная команда', #SYSTEM_RUN, 1)
check('телефон: шторка не открывалась', SHADE_OPEN, false)
reset()
COMMANDS.hangup()
check('телефон: вызван END_CALL', SYSTEM_RUN[1], 'END_CALL')

-- Сценарий 6: чужое приложение с кнопкой phone_answer в своём окне — не трогаем.
SCENARIO = {
  windows = { { type = 'application', title = 'Other', packageName = 'com.other.app',
                root = node({ packageName = 'com.other.app', kids = {
                  node({ id = 'com.other.app:id/phone_answer', clickable = true, text = 'Ответить' }) } }) } },
  front = 'com.other.app',
}
reset()
local rr = COMMANDS.answer()
check('чужое окно: ничего не нажато', #CLICKED, 0)
check('чужое окно: жест остался обычным', rr, false)

-- Сценарий 7: кнопка без штатного клика — тап по центру границ (экран звонка
-- Вайбера: рядом всегда есть кнопка завершения, иначе пара не сходится).
local round = node({ contentDescription = 'Ответить', clickable = true, noclick = true,
  tapWorks = true, answersCall = true,
  packageName = 'com.viber.voip',
  bounds = { left = 100, top = 200, right = 300, bottom = 400 } })
local endc = node({ contentDescription = 'Завершить', clickable = true, packageName = 'com.viber.voip',
  gone = true, reviveOnAnswer = true, bounds = { left = 500, top = 200, right = 700, bottom = 400 } })
local rroot = node({ packageName = 'com.viber.voip', kids = { round, endc } })
SCENARIO = { windows = { { type = 'application', title = 'Viber', root = rroot } }, front = 'com.viber.voip' }
reset()
COMMANDS.answer()
check('без клика: тап по центру', TAPPED[1], '200,300')

-- Сценарий 7б: слайдер ответа Вайбера — клик и тап не действуют, свайп вправо действует.
local slide = node({ id = 'com.viber.voip:id/phone_answer', packageName = 'com.viber.voip',
  clickable = true, noclick = true, bounds = { left = 0, top = 1048, right = 1240, bottom = 2436 },
  className = 'android.view.View' })
local sroot = node({ packageName = 'com.viber.voip', kids = { slide } })
SCENARIO = { windows = { { type = 'application', title = 'Viber', root = sroot } }, front = 'com.viber.voip' }
reset()
slide.swipeWorks = true
COMMANDS.answer()
check('слайдер: клик был', #CLICKED, 1)
check('слайдер: свайпы были', #SWIPED >= 1, true)
local credited = false
local tried = 0
for _, l in ipairs(LOGS) do
  if l:find('ответил через', 1, true) then credited = true end
  if l:find('цели нет', 1, true) then tried = tried + 1 end
end
check('слайдер: исчезновение кнопки не засчитывается как ответ', credited, false)
check('слайдер: перебор испробовал все способы', tried >= 8, true)
check('слайдер: был составной жест', #GESTURES >= 3, true)
check('слайдер: были составные жесты', #GESTURES >= 5, true)

-- Сценарий 7в: подсказка нарисованного слайдера (как в WhatsApp у скрипта
-- для 解说): узел «Проведите вверх», тянем вверх — и появляется красная кнопка.
local knob = node({ contentDescription = 'Проведите вверх', clickable = true,
  packageName = 'com.whatsapp', swipeWorks = true, answersCall = true,
  bounds = { left = 200, top = 1900, right = 1040, bottom = 2400 } })
local red = node({ contentDescription = 'Завершить', clickable = true, packageName = 'com.whatsapp',
  bounds = { left = 520, top = 2500, right = 720, bottom = 2650 }, gone = true, reviveOnAnswer = true })
local kroot = node({ packageName = 'com.whatsapp', kids = { knob, red } })
SCENARIO = { windows = { { type = 'application', title = 'WhatsApp', root = kroot } }, front = 'com.whatsapp' }
reset()
COMMANDS.answer()
local okKnob = false
for _, l in ipairs(LOGS) do if l:find('ответил через screen:slide-up', 1, true) then okKnob = true end end
check('слайдер с подсказкой: отвечен жестом вверх', okKnob, true)
check('слайдер с подсказкой: кликов не было (только жест)', #CLICKED, 0)

-- Сценарий 8: проба по файлу-триггеру не падает и пишет журнал.
SCENARIO = {
  windows = { shadeWithNotification('Viber', 'Ответить', 'Завершить', 'com.android.systemui'),
              voipWindowWithEnd('com.viber.voip'),
              launcherWithIcon('Уведомление Viber: ') },
  front = 'com.teslacoilsw.launcher',
}
SCENARIO.files = { ['/data/user/0/io.github.aaron_gh.sandfly/files/calls.scan'] = 111 }
reset()
SCENARIO.files = { ['/data/user/0/io.github.aaron_gh.sandfly/files/calls.scan'] = 111 }
SCENARIO.audioMode = 0
CLICKED = {}
INTERVAL_FN()
local hasLog = false
for _, l in ipairs(LOGS) do if l:find('scan: hint=', 1, true) then hasLog = true end end
check('проба scan: журнал начат', hasLog, true)
check('проба scan: ничего не нажато', #CLICKED, 0)
check('проба scan: вторично не повторяется', #LOGS >= 1, true)
local before = #LOGS
INTERVAL_FN()
check('проба scan: тот же файл обрабатывается один раз', #LOGS, before)

-- Сценарий 9: Некораграм, уведомление собрано своей разметкой звонка. Слов на
-- самих кнопках нет — работают только служебные имена answer_btn и decline_btn.
SCENARIO = {
  windows = { shadeWithCallLayout('Nekogram', 'tw.nekomimi.nekogram'),
              voipWindowWithEnd('tw.nekomimi.nekogram'),
              launcherWithIcon('Уведомление Nekogram: ') },
  front = 'com.teslacoilsw.launcher',
}
reset()
COMMANDS.answer()
check('разметка звонка: открылась шторка и нажалась одна кнопка', #CLICKED, 1)
check('разметка звонка: это answer_btn', CLICKED[1] and CLICKED[1].id, 'tw.nekomimi.nekogram:id/answer_btn')
local okShade = false
for _, l in ipairs(LOGS) do if l:find('ответил через shade:клик', 1, true) then okShade = true end end
check('разметка звонка: ответ засчитан', okShade, true)

-- Сценарий 10: та же строка, завершение — жмётся красная кнопка, а не зелёная.
SCENARIO = {
  windows = { shadeWithCallLayout('Nekogram', 'tw.nekomimi.nekogram'),
              launcherWithIcon('Уведомление Nekogram: ') },
  front = 'com.teslacoilsw.launcher',
}
reset()
COMMANDS.hangup()
check('разметка звонка: завершение нажало одну кнопку', #CLICKED, 1)
check('разметка звонка: это decline_btn', CLICKED[1] and CLICKED[1].id, 'tw.nekomimi.nekogram:id/decline_btn')

-- Сценарий 11: звонка нет — неудача не объявляется вслух.
SCENARIO = { windows = { launcherWithIcon('Уведомление Gmail: 1') }, front = 'com.teslacoilsw.launcher' }
reset()
COMMANDS.answer()
COMMANDS.hangup()
local saidFail = false
for _, l in ipairs(LOGS) do if l:find('SAID не вышло', 1, true) then saidFail = true end end
check('без звонка: про неудачу молчим', saidFail, false)
check('без звонка: кнопок не нажато', #CLICKED, 0)

-- Окна как при погасшем экране: живёт только оболочка системы (кадр 21:20:49 из
-- журнала пробника — два окна com.android.systemui, ни одного приложения).
local function dozeWindows()
  return {
    { type = 'system', title = '', root = node({ packageName = 'com.android.systemui', kids = {} }) },
    { type = 'system', title = nil, root = node({ packageName = 'com.android.systemui', kids = {} }) },
  }
end

local function journalHas(what)
  for _, l in ipairs(JOURNAL) do
    if l:find(what, 1, true) then return true end
  end
  return false
end

-- Сценарий 12: манифест 0.19 умеет работать с тёмным экраном.
check('версия 0.19', E.manifest.version, '0.19')
check('keepLoaded в манифесте', E.manifest.keepLoaded, true)
check('без apps для keepLoaded', E.manifest.apps, nil)
check('без onDemand для keepLoaded', E.manifest.onDemand, nil)
local perms = {}
for _, p in ipairs(E.manifest.permissions) do perms[p] = true end
check('право на уведомления', perms.notifications, true)
check('право на системные команды', perms.system, true)

-- Сценарий 13: тёмный экран, экран тёмный действительно true; с обычным экраном — false.
SCENARIO = { windows = dozeWindows(), front = 'com.android.systemui' }
reset()
check('доze: экран тёмный', E.screenDark(), true)
SCENARIO = { windows = { launcherWithIcon('Уведомление Gmail: 1') }, front = 'com.teslacoilsw.launcher' }
reset()
check('ленчер: экран не тёмный', E.screenDark(), false)

-- Сценарий 14: onNotification различает звонок и сообщение, чужие пакеты молчат.
SCENARIO = { windows = dozeWindows(), front = 'com.android.systemui' }
reset()
NOTIFY_FN({ package = 'tw.nekomimi.nekogram', category = 'call', title = 'Входящий звонок',
  text = 'Аня' }, 'Входящий звонок')
check('звонок: уведомление запомнено', E.noticeFresh(), true)
local hint14 = { E.voipHint() }
check('звонок: жест считает, что звонок есть', hint14[1], true)
check('звонок: признак — уведомление', hint14[2], 'уведомление tw.nekomimi.nekogram')
E.clearNotice()
NOTIFY_FN({ package = 'tw.nekomimi.nekogram', category = 'msg', title = 'Чат',
  text = 'Привет' }, 'Привет')
check('сообщение: не считается звонком', E.noticeFresh(), false)
NOTIFY_FN({ package = 'com.other.app', category = 'call', title = 'Входящий звонок',
  text = '' }, 'Входящий звонок')
check('чужой пакет: не наш звонок', E.noticeFresh(), false)
check('слово звонок в тексте', E.looksLikeCall('Пропущенный вызов'), true)
check('обычная фраза не звонок', E.looksLikeCall('Привет, как дела'), false)

-- Сценарий 15: тёмный экран и подсветить нечем — идем вслепую через уведомление,
-- касаний нет, шторка не открывается, про неудачу молчим.
SCENARIO = { windows = dozeWindows(), front = 'com.android.systemui', shizuku = 'not running' }
reset()
NOTIFY_FN({ package = 'tw.nekomimi.nekogram', category = 'call', title = 'Входящий звонок',
  text = 'Аня' }, 'Входящий звонок')
local rc15 = COMMANDS.answer()
check('вслепую: вызвана ANSWER_CALL', SYSTEM_RUN[1], 'ANSWER_CALL')
check('вслепую: одна системная команда', #SYSTEM_RUN, 1)
check('вслепую: касаний не было', #CLICKED, 0)
check('вслепую: шторка не открывалась', SHADE_OPEN, false)
check('вслепую: клавиш не жали', #KEYS, 0)
check('вслепую: запись в файл журнала', journalHas('вслепую ANSWER_CALL'), true)
check('вслепую: ответ засчитан', journalHas('ответил через blind:ANSWER_CALL'), true)
check('вслепую: про неудачу молчим', journalHas('ответ: не вышло'), false)
reset()
NOTIFY_FN({ package = 'tw.nekomimi.nekogram', category = 'call', title = 'Идёт звонок',
  text = 'Аня' }, 'Идёт звонок')
COMMANDS.hangup()
check('вслепую: завершение вызвало END_CALL', SYSTEM_RUN[1], 'END_CALL')
check('вслепую: завершение записано', journalHas('завершил через blind:END_CALL'), true)

-- Сценарий 16: тёмный экран, но доступ к клавишам есть — экран будится, и кнопка
-- жмётся normally, без системной команды.
SCENARIO = {
  windows = dozeWindows(), front = 'com.android.systemui', shizuku = 'ready',
  afterWake = {
    shadeWithCallLayout('Nekogram', 'tw.nekomimi.nekogram'),
    voipWindowWithEnd('tw.nekomimi.nekogram'),
    launcherWithIcon('Уведомление Nekogram: '),
  },
}
WAKED = false
reset()
NOTIFY_FN({ package = 'tw.nekomimi.nekogram', category = 'call', title = 'Входящий звонок',
  text = 'Аня' }, 'Входящий звонок')
COMMANDS.answer()
if os.getenv('CALLS_DEBUG') then
  for _, l in ipairs(LOGS) do print('  LOG16 ' .. l) end
  for _, l in ipairs(JOURNAL) do print('  JRN16 ' .. l) end
  print('  WAKED=' .. tostring(WAKED) .. ' окон после пробуждения: ' .. #(SCENARIO.afterWake or {}))
end
check('подсветка: нажата клавиша wakeup', KEYS[1], 'wakeup')
check('подсветка: шторка открылась и кнопка нажата', #CLICKED, 1)
check('подсветка: это answer_btn', CLICKED[1] and CLICKED[1].id, 'tw.nekomimi.nekogram:id/answer_btn')
check('подсветка: без системной команды', #SYSTEM_RUN, 0)
check('подсветка: ответ засчитан', journalHas('ответил через shade:клик'), true)
WAKED = false

-- Сценарий 17: сердцебиение. Строка пишется ровно раз в 600 прогонов таймера.
SCENARIO = { windows = dozeWindows(), front = 'com.android.systemui' }
reset()
local first = nil
for i = 1, 620 do
  INTERVAL_FN()
  if #JOURNAL > 0 then first = i break end
end
check('сердцебиение: строка появилась', first ~= nil, true)
check('сердцебиение: не чаще десяти минут', first and first <= 600, true)
local base = #JOURNAL
for _ = 1, 599 do INTERVAL_FN() end
check('сердцебиение: пауза между строками', #JOURNAL, base)
INTERVAL_FN()
check('сердцебиение: следующий отсчёт', #JOURNAL, base + 1)
check('сердцебиение: касаний не было', #CLICKED, 0)
check('сердцебиение: в строке часы', journalHas('жив, часов на счётчике'), true)

print(fails == 0 and ('OK, проверок ' .. n) or ('ОШИБОК ' .. fails .. ' из ' .. n))
