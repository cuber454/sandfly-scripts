-- YouTube: один скрипт на всё приложение.
--
-- Что умеет:
--   1) в списках, выдаче и на главной карточка видео начинает звучать с названия
--      (служебное «воспроизвести видео» и пустая вставка про канал убираются,
--      длительность звучит сразу после названия, для Shorts остаётся только название);
--   2) перемотка и скорость плеера с жестов, без привязки к языку системы.
--
-- 1.2 (01.01.2027, замеры из logcat). Реальное дерево показало: YouTube ставит то
-- обычный дефис « - », то длинное тире, причём дефис бывает и внутри названия, а
-- неразрывный пробел (U+00A0) ломает поиск по « – ». Поэтому границу название|канал
-- теперь ищем не по знаку тире, а по хвосту «просмотры – давность»: берём разделитель
-- перед словом просмотров и предыдущий перед ним; неразрывные/узкие пробелы сначала
-- сводим к обычному. Длительность встаёт сразу после названия в любом из форматов.
--
-- 1.1 (01.01.2027). В обычной карточке длительность теперь звучит сразу после
-- названия, а не в самом конце фразы: «название, длительность – канал - просмотры
-- - давность». Название и канал разделены тире « – », режем по нему; тире « — »
-- и дефисы внутри самого названия не трогаем.
--
-- 1.0 (31.12.2026). Озвучка карточек переставлена из отдельного скрифта в этот,
-- чтобы под одним приложением не висело два скрифта. Разбор строки карточки —
-- чисто строковый, дерева в речевом хуке нет, в бюджет речи (30 мс) входит.
--
-- 0.1 (12.12.2026). Экран плеера снят скриптом treedump 12.12 в 01:23
-- (YouTube 21.30, сборка Morphe). Всё, на что опирается этот скрипт, названо
-- внутренними именами ресурсов YouTube и числами, а не подписями, поэтому
-- русская, английская или любая другая система на работу не влияет:
--   watch_player                        сам проигрыватель
--   player_control_rewind_button        кнопка перемотки назад
--   player_control_fast_forward_button  кнопка перемотки вперёд
--   player_overflow_button              кнопка «Дополнительные параметры»
--   bottom_sheet_list_view              список скоростей в нижней шторке
--   list_item_text                      строка списка: текст-число и отметка checked
--
-- Перемотка нажимает те же кнопки, что и человек, поэтому шаг ровно такой,
-- какой выбран в приложении (по умолчанию 10 секунд).
--
-- Скорость меняется соседним пунктом списка приложения: скрипт открывает шторку,
-- читает, какой пункт отмечен, и жмёт следующий или предыдущий. Поэтому шаг —
-- пресеты самого YouTube, а не выдуманные дробные значения.
--
-- Жесты не назначены: команды видны в SandFly → Команды → Скрипты → YouTube
-- и назначаются на любые жесты пользователем.

local manifest = {
  id = 'ru.cuber.youtube',
  name = 'YouTube',
  author = 'Cuber',
  version = '1.3',
  description = 'Перемотка и скорость голыми жестами, без русских подписей в коде: кнопки и меню плеера находятся по внутренним именам ресурсов YouTube, а скорость меняется пресетами из списка приложения. Команды: «Скорость 1 или 1,75» (переключатель), «Скорость быстрее» (1,75), «Скорость медленнее» (1,0), «Перемотка вперёд», «Перемотка назад». Перемотка нажимает штатные кнопки плеера, поэтому шаг такой же, как при касании кнопки (по умолчанию 10 секунд). На время смены скорости выключается объявление имён окон, поэтому «Bottom sheet» не заглушает фразу «скорость …»; настройка возвращается сразу после неё, а также при входе в приложение и при выходе из него. Быстрые жесты подряд не спорят: если меню уже открыто, скрипт работает с ним, второй запрос ставится в очередь, а неудачная попытка один раз повторяется. Смена скорости стала надёжной: перед нажатием скрипт дожидается конца анимации шторки, проверяет, что выбор закрыл список, при промахе жмёт ещё пару раз, а в случае неудачи всегда добивает шторку «назад» — открытое меню не остаётся на экране. Плюс в списках и на главной карточка видео начинает звучать с названия: служебное «воспроизвести видео» и пустая вставка про канал убираются, длительность произносится сразу после названия, для короткого видео (Shorts) остаётся только название; разбор идёт по самой произносимой строке и держит и русские, и английские метки, поэтому язык системы не важен, а роль «Кнопка», если диктор её объявляет, сохраняется в конце.',
  minApiVersion = 6,
  testedApiVersion = 7,
  apps = 'com.google.android.youtube',
  permissions = { 'screen', 'speech', 'input', 'actions', 'java' },

  commands = {
    { id = 'speed_toggle', title = 'Скорость 1 или 1,75' },
    { id = 'speed_up', title = 'Скорость быстрее' },
    { id = 'speed_down', title = 'Скорость медленнее' },
    { id = 'seek_forward', title = 'Перемотка вперёд' },
    { id = 'seek_back', title = 'Перемотка назад' },
  },
}

local YT_LOG = '/sdcard/Android/data/io.github.aaron_gh.sandfly/files/yt.log'
local ytIo = nil

local function ytLog(msg)
  local line = tostring(msg)
  pcall(sf.log.info, 'youtube: ' .. line)
  if not java then return end
  if not ytIo then
    local ok, io = pcall(function()
      return { file = java.import('java.io.File'), writer = java.import('java.io.FileWriter') }
    end)
    if not ok then return end
    ytIo = io
  end
  pcall(function()
    local f = ytIo.file(YT_LOG)
    local dir = f:getParentFile()
    if dir and not dir:exists() then dir:mkdirs() end
    local w = ytIo.writer(f, true)
    w:write(os.date('%H:%M:%S') .. ' ' .. line .. '\n')
    w:close()
  end)
end

-- Читалка объявляет закрывающуюся нижнюю шторку окном «Bottom sheet» и делает это
-- с перебиванием. Своя фраза поэтому говорится с перебиванием и уже после
-- закрытия списка — тогда она звучит последней и не тонет.

-- ---------- имена окон на время работы со шторкой ----------
-- «Bottom sheet» — имя окна, которое произносит сама читалка, а не приложение.
-- Из скрипта его не перехватить, зато настройку «Имена окон» можно выключить на
-- секунду и вернуть обратно. Без права java все функции ниже ничего не делают,
-- и скрипт работает как раньше.
local WN_KEY = 'pref_window_names'
local WN_STORE = 'window_names_saved'

local function sfPrefs()
  local ok, Svc = pcall(function()
    return java.import('io.github.aaron_gh.sandfly.screenreader.SandFlyService')
  end)
  if not ok or not Svc then
    ytLog('нет SandFlyService: ' .. tostring(Svc))
    return nil
  end
  local ok2, svc = pcall(function() return Svc:getInstance() end)
  if not ok2 or not svc then
    ytLog('нет getInstance: ' .. tostring(svc))
    return nil
  end
  local ok3, ctx = pcall(function() return svc:createDeviceProtectedStorageContext() end)
  if not ok3 or not ctx then
    ytLog('нет device-protected контекста: ' .. tostring(ctx))
    return nil
  end
  local ok4, p = pcall(function()
    return ctx:getSharedPreferences('io.github.aaron_gh.sandfly_preferences', 0)
  end)
  if not ok4 or not p then
    ytLog('нет prefs: ' .. tostring(p))
    return nil
  end
  return p
end

local wnPrefs = nil

-- Запомнить, как было, и выключить объявление имён окон.
local function wnOff(p)
  if not p then
    ytLog('имена окон: нет доступа к настройкам')
    return false
  end
  local ok, cur = pcall(function() return p:getString(WN_KEY, 'always') end)
  if not ok or not cur then
    ytLog('имена окон: не прочитать (ok=' .. tostring(ok) .. ')')
    return false
  end
  ytLog('имена окон: было ' .. tostring(cur))
  -- Не перезаписываем сохранённое: быстрый повторный жест может застать настройку
  -- уже выключенной, и тогда перезапись затёрла бы прежнее значение на «never».
  if not sf.storage.get(WN_STORE) then
    sf.storage.set(WN_STORE, cur)
  end
  pcall(function()
    local e = p:edit()
    e:putString(WN_KEY, 'never')
    e:apply()
  end)
  return true
end

-- Вернуть настройку, если она ещё выключена скриптом (в том числе после сбоя).
local function wnBack()
  local saved = sf.storage.get(WN_STORE)
  if not saved then return end
  ytLog('имена окон: вернуть ' .. tostring(saved))
  local p = wnPrefs or sfPrefs()
  wnPrefs = nil
  sf.storage.remove(WN_STORE)
  if not p then return end
  pcall(function()
    local e = p:edit()
    e:putString(WN_KEY, saved)
    e:apply()
  end)
end

-- Своя фраза: сначала возвращаем имена окон, потом говорим.
local function say(msg, interrupt)
  wnBack()
  local opts = nil
  if interrupt then opts = { interrupt = true } end
  ytLog('говорю с перебиванием: ' .. tostring(msg) .. ' opts=' .. tostring(opts ~= nil))
  pcall(sf.speak, msg, opts)
  ytLog('сказано: ' .. tostring(msg))
end

-- ---------- мелкие помощники над деревом ----------

-- Узел по короткому имени ресурса. Имя в дереве приходит полным
-- («com.google.android.youtube:id/watch_player»), а запрос принимает короткое.
local function nodeById(id)
  local ok, n = pcall(sf.screen.find, { id = id, visible = true })
  if ok and n then return n end
  return nil
end

local function boundsOf(n)
  if not n then return nil end
  local ok, b = pcall(function() return n.bounds end)
  if not ok or not b then return nil end
  local ok2, l = pcall(function() return b.left end)
  if not ok2 or not l then return nil end
  if b.right <= b.left or b.bottom <= b.top then return nil end
  return b
end

local function parentOf(n)
  if not n then return nil end
  local ok, p = pcall(function() return n:parent() end)
  if ok then return p end
  return nil
end

-- Нажатие по узлу: сначала обычное действие нажатия, при отказе — касание в центр.
local function press(n)
  if not n then return false end
  local ok, res = pcall(function() return n:click() end)
  if ok and res then return true end
  local b = boundsOf(n)
  if not b then return false end
  local cx = math.floor((b.left + b.right) / 2)
  local cy = math.floor((b.top + b.bottom) / 2)
  local ok2 = pcall(sf.touch.tap, cx, cy)
  return ok2 and true or false
end

-- Нажимаемая строка вокруг узла: в списках YouTube нажимается сама строка, а не её
-- текст, поэтому отметку и пункт меню жмём по родителю.
local function clickableRow(n)
  local p = n
  for _ = 1, 4 do
    p = parentOf(p)
    if not p then return nil end
    local clk = false
    pcall(function() clk = p.clickable end)
    if clk then return p end
  end
  return nil
end

-- ---------- числа вместо подписей ----------
-- Текст пункта — число. Разделитель бывает точкой или запятой, и это
-- единственное, что меняется от языка: «1.75» и «1,75» читаются одинаково.
local function numOf(text)
  if text == nil then return nil end
  local s = tostring(text)
  s = s:gsub('%s+', '')
  s = s:gsub(',', '.')
  if s == '' or not s:match('^[0-9]+%.?[0-9]*$') then return nil end
  return tonumber(s)
end

-- Число, подходящее для скорости: от 0,25 до 8. Отсекает просмотры, номера и прочее.
local function isSpeed(v)
  return v ~= nil and v >= 0.25 and v <= 8
end

-- ---------- элементы плеера ----------

local FF_ID = 'player_control_fast_forward_button'
local REW_ID = 'player_control_rewind_button'
local OVERFLOW_ID = 'player_overflow_button'
local PLAYER_ID = 'watch_player'
local SPEED_LIST_ID = 'bottom_sheet_list_view'
local ITEM_TEXT_ID = 'list_item_text'

-- Два рабочих значения скорости: быстрая и обычная.
local SPEED_UP = 1.75
local SPEED_DOWN = 1.0

-- Элементы управления прячутся сами. Если кнопки нет, касаемся картинки: одиночное
-- касание по видео только показывает (или скрывает) элементы, воспроизведение не
-- переключает.
local function showControls()
  local p = nodeById(PLAYER_ID)
  local target = p
  if not target then
    -- запасные имена на случай другой раскладки плеера
    target = nodeById('player_view') or nodeById('player_fragment_container')
  end
  local b = boundsOf(target)
  if not b then return false end
  local cx = math.floor((b.left + b.right) / 2)
  local cy = math.floor((b.top + b.bottom) / 2)
  local ok = pcall(sf.touch.tap, cx, cy)
  return ok and true or false
end

local function waitFor(id, tries, delay)
  for _ = 1, tries do
    local n = nodeById(id)
    if n then return n end
    pcall(sf.sleep, delay)
  end
  return nil
end

-- Кнопка перемотки. Если её не видно, показываем элементы управления и ждём.
local function seekButton(forward)
  local id = forward and FF_ID or REW_ID
  local n = nodeById(id)
  if n then return n end
  local ok = showControls()
  if not ok then return nil end
  pcall(sf.sleep, 350)
  return waitFor(id, 6, 100)
end

local function seek(forward)
  local n = seekButton(forward)
  if not n then
    say('не вижу кнопки перемотки, открой видео')
    return false
  end
  local t0 = sf.clock()
  if not press(n) then
    say('перемотка не сработала')
    return false
  end
  ytLog((forward and 'вперёд' or 'назад') .. ', t=' .. (sf.clock() - t0) .. 'мс')
  return true
end

-- Строка «Скорость воспроизведения 1,75» в шторке параметров. У неё нет своего
-- имени ресурса, поэтому ищем число, у которого есть нажимаемый родитель.
local function speedRow()
  local ok, list = pcall(sf.screen.findAll, { matches = '^[0-9]+([.,][0-9]+)?$', field = 'text' }, 80)
  if not ok or not list then return nil end
  for _, n in ipairs(list) do
    local v = numOf(n.text)
    if isSpeed(v) then
      local p = clickableRow(n)
      if p then return p, v end
    end
  end
  return nil
end

-- Полный список скоростей из шторки: значения по порядку сверху вниз и отметка
-- выбранного пункта. Порядок берём по верхней границе, а не по порядку выдачи.
local function speedItems()
  local ok, list = pcall(sf.screen.findAll, { id = ITEM_TEXT_ID }, 40)
  if not ok or not list then return nil end
  local items = {}
  for _, n in ipairs(list) do
    local v = numOf(n.text)
    local b = boundsOf(n)
    if isSpeed(v) and b then
      local checked = false
      pcall(function() checked = n.checked == true end)
      items[#items + 1] = { value = v, top = b.top, node = n, checked = checked }
    end
  end
  if #items < 2 then return nil end
  table.sort(items, function(a, b) return a.top < b.top end)
  return items
end

local function speedText(v)
  local s = string.format('%.2f', v)
  s = s:gsub('0+$', '')
  s = s:gsub('%.$', '')
  s = s:gsub('%.', ',')
  return s
end

-- Смена скорости на соседний пресет. Возвращает новое значение или nil.
-- Закрыть нижнюю шторку, если она открыта: иначе после неудачи меню остаётся на
-- экране и следующий жест о него спотыкается.
local function closeSheet()
  if nodeById(SPEED_LIST_ID) or speedRow() then
    pcall(sf.commands.run, 'BACK')
    return true
  end
  return false
end

-- Открыта ли шторка со списком скоростей: есть контейнер списка либо в дереве
-- читается сам список числовых пунктов. Последний признак надёжнее — на некоторых
-- сборках id контейнера не отдаётся, а пункты видны.
local function listOpen()
  if nodeById(SPEED_LIST_ID) then return true end
  return speedItems() ~= nil
end

-- Добить шторку до конца: несколько нажатий «назад», пока список скоростей и строка
-- скорости не исчезнут. Нужна там, где одна попытка «назад» не закрывает залипшее
-- меню — иначе после неудачи открытая шторка остаётся на экране и глушит всё.
local function ensureClosed()
  for _ = 1, 4 do
    if not (listOpen() or speedRow()) then return true end
    pcall(sf.commands.run, 'BACK')
    pcall(sf.sleep, 120)
  end
  return not (listOpen() or speedRow())
end

-- Подождать, пока список скоростей появится.
local function waitList(tries, delay)
  for _ = 1, tries do
    local l = speedItems()
    if l then return l end
    pcall(sf.sleep, delay)
  end
  return nil
end

-- Дать шторке долететь до конца анимации: два чтения списка подряд с одинаковыми
-- верхними границами. Пока список едет, границы узлов неверные, и нажатие в центр
-- промахивается мимо пункта — это и есть «не успевает попадать по кнопкам».
local function settle(list)
  if not list then return nil end
  for _ = 1, 6 do
    local again = speedItems()
    if not again then return list end
    local same = #again == #list
    if same then
      for i, it in ipairs(list) do
        if not again[i] or again[i].top ~= it.top then same = false break end
      end
    end
    if same then return again end
    pcall(sf.sleep, 70)
    list = again
  end
  return list
end

local function doChangeSpeed(mode, quiet)
  local t0 = sf.clock()
  local function fail(msg)
    if not quiet then say(msg) end
    ytLog('неудача: ' .. tostring(msg))
    return nil
  end
  -- На время шторки имена окон не объявляются: иначе «Bottom sheet» звучит громче
  -- скорости. Настройка возвращается перед своей фразой (say) или из onAppEnter.
  wnPrefs = sfPrefs()
  wnOff(wnPrefs)

  -- Быстрый повторный жест застаёт меню уже открытым. Тогда не ищем кнопку меню,
  -- а работаем с тем, что на экране: список скоростей или шторка параметров.
  local list = speedItems()
  local row, cur = nil, nil
  if not list then
    row, cur = speedRow()
  end

  if not list and not row then
    local overflow = nodeById(OVERFLOW_ID)
    if not overflow then
      local ok = showControls()
      if ok then
        pcall(sf.sleep, 350)
        overflow = waitFor(OVERFLOW_ID, 10, 100)
      end
    end
    if not overflow then
      return fail('не вижу меню плеера, видео не открыто')
    end
    if not press(overflow) then
      closeSheet(); return fail('меню плеера не открылось')
    end
    for _ = 1, 12 do
      row, cur = speedRow()
      if row then break end
      list = speedItems()
      if list then break end
      pcall(sf.sleep, 70)
    end
  end

  if not list then
    if not row then
      ytLog('шторка параметров без числа, t=' .. (sf.clock() - t0) .. 'мс')
      closeSheet()
      return fail('не нашёл строку скорости')
    end
    if not press(row) then
      closeSheet(); return fail('скорость не открылась')
    end
    for _ = 1, 12 do
      list = speedItems()
      if list then break end
      pcall(sf.sleep, 70)
    end
  end
  if not list then
    closeSheet(); return fail('не нашёл список скоростей')
  end

  -- Два рабочих значения: 1,0 и 1,75. «Быстрее» жмёт 1,75, «медленнее» — 1,0,
  -- а переключатель смотрит, что стоит сейчас, и ставит второе значение.
  local current = nil
  for _, it in ipairs(list) do
    if it.checked then current = it break end
  end
  if not current and cur then
    for _, it in ipairs(list) do
      if math.abs(it.value - cur) < 0.001 then current = it break end
    end
  end

  local want
  if mode == 'toggle' then
    local fast = current and math.abs(current.value - SPEED_UP) < 0.001
    want = (fast or not current) and SPEED_DOWN or SPEED_UP
  elseif mode == 'up' then
    want = SPEED_UP
  else
    want = SPEED_DOWN
  end

  local target = nil
  for _, it in ipairs(list) do
    if math.abs(it.value - want) < 0.001 then target = it break end
  end
  if not target then
    -- Такого пресета нет (другая сборка приложения): берём ближайший.
    for _, it in ipairs(list) do
      if not target or math.abs(it.value - want) < math.abs(target.value - want) then
        target = it
      end
    end
  end
  if not target then
    closeSheet(); return fail('не нашёл нужную скорость')
  end

  if current and math.abs(current.value - target.value) < 0.001 then
    say('уже ' .. speedText(target.value))
    ytLog('уже стоит ' .. speedText(target.value))
    ensureClosed()
    return target.value
  end

  -- Долететь до конца анимации и перечитать список: пока шторка едет, границы
  -- пунктов неверные, и нажатие мимо них оставляло открытое меню.
  list = settle(list) or list
  target = nil
  for _, it in ipairs(list) do
    if math.abs(it.value - want) < 0.001 then target = it break end
  end
  if not target then
    for _, it in ipairs(list) do
      if not target or math.abs(it.value - want) < math.abs(target.value - want) then
        target = it
      end
    end
  end
  if not target then
    ensureClosed(); return fail('не нашёл нужную скорость')
  end

  -- Жмём пресет и проверяем, что шторка закрылась (значит выбор прошёл). Если нет —
  -- был промах по анимации: переснимаем список и жмём заново, максимум три подхода.
  local done = false
  for _ = 1, 3 do
    local pick = clickableRow(target.node) or target.node
    if pick then press(pick) end
    for _ = 1, 8 do
      if not listOpen() then done = true break end
      pcall(sf.sleep, 80)
    end
    if done then break end
    local nl = waitList(6, 70)
    if nl then
      list = settle(nl)
      target = nil
      for _, it in ipairs(list) do
        if math.abs(it.value - want) < 0.001 then target = it break end
      end
      if not target then break end
    else
      break
    end
  end

  if not done then
    -- ничего не добились: шторку всё равно закрыть, чтобы не осталось открытого
    -- меню, и честно сообщить (наружный changeSpeed скажет «не получилось»)
    ensureClosed()
    return fail('скорость не переключилась')
  end

  local msg = 'скорость ' .. speedText(target.value)
  ytLog('скорость ' .. (current and speedText(current.value) or '?')
    .. ' -> ' .. speedText(target.value) .. ', t=' .. (sf.clock() - t0) .. 'мс')
  -- Шторка закрывается сама после выбора, но добиваем на всякий случай, чтобы
  -- открытое меню точно не осталось, и только потом говорим фразу (уже с именем
  -- окна, которое wnBack вернёт внутри say).
  ensureClosed()
  sf.setTimeout(function() say(msg, true) end, 350)
  return target.value
end

-- Быстрые жесты подряд: второй вызов не должен спорить с первым. Пока идёт смена,
-- второй запрос запоминается и выполняется сразу после, а не теряется и не шумит
-- ошибкой о ненайденном меню.
local speedBusy = false
local speedQueued = nil

local function changeSpeed(mode)
  if speedBusy then
    speedQueued = mode
    ytLog('смена скорости занята, повторю после')
    return nil
  end
  speedBusy = true
  local ok, res = pcall(doChangeSpeed, mode, true)
  -- Второй жест иногда попадает в момент, когда шторка уже закрывается. Один
  -- спокойный повтор через полсекунды решает это без ошибки в слух.
  if ok and res == nil then
    pcall(sf.sleep, 400)
    ok, res = pcall(doChangeSpeed, mode, true)
  end
  speedBusy = false
  if not ok then ytLog('смена скорости упала: ' .. tostring(res)) end
  if ok and res == nil then
    ensureClosed()
    say('не получилось сменить скорость')
  end
  if speedQueued ~= nil then
    local q = speedQueued
    speedQueued = nil
    sf.setTimeout(function() changeSpeed(q) end, 700)
  end
  return ok and res or nil
end

-- ---------- озвучка карточек: название первым ----------
-- Только переставляет произносимую строку карточки, дерева в хуке нет. Обычная
-- карточка: в кавычках длительность, а название и данные идут после метки
-- «продолжительность:»; короткое (Shorts): в кавычках всё название. Кнопка
-- мини-плеера «Воспроизвести видео» без кавычек не трогается.

local CELL_MARKERS = { 'продолжительность', 'Продолжительность', 'duration', 'Duration' }

-- Первая фраза в кавычках: берём ту пару, что встречается раньше — прямые "…" или
-- «ёлочки” …». Кавычки ищем целыми подстроками: в UTF-8 байт открывающей кавычки
-- попадается и внутри русских букв (например, в «р»), поэтому ловить их классом-байтов
-- нельзя — споткнётся на кириллице.
local function firstQuoted(s)
  local ai = s:find('"', 1, true)
  local bi = s:find('“', 1, true)
  if ai and (not bi or ai < bi) then
    local b = s:find('"', ai + 1, true)
    if b then return s:sub(ai + 1, b - 1) end
  elseif bi then
    local b = s:find('”', bi + 3, true)
    if b then return s:sub(bi + 3, b - 1) end
  end
  return nil
end

-- Хвост-роль, который диктор мог дописать к строке: «, Кнопка» / « Кнопка» / Button.
-- Пустая строка, если роли в тексте нет. Кириллицу сравниваем целыми словами: класс
-- байтов вида [Кк] спотыкается о UTF-8, поэтому берём концы строк plain-сравнением.
local function roleTail(text)
  for _, w in ipairs({ 'Кнопка', 'Button' }) do
    if text:sub(-#w) == w then
      local i = #text - #w
      while i > 1 do
        local c = text:sub(i, i)
        if c == ' ' or c == ',' then i = i - 1 else break end
      end
      return text:sub(i + 1)
    end
  end
  return ''
end

local function reformatVideoCell(text)
  if type(text) ~= 'string' then return nil end
  -- YouTube расставляет вокруг разделителей неразрывные пробелы (U+00A0), узкие и
  -- тонкие пробелы (U+202F, U+2009) — обычный Lua-шаблон/поиск по « - » их не видит и
  -- граница название|канал терялась. Сводим все такие пробелы к обычному, дальше
  -- разбор идёт по обычным пробелам.
  text = (text:gsub('\u{00A0}', ' '))
  text = (text:gsub('\u{202F}', ' '))
  text = (text:gsub('\u{2009}', ' '))
  local s = text:match('^%s*(.-)%s*$')
  local tail = roleTail(text)
  -- короткое видео: «Воспроизвести короткое видео "…"» / «Play short video "…"»
  local short = s:find('^Воспроизвести короткое') or s:find('^[Pp]lay short')
  if not short and not (s:find('^Воспроизвести ') or s:find('^[Pp]lay ')) then
    return nil
  end
  local quoted = firstQuoted(s)

  if short then
    -- у короткого видео в кавычках — всё название; остального нет
    if quoted and quoted ~= '' then return quoted .. tail end
    return nil
  end

  -- обычная карточка: в кавычках длительность, а название и данные — после метки
  local dur = quoted
  local rest = nil
  for _, m in ipairs(CELL_MARKERS) do
    local r = s:match(m .. ':%s*(.+)$')
    if r then rest = r break end
  end
  -- запасной путь, если метки другой раскладки: всё после первого двоеточия,
  -- но только когда длительность есть и сама без двоеточия (тогда это не «3:10»)
  if not rest and dur and not dur:find(':') then
    local r = s:match(':%s*(.+)$')
    if r and r ~= '' then rest = r end
  end
  if not rest then return nil end
  rest = (rest:gsub('^%s*–?%-?%s*', '')):gsub('%s+$', '')
  if rest == '' then return nil end
  -- не дублируем роль: снимем её с конца и вернём уже после длительности
  if tail ~= '' and rest:sub(-#tail) == tail then
    rest = rest:sub(1, #rest - #tail)
    rest = rest:gsub('%s+$', '')
  end
  -- Длительность ставим сразу после названия, до канала и просмотров. Границу
  -- «название | остальное» определяем не по знаку тире (YouTube ставит то обычный
  -- дефис « - », то длинное тире, причём дефис может встречаться и внутри самого
  -- названия), а по хвосту «просмотры – давность»: находим слово просмотров, берём
  -- разделитель непосредственно перед ним (граница канал|просмотры) и разделитель
  -- перед ним (граница название|канал). Длительность встаёт ровно в эту границу.
  -- Если слов просмотров в строке нет — режем по первому пробельному разделителю.
  if dur then
    local vk = rest:find('просмотр', 1, true) or rest:find('view', 1, true)
      or rest:find('View', 1, true) or rest:find('watched', 1, true) or rest:find('WATCHED', 1, true)
    local seps = {}
    for _, sp in ipairs({ ' - ', ' – ', ' — ' }) do
      local from = 1
      while true do
        local i = rest:find(sp, from, true)
        if not i then break end
        seps[#seps + 1] = i
        from = i + 1
      end
    end
    table.sort(seps)
    local boundary
    if vk then
      local sepV
      for _, i in ipairs(seps) do
        if i < vk then sepV = i else break end
      end
      local sepT
      if sepV then
        for _, i in ipairs(seps) do
          if i < sepV then sepT = i else break end
        end
      end
      boundary = sepT or sepV
    else
      boundary = seps[1]
    end
    if boundary and boundary > 1 then
      local head = rest:sub(1, boundary - 1):gsub('%s+$', '')
      if head ~= '' then
        rest = head .. ', ' .. dur .. rest:sub(boundary)
      else
        rest = rest .. ', ' .. dur
      end
    else
      rest = rest .. ', ' .. dur
    end
  end
  -- роль (« Кнопка» / «, Кнопка») roleTail вернул уже со своим разделителем — просто доклеиваем
  return rest .. tail
end

local function onFocusCell(item, text)
  local out = reformatVideoCell(text)
  if out then return { speak = out } end
  return nil
end
pcall(sf.onFocus, onFocusCell)

-- ---------- команды ----------
-- Каждую регистрируем с проверкой: ошибка на неизвестном имени в манифесте
-- выключила бы весь скрипт.
local function command(id, fn)
  local ok = pcall(sf.onCommand, id, fn)
  if not ok then ytLog('нет команды в манифесте: ' .. tostring(id)) end
end

command('speed_up', function() changeSpeed('up') end)
command('speed_down', function() changeSpeed('down') end)
command('speed_toggle', function() changeSpeed('toggle') end)
command('seek_forward', function() seek(true) end)
command('seek_back', function() seek(false) end)

-- Страховка: если прошлая смена скорости не успела вернуть имена окон (например,
-- скрипт перезагрузился посреди работы), настройка вернётся при входе в YouTube
-- и при уходе из него.
sf.onAppEnter(function()
  wnBack()
end)
sf.onAppLeave(function()
  wnBack()
end)

-- Для проверок на компьютере (test-youtube.lua задаёт SF_TEST).
if not SF_TEST then
  ytLog('скрипт загружен')
end

if SF_TEST then
  EXPORT = { manifest = manifest, changeSpeed = changeSpeed, seek = seek,
    numOf = numOf, speedText = speedText,
    reformatVideoCell = reformatVideoCell, firstQuoted = firstQuoted,
    roleTail = roleTail }
end
