-- Э-доставка: быстрый ход по товарам сетки, с прокруткой за край экрана.
-- Версия 25: свайпы вверх и вниз освобождены — они ходят по объектам, как в других
-- приложениях. По товарам ведут жесты, которые назначает пользователь.
--
-- id сняты 30.11.2026 с живого дерева (скрипт treedump) и сверены с разметкой APK:
--   cardView        карточка товара (список, корзина, похожие)
--     name, price, productWeight, ratingAndCountry, favoriteButton
--     basket        ряд количества: addBtn (плюс), subtractBtn (минус),
--                   number_counter (1 шт / 2.6 кг), isBasketImage (в корзину)
--   recyclerView    список (в каталоге и в корзине id одинаковый)
-- Спиннера (spinner) на карточке списка в 3.12.0 нет: прежний скрипт жал в него,
-- то есть в пустоту.
--
-- ВАЖНО: жестов плюс/минус/корзина здесь специально НЕ назначено — с них в v16-v17
-- начались задержки на каждый свайп. Команды живут в меню SandFly.

local manifest = {
  id = 'by.edostavka.quicknav',
  name = 'Э-доставка',
  author = 'Cuber',
  version = '25',
  description = 'Карточка читается как на экране и без лишних слов: сначала сумма, потом название, фасовка (масса), рейтинг и страна, и сколько уже в корзине. С 25 версии свайпы вверх и вниз принадлежат читалке: они ходят по объектам, как в других приложениях. По товарам ведут жесты, которые назначает пользователь: команды «Э-доставка: Товар вперёд» и «Э-доставка: Товар назад» видны в SandFly → Команды → Скрипты, там же им даётся любой жест, и назначение переживает обновление скрипта. Прежние привязки 24 версии, стоявшие в манифесте, скрипт снимает сам при загрузке. Шаг идёт по снимку списка — один обход экрана на вход и по одному обновлению на свайп, вместо прежнего поиска названия у каждой карточки. На краю списка скрипт сам прокручивает его точным переходом к ряду (а если ряд не определён — проворотом страницы) и через треть секунды садится на новую карточку, а не ждёт в цикле до полутора секунд. Управление «Товары» из списка управлений чтения убрано, переключатель хода — в меню SandFly: «Ход по товарам: вкл/выкл»; выключенный ход не молчит, а ведёт обычный шаг по объектам. Команды в меню: Плюс один, Минус один, В корзину, Открыть корзину, Вернуть автосмену. Значок валюты говорит byn, мягкие переносы убраны.',
  minApiVersion = 6,
  testedApiVersion = 7,
  apps = { 'by.e_dostavka.edostavka' },
  permissions = { 'screen', 'speech', 'input', 'actions', 'java' },

  -- управление чтением не нужно; жесты не прописаны: их назначает пользователь
  commands = {
    -- С 25 версии свайпы вверх и вниз свободны. Жест команде даёт пользователь:
    -- Команды видны в SandFly → Команды → Скрипты как «Э-доставка: Товар вперёд» и
    -- «Э-доставка: Товар назад», там назначаются на любой жест и назначение
    -- переживает обновление скрипта. Снимать оставшуюся привязку 24 версии помогает
    -- releaseSwipes ниже: индекс манифеста живёт в prefs SandFly, одна замена файла
    -- его бы не поправила.
    { id = 'next', title = 'Товар вперёд' },
    { id = 'prev', title = 'Товар назад' },
    { id = 'walk', title = 'Ход по товарам: вкл/выкл', menu = true },
    { id = 'inc', title = 'Плюс один', menu = true },
    { id = 'dec', title = 'Минус один', menu = true },
    { id = 'add', title = 'В корзину', menu = true },
    { id = 'opencart', title = 'Открыть корзину', menu = true },
    { id = 'autoswitch', title = 'Вернуть автосмену режима', menu = true },
  },

  -- на входе в карточку озвучить одной фразой (карточка остаётся со своими кнопками):
  -- цена без пояснительного слова, название, фасовка (масса), рейтинг и страна,
  -- сколько в корзине
  rules = {
    { id = 'cardView', read = {
        { from = { id = 'price' } },
        { from = { id = 'name' } },
        { from = { id = 'productWeight' } },
        { from = { id = 'priceForOneSize' } },
        { from = { id = 'ratingAndCountry' } },
        { from = { id = 'number_counter' }, before = 'в корзине' },
      } },
    { id = 'addBtn', label = 'плюс', role = 'button' },
    { id = 'subtractBtn', label = 'минус', role = 'button' },
    { id = 'isBasketImage', label = 'в корзину', role = 'button' },
    { id = 'favoriteButton', label = 'в избранное', role = 'button' },
    { id = 'favoriteProductButton', label = 'в избранное', role = 'button' },
    { id = 'deleteProductButton', label = 'убрать из корзины', role = 'button' },
    { id = 'deleteAllButton', label = 'убрать все недоступные', role = 'button' },
    { id = 'bannerImage', label = 'баннер акции', role = 'button' },
    { id = 'contentView', label = 'Фото товара' },
  },
}

-- ===== 24: быстрый ход по товарам, как в Wildberries 0.42 =====
-- Устройство то же, что в WB, только карточки Э-доставки не носят номер в имени
-- (все они `cardView`), поэтому порядком служит снимок списка: карточки сортируются
-- по рядам и колонкам, а курсор — это место в этом порядке.
--
-- Шаг: focused() → карточка (до шести предков вверх, если фокус сел на цену или
-- название) → место в снимке → сосед по порядку → focus(). Дёшево: один снимок
-- экрана на вход, дальше только refresh. Прежний код (версии 22—23) на каждый
-- свайп заново обходил список и для каждой карточки искал внутри название, а на
-- краю крутил страницу и ждал в цикле до 12 раз по 100 мс — отсюда секунды на
-- свайп и риск не уложиться в 2000 мс команды.
--
-- Край списка: скрипт сам прокручивает `recyclerView` — сначала точным
-- `scrollToPosition` по ряду и колонке (у Э-доставки они есть, это RecyclerView),
-- если не вышло — обычным `scrollForward`/`scrollBackward`, — и через 300 мс в
-- таймере переснимает список и садится на новую карточку. Ждать внутри команды
-- нельзя: `sf.sleep` в команде на телефоне не спит (замер WB 05.12 22:42), поэтому
-- ожидание оформлено таймером.
--
-- Жест для хода назначает пользователь. Пока в манифесте стоит привязка (индекс
-- 24 версии), SandFly смотрит связку скрипта раньше, чем собственное назначение
-- свайпа (GestureController.java:1968), и свайп не доходит до обычной навигации.
-- Поэтому releaseSwipes ниже снимает эти привязки сам, без переустановки скрипта.
-- Переключатель хода — в меню SandFly, «Ход по товарам: вкл/выкл»: выключенный ход
-- не молчит, а ведёт обычный шаг по объектам.

-- Каталог Android/data/by.e_dostavka.edostavka на телефоне отсутствует целиком, и
-- создать его из приложения не выходит (Android 11+ его перекрывает), поэтому
-- журнал пишется в свою папку SandFly — она проверена на Wildberries.
local WLOG = '/sdcard/Android/data/io.github.aaron_gh.sandfly/files/ed-walk.log'
local edIo, edLines = nil, 0

local function edLog(...)
  local parts = {}
  for i = 1, select('#', ...) do
    parts[i] = tostring(select(i, ...))
  end
  local line = table.concat(parts, ' ')
  pcall(sf.log.info, 'ход: ' .. line)
  if not java then return end
  if not edIo then
    local ok, io = pcall(function()
      return { file = java.import('java.io.File'), writer = java.import('java.io.FileWriter') }
    end)
    if not ok then return end
    edIo = io
  end
  edLines = edLines + 1
  local fresh = edLines % 200 == 1
  pcall(function()
    -- каталог Android/data/<пакет>/files у приложения мог ещё не существовать:
    -- FileWriter каталогов не создаёт, и журнал молча не писался (проверено 06.12
    -- 01:15: файла ed-walk.log на телефоне не было вовсе)
    local f = edIo.file(WLOG)
    local dir = f:getParentFile()
    if dir and not dir:exists() then dir:mkdirs() end
    local w = edIo.writer(f, not fresh)
    w:write(os.date('%H:%M:%S') .. ' ' .. line .. '\n')
    w:close()
  end)
end

local function edSid(n)
  local id = ''
  pcall(function() id = tostring(n.id or '') end)
  if id:find('/') then id = id:match('/(.*)$') end
  return id
end

-- Обычная навигация по объектам руками скрипта: если ход выключен или край списка
-- оказался пуст, жест должен идти «следующему объекту», а не молчать. Сам жест
-- назначен пользователем, и SandFly для такой команды назад его не отдаёт.
local function edNative(forward)
  local ok = pcall(sf.commands.run, forward and 'NEXT' or 'PREVIOUS')
  edLog('обычная навигация', forward and 'вперёд' or 'назад', ok and 'ок' or 'не вышла')
  return ok
end
-- Ход по товарам ВКЛЮЧЕН по умолчанию: команда доходит до скрипта только там, где
-- пользователь сам назначил жест. Освободить жест, не снимая назначения, — пункт
-- меню «Ход по товарам: вкл/выкл».
local function edWalkOff()
  return sf.storage.get('walk_off') == '1'
end

-- ===== 25: свайпы вверх и вниз возвращены читалке =====
-- Манифест 24 версии привязывал «Товар вперёд» к свайпу вниз, а «Товар назад» к
-- свайпу вверх. SandFly спрашивает связку скрипта раньше, чем собственное
-- назначение жеста (GestureController.java:1968), поэтому свайп не доходил до
-- обычной навигации по объектам. Индекс манифеста лежит в prefs SandFly и из файла
-- скрипта не читается, так что одна замена файла привязку бы не сняла: её снимает
-- sf.unbind, и запись остаётся в силе после обновления и перезапуска.
-- Список привязок берётся из живого манифеста через sf.manifest(), поэтому лишний
-- раз ничего не пишется, когда скрипт уже переустановлен с чистым манифестом.
local SWIPES = { { 'next', 'swipeDown' }, { 'prev', 'swipeUp' } }

-- жест в манифесте пишется строкой или списком, как его оставил автор скрипта
local function edBound(cmd, want)
  local g = cmd.gesture
  if type(g) == 'string' then return g == want end
  if type(g) == 'table' then
    for _, v in ipairs(g) do
      if v == want then return true end
    end
  end
  return false
end

local function releaseSwipes()
  local live = nil
  pcall(function() live = sf.manifest() end)
  local freed = 0
  for _, pair in ipairs(SWIPES) do
    local wanted = false
    if live and type(live.commands) == 'table' then
      for _, c in ipairs(live.commands) do
        if c.id == pair[1] and edBound(c, pair[2]) then wanted = true end
      end
    else
      -- живого манифеста не видно (старый API): снимаем наугад, это ничего не портит
      wanted = true
    end
    if wanted and pcall(sf.unbind, pair[1], { gesture = pair[2] }) then freed = freed + 1 end
  end
  -- переход на свои жесты: ход включаем, если он был выключен, когда свайпы ещё
  -- принадлежали скрипту
  if freed > 0 then sf.storage.set('walk_off', '0') end
  return freed
end

local ed = { items = nil, ord = nil, at = -100000, keep = 8000,
             box = nil, boxTop = nil, boxBottom = nil, seen = {} }

-- карточка по узлу: сам узел или один из шести предков
local function edCardOf(node)
  if not node then return nil end
  if edSid(node) == 'cardView' then return node end
  local cur = node
  for _ = 1, 6 do
    local ok, p = pcall(cur.parent, cur)
    if not ok then break end
    cur = p
    if not cur then break end
    if edSid(cur) == 'cardView' then return cur end
  end
  return nil
end

-- карточка под фокусом: нужна и ходу, и командам корзины (плюс, минус, в корзину)
local function cardUnderFocus()
  local ok, f = pcall(sf.screen.focused)
  if not ok then return nil end
  return edCardOf(f)
end

-- карточка из снимка ещё жива: узел после прокрутки пересобирается, и старый
-- handle может указывать на товар, которого давно нет на экране
local function edAlive(it)
  local ok, r = pcall(it.node.refresh, it.node)
  if not ok or not r then return false end
  local b = r.bounds
  if not b then return false end
  if math.abs(b.top - it.top) > 40 or math.abs(b.left - it.left) > 40 then return false end
  it.node = r
  return true
end

-- видно ли достаточно карточки: не меньше половины в прокручиваемой области
local function edShown(it)
  if not ed.boxBottom then return true end
  local h = it.bottom - it.top
  if h <= 0 then return false end
  local top = math.max(it.top, ed.boxTop or 0)
  local bot = math.min(it.bottom, ed.boxBottom)
  if bot <= top then return false end
  return (bot - top) / h >= 0.5
end

local function edKey(it)
  return math.floor(it.top / 8) .. ':' .. math.floor(it.left / 8)
end

-- снимок списка: карточки в порядке чтения (ряд сверху вниз, внутри ряда слева
-- направо). Делается на вход, после прокрутки и когда курсор потерян.
local function edScan()
  local ok, found = pcall(sf.screen.findAll, { id = 'cardView' }, 120)
  if not ok or not found then return nil end
  local items = {}
  for _, n in ipairs(found) do
    local b = n.bounds
    if b and (b.bottom - b.top) >= 200 and (b.right - b.left) >= 200 then
      local row, col = nil, nil
      pcall(function()
        local ci = n.collectionItem
        if ci then row, col = ci.row, ci.column end
      end)
      items[#items + 1] = {
        node = n, top = b.top, bottom = b.bottom, left = b.left, right = b.right,
        row = row, col = col,
      }
    end
  end
  if #items == 0 then return nil end
  table.sort(items, function(a, b)
    if math.abs(a.top - b.top) > 60 then return a.top < b.top end
    return a.left < b.left
  end)
  for i, it in ipairs(items) do it.i = i end
  -- прокручиваемый контейнер и его границы: одна поездка вверх по предкам
  local cur, boxH = items[1].node, nil
  for _ = 1, 8 do
    if not cur then break end
    local sc = false
    pcall(function() sc = cur.scrollable end)
    if sc then
      local b = cur.bounds
      if b then
        ed.box, ed.boxTop, ed.boxBottom = cur, b.top, b.bottom
        boxH = b.bottom - b.top
      end
      break
    end
    local okp, p = pcall(cur.parent, cur)
    if not okp then break end
    cur = p
  end
  ed.at = sf.clock()
  ed.items = items
  return items, boxH
end

-- место в списке у того, что сейчас под фокусом
local function edCursor()
  local ok, f = pcall(sf.screen.focused)
  if not ok or not f then return nil end
  local card = edCardOf(f)
  if not card then return nil end
  local b = card.bounds
  if not b then return nil end
  for _, it in ipairs(ed.items or {}) do
    if math.abs(it.top - b.top) < 8 and math.abs(it.left - b.left) < 8 then
      return it
    end
  end
  return nil
end

-- куда садиться, когда фокус был вне карточек: ближайшая по ходу
local function edNearest(forward)
  local ok, f = pcall(sf.screen.focused)
  if not ok or not f then return nil end
  local b = f.bounds
  if not b then return nil end
  local cy = (b.top + b.bottom) / 2
  local best, bd = nil, nil
  for _, it in ipairs(ed.items or {}) do
    local c = (it.top + it.bottom) / 2
    local d = forward and (c - cy) or (cy - c)
    if d > 8 and (not bd or d < bd) then best, bd = it, d end
  end
  return best
end

local edPend = nil
local edLand

local function edScroll(target, forward)
  if not ed.box then
    local ok, n = pcall(sf.screen.find, { id = 'recyclerView', scrollable = true })
    if ok then ed.box = n end
  end
  if not ed.box then return false end
  local jumped = false
  if target.row then
    local col = forward and 1 or (target.col or 1)
    local row = forward and (target.row + 1) or math.max(1, target.row - 1)
    pcall(function() jumped = ed.box:scrollTo(row, col) end)
  end
  if not jumped then
    if forward then
      pcall(ed.box.scrollForward, ed.box)
    else
      pcall(ed.box.scrollBackward, ed.box)
    end
  end
  return true
end

edLand = function(was, forward, tries, t0)
  local items = edScan()
  if items then
    local pick = nil
    for _, it in ipairs(items) do
      if edShown(it) and not ed.seen[edKey(it)] then
        if not pick or (forward and it.top < pick.top) or ((not forward) and it.top > pick.top) then
          pick = it
        end
      end
    end
    if not pick then
      for _, it in ipairs(items) do
        if edShown(it) then pick = it break end
      end
    end
    if pick and edAlive(pick) and pcall(pick.node.focus, pick.node) then
      ed.ord = pick.i
      edLog(forward and 'после прокрутки вперёд' or 'после прокрутки назад', 'i=' .. pick.i,
        'row=' .. tostring(pick.row), 'tries=' .. tries, 't=' .. (sf.clock() - t0) .. 'мс')
      return
    end
  end
  if tries < 2 then
    if not edScroll(was, forward) then
      edLog('край пуст', forward and 'вперёд' or 'назад', 'i=' .. tostring(was.i))
      edNative(forward)
      return
    end
    edPend = { was = was, forward = forward, tries = tries + 1, t0 = t0 }
    sf.setTimeout(function()
      local p = edPend
      edPend = nil
      if p then edLand(p.was, p.forward, p.tries, p.t0) end
    end, 300)
    return
  end
  edLog('край пуст', forward and 'вперёд' or 'назад', 'i=' .. tostring(was.i), 'tries=' .. tries)
  edNative(forward)
end

-- край списка: запоминаем, что уже видно, прокручиваем и заканчиваем таймером
local function edReveal(cur, forward, t0)
  ed.seen = {}
  for _, it in ipairs(ed.items or {}) do
    ed.seen[edKey(it)] = true
  end
  if not edScroll(cur, forward) then
    edLog('пусто', forward and 'вперёд' or 'назад', 'i=' .. cur.i, 'нет списка',
      't=' .. (sf.clock() - t0) .. 'мс')
    return false
  end
  edPend = { was = cur, forward = forward, tries = 0, t0 = t0 }
  sf.setTimeout(function()
    local p = edPend
    edPend = nil
    if p then edLand(p.was, p.forward, 1, p.t0) end
  end, 300)
  edLog('прокрутка', forward and 'вперёд' or 'назад', 'i=' .. cur.i, 'row=' .. tostring(cur.row))
  return true
end

local function edStep(forward, retry)
  if edWalkOff() then return false end
  local t0 = sf.clock()
  if (not ed.items) or (sf.clock() - ed.at > ed.keep) then
    if not edScan() then
      edLog('нет товаров', forward and 'вперёд' or 'назад', 't=' .. (sf.clock() - t0) .. 'мс')
      return false
    end
  end
  local cur = edCursor()
  if cur and not edAlive(cur) then
    ed.items = nil
    if not retry then return edStep(forward, true) end
    return false
  end
  if not cur then
    cur = edNearest(forward) or ed.items[forward and 1 or #ed.items]
    if not cur or not edAlive(cur) then
      ed.items = nil
      if not retry then return edStep(forward, true) end
      return false
    end
    if not pcall(cur.node.focus, cur.node) then return false end
    ed.ord = cur.i
    edLog('вход', forward and 'вперёд' or 'назад', 'i=' .. cur.i, 'row=' .. tostring(cur.row),
      't=' .. (sf.clock() - t0) .. 'мс')
    return true
  end
  local nxt = ed.items[cur.i + (forward and 1 or -1)]
  if nxt and edShown(nxt) then
    if not edAlive(nxt) then
      ed.items = nil
      if not retry then return edStep(forward, true) end
      return false
    end
    if not pcall(nxt.node.focus, nxt.node) then
      edLog('фокус не принят', 'i=' .. nxt.i)
      return false
    end
    ed.ord = nxt.i
    edLog(forward and 'шаг вперёд' or 'шаг назад', 'i=' .. cur.i .. '->' .. nxt.i,
      'row=' .. tostring(nxt.row), 'h=' .. math.floor(nxt.bottom - nxt.top),
      't=' .. (sf.clock() - t0) .. 'мс')
    return true
  end
  return edReveal(cur, forward, t0)
end

-- Регистрация команды, которой нет в манифесте, для SandFly ошибка, и она
-- выключает скрипт целиком (замер 05.12 23:51: на старом манифесте 23 скрипт упал
-- на `sf.onCommand('next', ...)` и получил «Turned off after repeated errors»,
-- то есть лишился не только хода, но и всех подписей). Поэтому каждую команду
-- регистрируем с проверкой: чего нет в установленном манифесте — то молчит.
local function onCmd(id, fn)
  local ok, err = pcall(sf.onCommand, id, fn)
  if not ok then
    edLog('нет команды в манифесте: ' .. id)
  end
end

-- Шаг не получился (ход выключен, карточек нет, край пуст): жест идёт обычной
-- навигации по объектам через edNative, молчания нет.
local function edRun(forward)
  if edStep(forward) then return nil end
  if not edNative(forward) then return false end
  return nil
end

onCmd('next', function()
  return edRun(true)
end)
onCmd('prev', function()
  return edRun(false)
end)
-- Страховка на случай, пока в индексе SandFly лежит манифест 23 с управлением
-- «Товары»: если его выбрать, ход просто включается и шагает, молчания не будет.
onCmd('products', function(event)
  if edWalkOff() then
    sf.storage.set('walk_off', '0')
    ed.items, ed.ord = nil, nil
    sf.speak('ход по товарам включён')
  end
  return edRun(event.direction ~= 'previous')
end)
onCmd('walk', function()
  local off = not edWalkOff()
  sf.storage.set('walk_off', off and '1' or '0')
  ed.items, ed.ord = nil, nil
  sf.speak(off and 'ход по товарам выключен' or 'ход по товарам включён')
end)

-- Снимаем привязку свайпов вверх и вниз, если индекс SandFly ещё помнит её от 24
-- версии. Делается один раз за загрузку и молчит, когда привязки уже сняты или
-- скрипт переустановлен с чистым манифестом.
pcall(function()
  local freed = releaseSwipes()
  edLog('свайпы вверх и вниз', freed > 0 and ('привязок снято: ' .. freed) or 'свободны')
end)

-- снимок протухает по факту прокрутки, а не по времени
sf.onScroll(function(data)
  if data and data.package == 'by.e_dostavka.edostavka' then
    ed.items, ed.at = nil, -100000
  end
end)


-- ------------------------------------------------- корзина: настоящие кнопки

local function inside(node, name)
  if not node then return nil end
  return node:find({ id = name })
end

local function press(node)
  if not node then return false end
  if node:click() then return true end
  return node:tap() and true or false
end

local function counterOf(card)
  local c = inside(card, 'number_counter')
  if c and c.text and c.text ~= '' then return c.text end
  return nil
end

-- Плюс/минус: ряд addBtn/subtractBtn появляется только у товара в корзине.
local function bump(forward)
  local card = cardUnderFocus()
  if not card then
    sf.speak('нет товара под фокусом')
    return
  end
  local basket = inside(card, 'basket')
  local btn = basket and inside(basket, forward and 'addBtn' or 'subtractBtn')
  if btn then
    if not press(btn) then sf.speak('кнопка не нажалась') return end
  elseif forward then
    local add = basket and (inside(basket, 'isBasketImage') or inside(basket, 'addBtn'))
    if not add then sf.speak('нет кнопки корзины') return end
    if not press(add) then sf.speak('кнопка не нажалась') return end
  else
    sf.speak('этого товара нет в корзине')
    return
  end
  sf.setTimeout(function()
    local fresh = card:refresh()
    local text = counterOf(fresh or card)
    if text then
      sf.speak(text)
    elseif forward then
      sf.speak('добавлено')
    else
      sf.speak('убрано')
    end
  end, 350)
end

sf.onCommand('inc', function() bump(true) end)
sf.onCommand('dec', function() bump(false) end)

sf.onCommand('add', function()
  local card = cardUnderFocus()
  if not card then
    sf.speak('нет товара под фокусом')
    return
  end
  local have = counterOf(card)
  if have then
    sf.speak('уже в корзине, ' .. have)
    return
  end
  local basket = inside(card, 'basket')
  local add = basket and (inside(basket, 'isBasketImage') or inside(basket, 'addBtn'))
  if not add then
    sf.speak('нет кнопки корзины')
    return
  end
  if not press(add) then
    sf.speak('кнопка не нажалась')
    return
  end
  sf.setTimeout(function()
    local fresh = card:refresh()
    local text = counterOf(fresh or card)
    sf.speak(text and ('в корзине ' .. text) or 'добавлено')
  end, 350)
end)

sf.onCommand('opencart', function()
  local tab = sf.screen.find({ id = 'navigation_basket' })
  if not tab then
    sf.speak('нет кнопки корзины на экране')
    return false
  end
  if not press(tab) then sf.speak('не открылось') end
end)

-- ----------------------------------------------------------------- речь

local SOFT = '\194\173' -- мягкий перенос в названиях Э-доставки
local BYN = '\198\131'  -- значок валюты ƃ, как на Wildberries

sf.onFocus(function(item, text)
  if not text or text == '' then return nil end
  if not (text:find(SOFT, 1, true) or text:find(BYN, 1, true)) then return nil end
  local out = text:gsub(SOFT, ''):gsub(BYN, 'byn')
  if out ~= text then return out end
  return nil
end)

-- ------------------------------------------- управление чтения скрипт не выбирает

-- В версии 24 выбор управления чтения скриптом убран: свайпы скрипт перехватывает
-- сам, привязкой жеста в манифесте. Управление только создавало лишнюю строчку в
-- переключалке и конфликтовало с «Менять управление чтения автоматически».
-- Обработчик команды products в коде оставлен страховкой: пока в индексе SandFly
-- лежит манифест 23 и человек выберет управление «Товары», ход просто включится.
-- --------------------------- автосмену режима чтения отключаем только тут

-- Выбор режима чтения ломало вот это: у SandFly включена настройка
-- «Менять режим чтения автоматически», и когда фокус попадает в сетку товаров,
-- читалка молча переключает режим на «Строка и столбец» и попутно забывает
-- режим скрипта (SelectorController.setCurrentSetting обнуляет scriptControlKey).
-- Поэтому на входе в Э-доставку скрипт выключает автосмену и вход в табличную
-- навигацию, а на выходе включает обратно то, что было.
-- Пишем через сам класс настроек SandFly (SharedPreferencesUtils), а не файлом:
-- это тот же экземпляр, с которым работает читалка, поэтому остальные настройки
-- не затираются и изменение видно сразу.

local KEY_AUTO = 'pref_selector_auto_switch'
local KEY_TABLE = 'pref_auto_enter_table_navigation_key'
local STORED = 'autoswitch'
local prefscache = nil

local function prefs()
  if prefscache then return prefscache end
  local ok, SP = pcall(function()
    return java.import('com.google.android.accessibility.utils.SharedPreferencesUtils')
  end)
  if not ok or not SP then return nil end
  local ok2, TB = pcall(function()
    return java.import('com.google.android.marvin.talkback.TalkBackService')
  end)
  if not ok2 or not TB then return nil end
  local svc = TB:getInstance()
  if not svc then return nil end
  local ok3, p = pcall(function() return SP:getSharedPreferences(svc) end)
  if not ok3 or not p then return nil end
  prefscache = p
  return p
end

local function readBool(p, key, def)
  local ok, v = pcall(function() return p:getBoolean(key, def) end)
  if ok and v == true then return true end
  if ok and v == false then return false end
  return def
end

local function writeBool(p, key, value)
  local ok = pcall(function()
    local e = p:edit()
    e:putBoolean(key, value)
    e:apply()
  end)
  return ok
end

local function offAutoSwitch()
  local p = prefs()
  if not p then return false end
  if not sf.storage.get(STORED) then
    -- записываем настоящие значения один раз, чтобы не сохранить потом нули
    local auto = readBool(p, KEY_AUTO, true)
    local table_ = readBool(p, KEY_TABLE, false)
    sf.storage.set(STORED, (auto and '1' or '0') .. (table_ and '1' or '0'))
  end
  writeBool(p, KEY_AUTO, false)
  writeBool(p, KEY_TABLE, false)
  return true
end

local function onAutoSwitch(quiet)
  local saved = sf.storage.get(STORED)
  if not saved then
    if not quiet then sf.speak('автосмена и так включена') end
    return
  end
  local p = prefs()
  if p then
    writeBool(p, KEY_AUTO, saved:sub(1, 1) == '1')
    writeBool(p, KEY_TABLE, saved:sub(2, 2) == '1')
  end
  sf.storage.remove(STORED)
  if not quiet then sf.speak('автосмена режима чтения включена') end
end

sf.onAppEnter(function()
  offAutoSwitch()
  -- управление чтения скрипт не выбирает (с 24 версии): свайпы у него на привязке
end)

-- для скрипта, привязанного к приложению, это событие приходит и когда приложение
-- уходит с экрана, и когда скрипт выгружается (экран погас, SandFly на паузе)
sf.onAppLeave(function()
  onAutoSwitch(true)
end)

-- аварийный возврат: если что-то пошло не так и автосмена осталась выключенной
sf.onCommand('autoswitch', function()
  onAutoSwitch(false)
end)

-- для проверок на компьютере (test-edostavka.lua задаёт SF_TEST). На телефоне
-- SandFly такой переменной не заводит, поэтому блок молчит.
if SF_TEST then EXPORT = { manifest = manifest } end
