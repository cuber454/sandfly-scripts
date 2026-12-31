-- Звонки под SandFly (с 03.12.2026).
-- Три команды: «Ответить на звонок», «Ответить видео», «Завершить звонок».
--
-- Что дал разбор 19.12.2026: у Некораграма (и Телеграма) уведомление о звонке
-- рисуется собственной разметкой res/layout/call_notification.xml, а не только
-- штатными действиями. В ней кнопки называются answer_btn и decline_btn, а
-- подписи внутри них — answer_text и decline_text. Снято из установленной
-- сборки tw.nekomimi.nekogram 13.4.6 (aapt2 dump xmltree). Теперь эти имена
-- ищутся в строке уведомления первыми, до подбора по словам: перевод надписей
-- на другой язык жест больше не ломает.
--
-- Что дали живые замеры 04.12.2026 (evidence\calls):
-- - Экран звонка Вайбера: три узла — phone_caller_name («софия»), phone_call_status
--   («Входящий вызов») и phone_answer без текста и подписи, на всю ширину
--   (0,1048-1240,2436). Служебный клик по нему возвращается true, но звонок НЕ
--   отвечается: это область слайдера. Поэтому перебор способов: клик, тап,
--   свайп вправо, свайп вверх — и проверка после каждого, осталась ли кнопка.
-- - Уведомление в шторке: кнопки лежат в строке expandableNotificationRow, имя
--   приложения в соседнем app_name_text, пакет узлов — SystemUI. Кнопка
--   «Ответить» есть и в уведомлении обычного сообщения, поэтому теперь ищем
--   СТРОКУ нашего приложения и требуем в той же строке красную кнопку, а не
--   где попало в окне.
-- - Аудиорежим Android при интернет-звонке остаётся MODE_NORMAL — прежний
--   признак звонка не работал никогда.
-- - Системную команду ANSWER_CALL для интернет-звонка не зовём: SandFly
--   разбирает только английские заголовки и при двух кнопках жмёт последнюю,
--   то есть сбрасывает звонок.
-- - Пробные файлы в files приложения: calls.scan, calls.shade, calls.answer,
--   calls.hang. Журнал идёт в тег SandFlyScript (видно в logcat).
--
-- Что дал разбор 23.12.2026 (evidence\calls):
-- - С выключенным экраном SandFly снимает все скрипты, кроме тех, у которых в
--   манифесте стоит keepLoaded и на странице скрипта включено «Не отключать при
--   выключенном экране». Проверено пробником: при тёмном экране interval не работает,
--   скрипт выгружен, и жест команды ни до чего не доходит. Поэтому звонок, который
--   застал телефон с погасшим экраном, снять было нельзя молча: не было «не вышло»,
--   не было ничего. С 0.19 тут keepLoaded, а переключатель включает сам пользователь.
-- - На сборке от 23.12 штатные команды «Ответить на звонок» и «Завершить звонок»
--   сами берут уведомление о звонке: у Некораграмма уведомление строится стилем
--   Notification.CallStyle (в dex установлены forIncomingCall и forGroupCall), а в
--   таком стиле система носит служебные намерения ответа и сброса, и подписи кнопок
--   для этого не нужны. Команды работают и с тёмным экраном, касаний не требуют,
--   поэтому с 0.19 они последний довод, когда кнопок на экране не найти.
-- - Буфер logcat на этом телефоне — около десяти минут, важные решения с 0.19
--   пишутся ещё и в файл calls.journal рядом с остальными файлами скрипта.

-- Имена приложений в заголовках строк уведомлений (нужны раньше, чем таблицы запросов).

-- Имена приложений в заголовках строк уведомлений: список нужен функциям,
-- которые объявлены раньше таблиц запросов.
local VOIP_NAME_LIST = { 'viber', 'nekogram', 'telegram', 'whatsapp', 'messenger',
  'skype', 'signal', 'discord', 'link' }

local manifest = {
  id = 'ru.cuber.calls',
  name = 'Звонки',
  version = '0.19',
  author = 'Cuber',
  description =
    'Команды ответить на звонок, ответить видео и завершить звонок из любого места телефона, в том числе с выключенным экраном. Телефонные вызовы снимает и сбрасывает системной командой Android. Вызовы в Viber и Nekogram нажимает кнопку экрана звонка, а если экран не показан — раскрывает шторку и жмёт кнопку в строке уведомления этого приложения: сначала по служебным именам кнопок разметки звонка (answer_btn и decline_btn), потом по словам «ответить», «завершить», «отклонить» и подобным. Если кнопок не видно ни на экране, ни в шторке, поручает звонок системным командам SandFly, которые берут намерение ответа прямо из уведомления о звонке. Нажимает перебором (клик, тап, свайп) и проверяет, сработало ли. Если звонок был, а нажать не вышло, коротко дрожит и говорит о неудаче. Когда звонка нет, жест молча остаётся обычным жестом SandFly. Чтобы команды работали с погасшим экраном, включи на странице скрипта «Не отключать при выключенном экране». Назначаются в Команды → Скрипты.',
  minApiVersion = 6,
  testedApiVersion = 7,
  keepLoaded = true,
  permissions = { 'screen', 'actions', 'speech', 'input', 'system', 'java', 'notifications' },
  commands = {
    { id = 'answer', title = 'Ответить на звонок' },
    { id = 'answer_video', title = 'Ответить видео' },
    { id = 'hangup', title = 'Завершить звонок' },
  },
}

-- ===== журнал =====

local function log(s)
  pcall(sf.log.info, s)
end

-- ===== запись в файл =====

-- Logcat на телефоне хранит несколько минут, а звонок разбирается постфактум. Ключевые
-- решения пишутся ещё и в файл в папке скрипта: его можно снять через adb в любой момент.
local JOURNAL = '/data/user/0/io.github.aaron_gh.sandfly/files/calls.journal'
local ioClasses = nil
local ioFailed = false
local dayStamp = ''

local function journal(s)
  log(s)
  if java == nil or ioFailed then return end
  if ioClasses == nil then
    local ok, cls = pcall(function()
      return {
        file = java.import('java.io.File'),
        writer = java.import('java.io.FileWriter'),
      }
    end)
    if not ok or cls == nil or cls.file == nil or cls.writer == nil then
      ioFailed = true
      return
    end
    ioClasses = cls
  end
  pcall(function()
    -- файл нужен на сутки разбора, дальше он начинается заново и не растёт
    local today = os.date('%Y%m%d')
    local append = today == dayStamp
    dayStamp = today
    local f = ioClasses.file(JOURNAL)
    local dir = f:getParentFile()
    if dir and not dir:exists() then dir:mkdirs() end
    local w = ioClasses.writer(f, append)
    w:write(os.date('%d.%m %H:%M:%S ') .. s .. '\n')
    w:close()
  end)
end

-- ===== окна и узлы =====

local function windows()
  local ok, list = pcall(sf.screen.windows)
  if ok and type(list) == 'table' then return list end
  return {}
end

local function txt(n)
  local t = nil
  pcall(function() t = n.text end)
  if t == nil or t == '' then
    pcall(function() t = n.contentDescription end)
  end
  if t == nil then return '' end
  return tostring(t)
end

local function pkgOf(n)
  local p = nil
  pcall(function() p = n.packageName end)
  return p
end

local function boundsOf(n)
  local b = nil
  pcall(function() b = n.bounds end)
  if b and b.left and b.right and b.top and b.bottom then return b end
  return nil
end

local function shortId(n)
  local id = ''
  pcall(function() id = tostring(n.id or '') end)
  if id:find('/') then id = id:match('/(.*)$') end
  return id
end

-- Однострочное описание узла для журнала.
local function brief(n)
  if n == nil then return 'нет' end
  local b = boundsOf(n)
  local bs = ''
  if b then bs = '(' .. b.left .. ',' .. b.top .. '-' .. b.right .. ',' .. b.bottom .. ')' end
  local cl = ''
  pcall(function() cl = tostring(n.className or ''):match('([%w_]+)$') or '' end)
  local clk = false
  pcall(function() clk = n.clickable end)
  return cl .. '#' .. shortId(n) .. ' pkg=' .. tostring(pkgOf(n)) .. ' clk=' .. tostring(clk) ..
    ' t="' .. txt(n):gsub('[\r\n]+', ' '):sub(1, 60) .. '" ' .. bs
end

-- Пакет или имя приложения в тексте любого узла до пяти уровней выше.
local function belongsTo(n, names)
  local p = pkgOf(n)
  if p then
    for name in pairs(names) do
      if p == name or p:find(name, 1, true) then return true, p end
    end
  end
  local cur = n
  for level = 1, 5 do
    local ok, parent = pcall(function() return cur:parent() end)
    if not ok or parent == nil then break end
    cur = parent
    local pp = pkgOf(cur)
    if pp then
      for name in pairs(names) do
        if pp == name or pp:find(name, 1, true) then return true, pp end
      end
    end
    local s = txt(cur):lower()
    for name in pairs(names) do
      if s:find(name:lower(), 1, true) then return true, pp end
    end
  end
  return false, p
end

local function findIn(root, list)
  for j = 1, #list do
    local ok, items = pcall(function() return root:findAll(list[j], 14) end)
    if ok and type(items) == 'table' then
      for k = 1, #items do
        local cl = false
        pcall(function() cl = items[k].clickable end)
        if cl then return items[k] end
      end
    end
  end
  return nil
end

-- Поиск по всем окнам: только узлы наших приложений.
local function findLabeled(list, names)
  local wins = windows()
  for i = 1, #wins do
    local w = wins[i]
    if w and w.root then
      local item = findIn(w.root, list)
      if item and belongsTo(item, names) then return item end
    end
  end
  return nil
end

-- Только по служебным id и только в окне своего приложения.
local function findIds(list, names)
  local wins = windows()
  for i = 1, #wins do
    local w = wins[i]
    local rp = w and w.root and tostring(pkgOf(w.root)) or ''
    local mine = false
    for name in pairs(names) do
      if rp == name or rp:find(name, 1, true) then mine = true end
    end
    if mine then
      for j = 1, #list do
        local ok, item = pcall(function() return w.root:find(list[j]) end)
        if ok and item then return item end
      end
    end
  end
  return nil
end

-- ===== строки уведомлений =====
-- Уведомление в шторке: строка expandableNotificationRow, в ней app_name_text
-- с именем приложения и кнопки android:id/action0, action1. Узлы помечены
-- пакетом SystemUI, поэтому строку ищем по имени приложения в app_name_text.

local function rowActions(row)
  local out = {}
  local ok, items = pcall(function() return row:findAll({ kind = 'clickable' }, 12) end)
  if ok and type(items) == 'table' then
    for k = 1, #items do
      local t = txt(items[k]):gsub('[\r\n]+', ' ')
      if t ~= '' then out[#out + 1] = t end
    end
  end
  if #out == 0 then return 'нет кликабельных' end
  return table.concat(out, ' / ')
end

-- Первая кнопка в строке, подходящая под запросы.
local function rowButtonRows(qs, pairQ, tag, quiet)
  local found = nil
  local wins = windows()
  for i = 1, #wins do
    local w = wins[i]
    if w and w.root then
      local ok, heads = pcall(function() return w.root:findAll({ id = 'app_name_text' }, 40) end)
      if ok and type(heads) == 'table' then
        for k = 1, #heads do
          local h = heads[k]
          local name = txt(h):lower()
          local mine = false
          for _, nn in ipairs(VOIP_NAME_LIST) do
            if name:find(nn, 1, true) then mine = true end
          end
          if mine then
            local row = nil
            pcall(function() row = h:parent() end)
            if row then
              local btn = findIn(row, qs)
              local pair = (pairQ == nil) or (findIn(row, pairQ) ~= nil)
              if btn and pair then
                if not quiet then log(tag .. ': строка ' .. name .. ', кнопка ' .. brief(btn)) end
                found = btn
                return found
              end
              if btn and not quiet then
                log(tag .. ': строка ' .. name .. ' без парной кнопки, кнопки: ' .. rowActions(row))
              end
            end
          end
        end
      end
    end
  end
  return found
end

-- Что лежит в строках наших приложений: нужно, чтобы переименование кнопок
-- превращалось в строчку журнала, а не в гадание.
local function logVoipRows(tag)
  local wins = windows()
  local rows = 0
  for i = 1, #wins do
    local w = wins[i]
    if w and w.root then
      local ok, heads = pcall(function() return w.root:findAll({ id = 'app_name_text' }, 40) end)
      if ok and type(heads) == 'table' then
        for k = 1, #heads do
          local name = txt(heads[k]):lower()
          for _, nn in ipairs(VOIP_NAME_LIST) do
            if name:find(nn, 1, true) then
              local row = nil
              pcall(function() row = heads[k]:parent() end)
              if row then
                rows = rows + 1
                log(tag .. ': строка ' .. name .. ' → ' .. rowActions(row))
              end
              break
            end
          end
        end
      end
    end
  end
  if rows == 0 then log(tag .. ': строк наших приложений не найдено, окон=' .. #wins) end
end

-- ===== нажатие перебором =====

-- Направление по подсказке слайдера: «Проведите вверх», «Свайпните вправо»…
-- Подсказку принёс скрипт для 解说 (evidence\jieshuo\call-answer-main.lua):
-- там WhatsApp принимается жестом по узлу с текстом «Проведите вверх».
local function slideDir(n)
  local s = txt(n):lower()
  if s:find('вниз') then return 'down' end
  if s:find('вверх') then return 'up' end
  if s:find('влево') or s:find('налево') then return 'left' end
  if s:find('вправо') or s:find('направо') then return 'right' end
  return 'right'
end

-- Составной жест по точкам: пауза в начале, потом плавное проведение.
local function swipeAlong(b, dir, hold, total)
  if b == nil then return false end
  local cx = math.floor((b.left + b.right) / 2)
  local cy = math.floor((b.top + b.bottom) / 2)
  local x1, y1, x2, y2
  if dir == 'right' then
    x1, y1, x2, y2 = b.left + 110, cy, b.right - 60, cy
  elseif dir == 'left' then
    x1, y1, x2, y2 = b.right - 110, cy, b.left + 60, cy
  elseif dir == 'up' then
    x1, y1, x2, y2 = cx, b.bottom - 110, cx, b.top + 60
  else
    x1, y1, x2, y2 = cx, b.top + 110, cx, b.bottom - 60
  end
  local pts = {}
  local steps = 12
  for i = 0, steps do
    pts[#pts + 1] = { x = math.floor(x1 + (x2 - x1) * i / steps), y = math.floor(y1 + (y2 - y1) * i / steps) }
  end
  local ok, res = pcall(sf.touch.gesture, { { points = pts, start = hold, duration = total } })
  return ok and res ~= false
end

-- Узел-подсказка слайдера: тянем в ту сторону, которую он сам называет.
local function pressSlide(item, done, tag)
  local b = boundsOf(item)
  if b == nil then return nil end
  local dir = slideDir(item)
  log(tag .. ': подсказка ' .. txt(item):gsub('[\r\n]+', ' '):sub(1, 40) .. ' → тянем ' .. dir)
  local order = { { 250, 1500 }, { 120, 700 }, { 500, 2500 } }
  for i = 1, #order do
    swipeAlong(b, dir, order[i][1], order[i][2])
    sf.sleep(1300)
    if done() then
      log(tag .. ': слайд ' .. dir .. ' (' .. order[i][2] .. ' мс) — цель достигнута')
      return 'slide-' .. dir
    end
    log(tag .. ': слайд ' .. dir .. ' (' .. order[i][2] .. ' мс) — цели нет')
  end
  -- если в эту сторону не реагировало, пробуем противоположную: мало ли что
  -- нарисовано на экране
  local other = ({ right = 'left', left = 'right', up = 'down', down = 'up' })[dir]
  swipeAlong(b, other, 250, 1500)
  sf.sleep(1300)
  if done() then
    log(tag .. ': слайд ' .. other .. ' — цель достигнута')
    return 'slide-' .. other
  end
  log(tag .. ': слайд ' .. other .. ' — цели нет')
  return nil
end

-- Систематический поиск дорожки: раз мы не знаем, на какой высоте нарисован
-- бегунок, проходим несколькими высотами подряд и останавливаемся, когда
-- появилось подтверждение разговора. Кадр экрана для этого не нужен.
local function sweep(b, done, tag, dir, count)
  local heights = { 1.03, 0.92, 0.78, 0.55, 0.32, 0.12 }
  local h = b.bottom - b.top
  local n = count or #heights
  if n > #heights then n = #heights end
  for i = 1, n do
    local y = math.floor(b.top + h * heights[i])
    local bb = { left = b.left, right = b.right, top = y - 40, bottom = y + 40 }
    if swipeAlong(bb, dir, 250, 1300) then
      sf.sleep(1300)
      if done() then
        log(tag .. ': слайд ' .. dir .. ' на высоте ' .. y .. ' — цель достигнута')
        return y
      end
    end
    log(tag .. ': слайд ' .. dir .. ' на высоте ' .. y .. ' — цели нет')
  end
  return nil
end

-- item — узел, done() говорит, достигнута ли цель (а не «исчезла ли кнопка»:
-- 20:09 свайп вверх убрал кнопку слайдера Вайбера, но звонок не отвечался, а
-- 20:20 тот же свайп сбросил вызов). allowUp — разрешён ли свайп вверх: для
-- ответа он опасен, там это жест сброса.
-- Возвращает способ или nil.
local function pressWays(item, done, tag, allowUp)
  if item == nil then return nil end
  local b = boundsOf(item)
  local ways = { {
    name = 'клик',
    run = function()
      local ok, res = pcall(sf.screen.click, item)
      return ok and res == true
    end,
  } }
  if b then
    local cx = math.floor((b.left + b.right) / 2)
    local cy = math.floor((b.top + b.bottom) / 2)
    local lowY = b.bottom - math.floor((b.bottom - b.top) * 0.12)
    ways[#ways + 1] = {
      name = 'тап в центр',
      run = function()
        local ok, res = pcall(sf.touch.tap, cx, cy)
        return ok and res ~= false
      end,
    }
    -- Дорожку ищем перебором высот: без снимка экрана неизвестно, на какой
    -- высоте нарисован бегунок.
    ways[#ways + 1] = {
      name = 'слайд вправо по высотам',
      run = function()
        if sweep(b, done, tag, 'right', 5) then return true end
        if sweep(b, done, tag, 'left', 2) then return true end
        return false
      end,
    }
    if allowUp then
      ways[#ways + 1] = {
        name = 'свайп вверх',
        run = function()
          local ok, res = pcall(sf.touch.swipe, cx, lowY, cx, b.top + math.floor((b.bottom - b.top) * 0.06), 900)
          return ok and res ~= false
        end,
      }
    end
    ways[#ways + 1] = {
      name = 'долгое нажатие',
      run = function()
        local ok, res = pcall(sf.touch.longPress, cx, cy, 700)
        return ok and res ~= false
      end,
    }
  end
  for i = 1, #ways do
    local did = ways[i].run()
    sf.sleep(1300)
    if done() then
      log(tag .. ': способ ' .. ways[i].name .. ' — цель достигнута')
      return ways[i].name
    end
    log(tag .. ': способ ' .. ways[i].name .. ' вернул ' .. tostring(did) .. ', цели нет')
  end
  return nil
end

-- ===== пакеты и запросы =====

local VOIP = {
  ['com.viber.voip'] = true,
  ['tw.nekomimi.nekogram'] = true,
  ['org.telegram.messenger'] = true,
  ['org.telegram.messenger.web'] = true,
  ['org.telegram.messenger.web3'] = true,
  ['com.whatsapp'] = true,
  ['com.whatsapp.w4b'] = true,
  ['com.facebook.orca'] = true,
  ['com.facebook.katana'] = true,
  ['com.skype.raider'] = true,
  ['com.skype.consumer'] = true,
  ['org.thoughtcrime.securesms'] = true,
  ['com.discord'] = true,
}

-- Имена приложений в заголовках строк уведомлений.

local PHONE_APPS = {
  ['com.android.dialer'] = true,
  ['com.google.android.dialer'] = true,
  ['com.android.server.telecom'] = true,
  ['com.android.server.telecomui'] = true,
  ['com.hb.dialer.free'] = true,
}

local PHONE_ANY_IDS = {
  { id = 'two_button_answer_button' },
  { id = 'two_button_decline_button' },
  { id = 'incall_end_call' },
  { id = 'videocall_end_call' },
  { id = 'incoming_swipe_to_answer_container' },
  { id = 'end_call_button' },
  { id = 'end_call' },
}

local function phoneWindow()
  local wins = windows()
  for i = 1, #wins do
    local w = wins[i]
    if w and w.root then
      if PHONE_APPS[tostring(pkgOf(w.root))] == true then return true end
    end
  end
  for i = 1, #PHONE_ANY_IDS do
    local ok, item = pcall(sf.screen.find, PHONE_ANY_IDS[i])
    if ok and item then return true end
  end
  return false
end

-- Уведомление о звонке. Его присылает сам SandFly в onNotification: категория «call»,
-- либо в тексте слово про звонок. Это единственный надёжный признак вызова при
-- выключенном экране: окон приложений тогда не видно, а значок строки состояния
-- появляется не всегда. Хранится пакет и время последнего такого уведомления.
local NOTICE_TTL = 180000
local callNotice = nil
local noticeClock = 0

local function nowMs()
  local ok, t = pcall(function() return os.time() * 1000 end)
  if ok and t then
    if t - noticeClock > 30000 then noticeClock = t else noticeClock = noticeClock + 1000 end
    return noticeClock
  end
  return 0
end

local function looksLikeCall(s)
  if s == nil then return false end
  local t = s:lower()
  for _, w in ipairs({ 'звон', 'вызов', 'вызова', 'call', 'входящ', 'videocall', 'voip' }) do
    if t:find(w, 1, true) then return true end
  end
  return false
end

local function rememberNotice(info, text)
  local p = info and tostring(info.package or '') or ''
  if VOIP[p] ~= true then return end
  local cat = info and tostring(info.category or '') or ''
  local line = table.concat({ info and info.title or '', info and info.text or '', text or '' }, ' ')
  if cat ~= 'call' and not looksLikeCall(line) then return end
  callNotice = { pkg = p, at = nowMs(), line = line:gsub('[\r\n]+', ' '):sub(1, 90) }
  journal('уведомление о звонке: ' .. p .. ' категория=' .. cat .. ' «' .. callNotice.line .. '»')
end

local function noticeFresh()
  if callNotice == nil then return false end
  if nowMs() - callNotice.at > NOTICE_TTL then
    callNotice = nil
    return false
  end
  return true, callNotice.pkg
end

pcall(function()
  sf.onNotification(function(info, text)
    pcall(rememberNotice, info, text)
  end)
end)

-- Живёт ли на экране окно звонка или значок уведомления нашего приложения.
-- Значки сидят в окне строки состояния, а sf.screen.find смотрит только
-- активное окно: кадр 21:46 показал стол с двумя значками звонков, а скрипт
-- твердил «звонка не видно», потому что в ленчере значка нет.
local function voipHint()
  if noticeFresh() then return true, 'уведомление ' .. callNotice.pkg end
  local wins = windows()
  for i = 1, #wins do
    local w = wins[i]
    if w and w.root then
      local p = tostring(pkgOf(w.root))
      for name in pairs(VOIP) do
        if p == name then return true, 'окно ' .. i end
      end
      for _, nn in ipairs(VOIP_NAME_LIST) do
        local ok, item = pcall(function()
          return w.root:find({ contains = 'уведомление ' .. nn, field = 'description' })
        end)
        if ok and item then return true, 'значок ' .. nn .. ' в окне ' .. i end
      end
    end
  end
  return false
end

-- Показан ли вообще экран: при тёмном экране остаётся только оболочка системы.
-- Нужено затем, чтобы не водить пальцем по несуществующему слайдеру, а сразу
-- звать системную команду, которая работает без касаний.
local function screenDark()
  local wins = windows()
  if #wins == 0 then return true end
  for i = 1, #wins do
    local w = wins[i]
    if w and w.root then
      local p = tostring(pkgOf(w.root))
      if p ~= '' and p ~= 'com.android.systemui' and p ~= 'android' then return false end
    end
  end
  return true
end

local function runSystem(id)
  local ok, res = pcall(sf.commands.run, id)
  return ok and res == true
end

-- Звонок был, а нажать не вышло: коротко говорим о неудаче и пишем, что
-- действительно на экране — по этой строке подбирается новое имя кнопки.
local function missed(tag)
  journal(tag .. ': не вышло')
  logVoipRows(tag)
  local wins = windows()
  for i = 1, #wins do
    local w = wins[i]
    log(tag .. ': окно ' .. i .. ' пакет=' .. (w and w.root and tostring(pkgOf(w.root)) or 'нет корня'))
  end
  journal(tag .. ': экран тёмный=' .. tostring(screenDark()) .. ', уведомление=' ..
    tostring(noticeFresh()) .. (callNotice and (' «' .. callNotice.line .. '»') or ''))
  pcall(sf.vibrate, { 60, 90, 60 })
  pcall(sf.speak, 'не вышло')
end

-- Кнопки на экране звонка. Подписи — корнями: переводчики меняют слова без
-- обновления приложения.
local ANSWER_IDS = {
  { id = 'phone_answer' },
  { id = 'phone_image_answer' },
  { id = 'call_screen_answer_call' },
  { id = 'answer_call_button' },
  { id = 'answer_btn' },
  { id = 'btn_answer' },
  { id = 'acceptButton' },
}

local ANSWER_Q = {
  { contains = 'ответ', field = 'description', kind = 'clickable' },
  { contains = 'прин', field = 'description', kind = 'clickable' },
  { contains = 'подня', field = 'description', kind = 'clickable' },
  { contains = 'answer', field = 'description', kind = 'clickable' },
  { contains = 'accept', field = 'description', kind = 'clickable' },
  { contains = 'ответ', field = 'text', kind = 'clickable' },
  { contains = 'прин', field = 'text', kind = 'clickable' },
  { contains = 'подня', field = 'text', kind = 'clickable' },
}

local HANGUP_IDS = {
  { id = 'phone_end_call' },
  { id = 'phone_image_decline' },
  { id = 'call_screen_end_call' },
  { id = 'end_call_button' },
  { id = 'decline_btn' },
}

local HANGUP_Q = {
  { contains = 'заверш', field = 'description', kind = 'clickable' },
  { contains = 'законч', field = 'description', kind = 'clickable' },
  { contains = 'отбой', field = 'description', kind = 'clickable' },
  { contains = 'отклон', field = 'description', kind = 'clickable' },
  { contains = 'повес', field = 'description', kind = 'clickable' },
  { contains = 'сброс', field = 'description', kind = 'clickable' },
  { contains = 'hang up', field = 'description', kind = 'clickable' },
  { contains = 'end call', field = 'description', kind = 'clickable' },
  { contains = 'decline', field = 'description', kind = 'clickable' },
  { contains = 'покинь', field = 'description', kind = 'clickable' },
  { contains = 'заверш', field = 'text', kind = 'clickable' },
  { contains = 'отбой', field = 'text', kind = 'clickable' },
  { contains = 'отклон', field = 'text', kind = 'clickable' },
}

-- Служебные имена кнопок в собственной разметке уведомления о звонке (снято
-- 19.12.2026 с установленной сборки tw.nekomimi.nekogram 13.4.6). В шторке узлы
-- помечены пакетом SystemUI, поэтому ищем их не по окну, а внутри строки.
local ANSWER_BTN_IDS = { { id = 'answer_btn' }, { id = 'answer_text' } }
local DECLINE_BTN_IDS = { { id = 'decline_btn' }, { id = 'decline_text' } }

-- Списки для поиска внутри строки уведомления: сначала имена разметки, потом слова.
local function withIds(qs, ids)
  local out = {}
  for i = 1, #ids do out[#out + 1] = ids[i] end
  for i = 1, #qs do out[#out + 1] = qs[i] end
  return out
end

local ANSWER_ROW = withIds(ANSWER_Q, ANSWER_BTN_IDS)
local HANGUP_ROW = withIds(HANGUP_Q, DECLINE_BTN_IDS)

-- Подсказки нарисованных слайдеров: «Проведите вверх», «Свайпните вправо».
local SLIDE_Q = {
  { contains = 'проведите', kind = 'clickable' },
  { contains = 'свайп', kind = 'clickable' },
  { contains = 'swipe', kind = 'clickable' },
  { contains = 'проведите' },
  { contains = 'свайп' },
  { contains = 'swipe' },
}

local VIDEO_IDS = {
  { id = 'videoCallButtonView' },
  { id = 'videoCallButtons' },
}

local VIDEO_Q = {
  { contains = 'видео', field = 'description', kind = 'clickable' },
  { contains = 'с видео', field = 'description', kind = 'clickable' },
  { contains = 'видеозвонок', field = 'description', kind = 'clickable' },
  { contains = 'video', field = 'description', kind = 'clickable' },
  { contains = 'видео', field = 'text', kind = 'clickable' },
}

-- ===== ядро =====

-- Стоит ли экран звонка нашего приложения.
local function voipWindowUp()
  local wins = windows()
  for i = 1, #wins do
    local w = wins[i]
    if w and w.root then
      local p = tostring(pkgOf(w.root))
      for name in pairs(VOIP) do
        if p == name then return true end
      end
    end
  end
  return false
end

-- Идёт ли разговор: в окне приложения видна красная кнопка. Это признак
-- соединения, а не исчезновения кнопки: свайп мог убрать кнопку, не ответив.
local function callActive()
  return (findIds(HANGUP_IDS, VOIP) or findLabeled(HANGUP_Q, VOIP)) ~= nil
end

-- Любая кнопка звонка в окне приложения.
local function callUiVisible()
  return (findIds(ANSWER_IDS, VOIP) or findLabeled(ANSWER_Q, VOIP) or
    findIds(HANGUP_IDS, VOIP) or findLabeled(HANGUP_Q, VOIP)) ~= nil
end

-- Функция проверки после каждого способа нажатия. source — 'screen' (жали
-- кнопку на экране звонка) или 'shade' (жали кнопку в строке уведомления).
local function goal(kind, source)
  if kind == 'hangup' then
    return function()
      if callUiVisible() then return false end
      if source == 'shade' then
        return rowButtonRows(HANGUP_ROW, nil, 'тихо', true) == nil
      end
      return true
    end
  end
  return function()
    if callActive() then return true end
    if source == 'shade' then
      return (rowButtonRows(ANSWER_ROW, HANGUP_ROW, 'тихо', true) == nil) and voipWindowUp()
    end
    return false
  end
end

-- kind = 'answer' | 'hangup' | 'video'; allowShade — можно раскрывать шторку.
local function tryVoip(kind, allowShade)
  local ids, qs, pair
  if kind == 'answer' then
    ids, qs, pair = ANSWER_IDS, ANSWER_ROW, HANGUP_ROW
  elseif kind == 'hangup' then
    ids, qs, pair = HANGUP_IDS, HANGUP_ROW, nil
  else
    ids, qs, pair = VIDEO_IDS, VIDEO_Q, nil
  end
  local tag = 'voip ' .. kind

  -- 1. Экран звонка: сначала служебные id, потом подписи.
  local item = findIds(ids, VOIP) or findLabeled(qs, VOIP)
  if item then
    log(tag .. ': на экране ' .. brief(item))
    local how = pressWays(item, goal(kind, 'screen'), tag .. ' экран', kind ~= 'answer')
    if how then return 'screen:' .. how end
    log(tag .. ': экранную кнопку провести не удалось ни одним способом')
  elseif allowShade then
    log(tag .. ': экрана звонка с кнопкой не видно')
  end

  -- 2. Нарисованный слайдер: узел с подсказкой «Проведите …».
  local hint = findLabeled(SLIDE_Q, VOIP)
  if hint then
    local how = pressSlide(hint, goal(kind, 'screen'), tag .. ' слайдер')
    if how then return 'screen:' .. how end
    log(tag .. ': слайдер не поддался')
  end
  if not allowShade then return nil end

  -- 3. Шторка: строка нашего приложения, в ней обе кнопки.
  -- Повторяем раскрытие: в 20:19 шторка открылась, но строк в ней не было,
  -- видимо, список окон ещё не успел обновиться.
  local btn = nil
  for attempt = 1, 2 do
    local ok, opened = pcall(sf.system.notifications)
    if ok and opened ~= false then
      sf.sleep(attempt == 1 and 900 or 1700)
      btn = rowButtonRows(qs, pair, tag .. ' попытка ' .. attempt)
      if btn == nil then
        log(tag .. ': попытка ' .. attempt .. ' — окон ' .. #windows() .. ', нужной кнопки нет')
      else
        break
      end
    else
      log(tag .. ': шторка не открылась, попытка ' .. attempt)
    end
    sf.sleep(400)
  end
  if btn == nil then
    log(tag .. ': нужной кнопки в шторке нет')
    logVoipRows(tag)
    pcall(sf.system.back)
    return nil
  end
  local how = pressWays(btn, goal(kind, 'shade'), tag .. ' шторка', kind ~= 'answer')
  pcall(sf.system.back)
  if how then return 'shade:' .. how end
  log(tag .. ': кнопку уведомления провести не удалось')
  return nil
end

-- ===== команды =====

-- Подсветить экран, чтобы на нём появились кнопки звонка: через Shizuku или root, если
-- SandFly их видит. Жестов не делает, только будит дисплей. sf.system.shizuku — из
-- версии 7, отсюда pcall: в старой сборке скрипт должен работать без подсветки.
local function wakeScreen()
  local ok, state = pcall(sf.system.shizuku)
  if not ok or state ~= 'ready' then
    journal('экран не подсветить: доступ к клавишам = ' .. tostring(state))
    return false
  end
  local done = pcall(sf.keys.press, 'wakeup')
  if done then sf.sleep(1200) end
  journal('подсветка экрана: ' .. tostring(done))
  return done and true or false
end

-- Ответ или сброс вслепую: экран тёмный, подсветить нечем, проверять результат не по
-- чему. Системная команда SandFly берёт намерение прямо из уведомления и касаний не
-- требует, так что попытка стоит того — но честно пишем, что проверки не было.
local function blindTry(kind, tag)
  local id = kind == 'answer' and 'ANSWER_CALL' or 'END_CALL'
  if not runSystem(id) then
    journal(tag .. ': вслепую ' .. id .. ' не запустилась')
    return nil
  end
  journal(tag .. ': вслепую ' .. id .. ', проверить нечем — экран тёмный')
  return 'blind:' .. id
end

-- Последний довод при горящем экране: системные команды SandFly. На сборке от 23.12 они
-- берут намерение ответа или сброса прямо из уведомления о звонке, а не по подписи
-- кнопки. Проверка — по экрану звонка: красная кнопка появилась (для ответа) или пропала
-- (для сброса) — значит, звонок взят.
local function trySystem(kind, tag)
  local id = kind == 'answer' and 'ANSWER_CALL' or 'END_CALL'
  if not runSystem(id) then
    journal(tag .. ': системная команда ' .. id .. ' не запустилась')
    return nil
  end
  sf.sleep(1600)
  if kind == 'answer' then
    if callActive() then
      journal(tag .. ': ' .. id .. ' — звонок снят')
      return 'system:' .. id
    end
    if not callUiVisible() and not noticeFresh() then
      journal(tag .. ': ' .. id .. ' — звонка больше нет, но и разговора тоже')
      return nil
    end
    journal(tag .. ': ' .. id .. ' — красной кнопки не видно')
    return nil
  end
  if not callUiVisible() then
    journal(tag .. ': ' .. id .. ' — кнопок звонка больше нет')
    return 'system:' .. id
  end
  journal(tag .. ': ' .. id .. ' — кнопки звонка на месте')
  return nil
end

sf.onCommand('answer', function()
  local hint, why = voipHint()
  journal('команда ответ: признак=' .. tostring(hint) .. ' (' .. tostring(why) ..
    '), экран тёмный=' .. tostring(screenDark()))
  if hint then
    local how = nil
    if screenDark() then
      -- по тёмному экрану свайпы вести не по чему: сначала будим дисплей, и только
      -- если будить нечем, идём вслепую через уведомление
      if wakeScreen() then
        how = tryVoip('answer', true) or trySystem('answer', 'ответ')
      else
        how = blindTry('answer', 'ответ')
      end
    else
      how = tryVoip('answer', true) or trySystem('answer', 'ответ')
    end
    if how then
      journal('ответил через ' .. how)
      return
    end
  end
  if phoneWindow() then
    journal('телефон: ANSWER_CALL')
    runSystem('ANSWER_CALL')
    return
  end
  if hint then missed('ответ') end
  journal('звонка не видно: hint=' .. tostring(hint))
  return false
end)

sf.onCommand('answer_video', function()
  local hint, why = voipHint()
  journal('команда видео: признак=' .. tostring(hint) .. ' (' .. tostring(why) ..
    '), экран тёмный=' .. tostring(screenDark()))
  if hint then
    local how = nil
    if not screenDark() then
      how = tryVoip('video', false)
      if how then
        journal('видео через ' .. how)
        return
      end
      how = tryVoip('answer', true) or trySystem('answer', 'видео')
    elseif wakeScreen() then
      how = tryVoip('video', false) or tryVoip('answer', true) or trySystem('answer', 'видео')
    else
      how = blindTry('answer', 'видео')
    end
    if how then
      sf.speak('Отвечаю голосовым')
      journal('ответил голосовым через ' .. how)
      return
    end
  end
  if phoneWindow() then
    runSystem('ANSWER_CALL')
    return
  end
  if hint then missed('видео') end
  return false
end)

sf.onCommand('hangup', function()
  local hint, why = voipHint()
  journal('команда завершить: признак=' .. tostring(hint) .. ' (' .. tostring(why) ..
    '), экран тёмный=' .. tostring(screenDark()))
  if hint then
    local how = nil
    if screenDark() then
      if wakeScreen() then
        how = tryVoip('hangup', true) or trySystem('hangup', 'завершение')
      else
        how = blindTry('hangup', 'завершение')
      end
    else
      how = tryVoip('hangup', true) or trySystem('hangup', 'завершение')
    end
    if how then
      journal('завершил через ' .. how)
      return
    end
  end
  if phoneWindow() then
    journal('телефон: END_CALL')
    runSystem('END_CALL')
    return
  end
  if hint then missed('завершение') end
  return false
end)

-- ===== пробы для агента =====

local File = nil
pcall(function() File = java.import('java.io.File') end)
local BASE = '/data/user/0/io.github.aaron_gh.sandfly/files/'
local seen = {}
local beats = 0

local function triggered(name)
  if File == nil then return false end
  local ok, f = pcall(function() return File(BASE .. name) end)
  if not ok or f == nil then return false end
  local e, ex = pcall(function() return f:exists() end)
  if not (e and ex) then return false end
  local m, tm = pcall(function() return f:lastModified() end)
  if not m then return false end
  if seen[name] == tm then return false end
  seen[name] = tm
  return true
end

local function logWindows(tag)
  local wins = windows()
  log(tag .. ': окон ' .. #wins)
  for i = 1, #wins do
    local w = wins[i]
    local t = ''
    pcall(function() t = tostring(w.title) end)
    log(tag .. ': окно ' .. i .. ' тип=' .. tostring(w and w.type) .. ' заголовок=' .. t ..
      ' пакет=' .. (w and w.root and tostring(pkgOf(w.root)) or 'нет корня'))
  end
end

local function logClickables(tag, limit)
  local wins = windows()
  local count = 0
  local line = {}
  for i = 1, #wins do
    local w = wins[i]
    if w and w.root then
      local ok, items = pcall(function() return w.root:findAll({ kind = 'clickable' }, limit or 60) end)
      if ok and type(items) == 'table' then
        for k = 1, #items do
          count = count + 1
          line[#line + 1] = count .. '. ' .. brief(items[k])
          if #line >= 8 then
            log(tag .. ' | ' .. table.concat(line, ' ;; '))
            line = {}
          end
        end
      end
    end
  end
  if #line > 0 then log(tag .. ' | ' .. table.concat(line, ' ;; ')) end
  log(tag .. ': итого кликабельных ' .. count)
end

sf.setInterval(function()
  if File == nil then return end
  if triggered('calls.scan') then
    local hint, why = voipHint()
    journal('scan: hint=' .. tostring(hint) .. ' (' .. tostring(why) .. '), экран тёмный=' ..
      tostring(screenDark()))
    logWindows('scan')
    logVoipRows('scan')
    logClickables('scan', 60)
    log('scan: конец')
  end
  if triggered('calls.shade') then
    log('shade: начало')
    local ok, opened = pcall(sf.system.notifications)
    if ok and opened ~= false then
      sf.sleep(900)
      logWindows('shade')
      logVoipRows('shade')
      logClickables('shade', 80)
      pcall(sf.system.back)
    else
      log('shade: шторка не открылась')
    end
    log('shade: конец')
  end
  if triggered('calls.answer') then
    local how = tryVoip('answer', true) or trySystem('answer', 'проба ответ')
    journal('проба ответ: итог ' .. tostring(how))
  end
  if triggered('calls.hang') then
    local how = tryVoip('hangup', true) or trySystem('hangup', 'проба завершить')
    journal('проба завершить: итог ' .. tostring(how))
  end
  -- Сердцебиение раз в десять минут: по файлу видно, жив ли скрипт в нужный момент и не
  -- снял ли его SandFly вместе с экраном. Пишется только пока скрипт загружен.
  beats = beats + 1
  if beats % 600 == 0 then
    journal('жив, часов на счётчике ' .. string.format('%.1f', beats / 60))
  end
end, 1000)

journal('Звонки 0.19 загружен, API ' .. tostring(sf.apiVersion))

-- Для офлайн-проверок на компьютере.
if SF_TEST then
  EXPORT = {
    manifest = manifest,
    VOIP = VOIP,
    PHONE_APPS = PHONE_APPS,
    ANSWER_IDS = ANSWER_IDS,
    ANSWER_Q = ANSWER_Q,
    ANSWER_ROW = ANSWER_ROW,
    HANGUP_ROW = HANGUP_ROW,
    HANGUP_IDS = HANGUP_IDS,
    HANGUP_Q = HANGUP_Q,
    VIDEO_IDS = VIDEO_IDS,
    VIDEO_Q = VIDEO_Q,
    PHONE_ANY_IDS = PHONE_ANY_IDS,
    belongsTo = belongsTo,
    findLabeled = findLabeled,
    findIds = findIds,
    pressWays = pressWays,
    rowButtonRows = rowButtonRows,
    voipHint = voipHint,
    phoneWindow = phoneWindow,
    tryVoip = tryVoip,
    trySystem = trySystem,
    screenDark = screenDark,
    noticeFresh = noticeFresh,
    rememberNotice = rememberNotice,
    looksLikeCall = looksLikeCall,
    journal = journal,
    clearNotice = function() callNotice = nil end,
  }
end
