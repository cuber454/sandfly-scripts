-- Быстрая проверка логики озвучки Ozon (drafts/ru.cuber.ozon.lua): techName и clean.
-- Запуск: lua55 test-ozon.lua   (из папки drafts)
local ROOTDIR = './'
FIND = {}          -- что отдаёт sf.screen.find по ключу запроса
TIMERS = {}        -- отложенные вызовы скрипта
SPOKEN = {}        -- чем скрипт озвучил
CLOCK = 100000
_G.sf = {
  manifest = function()
    return { commands = { { id = 'price' }, { id = 'walk' }, { id = 'cart' }, { id = 'fav' },
                         { id = 'gotocart' }, { id = 'gotosearch' }, { id = 'cards' },
                         { id = 'cardnext' }, { id = 'cardprev' } } }
  end,
  onFocus = function(fn) FOCUS_HOOK = fn end,
  onClick = function(fn) CLICK_HOOK = fn end,
  onContentChange = function(fn) CHANGE_HOOK = fn end,
  onScroll = function(fn) SCROLL_HOOK = fn end,
  onSpeech = function(fn) SPEECH_HOOK = fn end,
  onAnnouncement = function(fn) ANNOUNCE_HOOK = fn end,
  onActions = function(fn) ACTIONS_HOOK = fn end,
  onCommand = function(id, fn)
    COMMAND_HOOKS = COMMAND_HOOKS or {}
    RAW_HOOKS = RAW_HOOKS or {}
    RAW_HOOKS[id] = fn
    -- команды, которые раскладывают шаг на подходы (таймеры), должны отработать
    -- целиком за один вызов теста
    COMMAND_HOOKS[id] = function(event)
      fn(event)
      if runTimersAll then runTimersAll() end
    end
  end,
  speak = function(t) SPOKEN[#SPOKEN + 1] = t end,
  speech = { isSpeaking = function() return SPEAKING == true end },
  setTimeout = function(fn) TIMERS[#TIMERS + 1] = fn end,
  setInterval = function(fn) TICK = fn end,
  sleep = function() end,
  run = function(fn) RUNS[#RUNS + 1] = fn; fn() end,
  touch = { swipe = function() SWIPES = (SWIPES or 0) + 1 end, tap = function() end,
    gesture = function(strokes) SWIPES = (SWIPES or 0) + 1
      if GESTURE_HOOK then GESTURE_HOOK(strokes) end
      return true
    end },
  ui = { choose = function(title, opts) CHOSEN = opts; return PICK end },
  clock = function() CLOCK = CLOCK + 100; return CLOCK end,
  log = { warn = function() end, info = function(m) LOGS = LOGS or {}; LOGS[#LOGS + 1] = m end },
  screen = {
    find = function(q)
      if q and q.matches then return FIND[q.matches] end
      if q and q.id then return FIND[q.id] end
      if q and q.text then return FIND['text:' .. q.text] end
      return nil
    end,
    findAll = function() return {} end, focused = function() return nil end,
    recognizeText = function() return FINDALL['ocr'] end,
    at = function() return AT end,
  },
  commands = {
    list = function() return { { id = 'SHOW_HIDE SCREEN', title = 'Отключить или включить экран' } } end,
    run = function(id) RUN_CMDS = RUN_CMDS or {}; RUN_CMDS[#RUN_CMDS + 1] = id; return true end,
  },
  storage = {
    get = function(k, f) return STORE[k] ~= nil and STORE[k] or f end,
    set = function(k, v) STORE[k] = v end,
    remove = function(k) STORE[k] = nil end,
  },
  onAppLeave = function(fn) LEAVE_HOOK = fn end,
}
STORE = {}
local function runTimers()
  local list = TIMERS
  TIMERS = {}
  for _, fn in ipairs(list) do fn() end
end
RUNS = {}
-- Older checks call the single price command; keep that accessor working.
local function syncCommandHook()
  _G.COMMAND_HOOK = { id = 'price', fn = COMMAND_HOOKS and COMMAND_HOOKS.price }
end
local rawDofile = dofile
_G.dofile = function(path)
  local r = rawDofile(path)
  syncCommandHook()
  return r
end
syncCommandHook()
SF_TEST = true
dofile(ROOTDIR .. 'ru.cuber.ozon.lua')
-- состояние скрипта (кэши, база выбора, таймер скана) живёт в локальных переменных,
-- поэтому перед каждой группой проверок скрипт перечитывается заново
local function reload()
  CLOCK = CLOCK + 5000
  dofile(ROOTDIR .. 'ru.cuber.ozon.lua')
end

local function runTimersMany(n)
  for round = 1, n do
    local list = TIMERS
    TIMERS = {}
    if #list == 0 then return end
    for _, fn in ipairs(list) do fn() end
  end
end

function runTimersAll()
  for round = 1, 12 do
    local list = TIMERS
    TIMERS = {}
    if #list == 0 then return end
    for _, fn in ipairs(list) do fn() end
  end
end

local function hasSpoken(want)
  for _, s in ipairs(SPOKEN) do
    if s == want then return true end
  end
  return false
end

local fails = 0
local function check(name, cond, detail)
  if cond then print('ok   ' .. name) else fails = fails + 1; print('FAIL ' .. name .. '  ->  ' .. tostring(detail)) end
end

local tech, clean = EXPORT.techName, EXPORT.clean
local strip = EXPORT.stripIds

check('идентификатор с русским хвостом очищен',
  strip('pdp.characteristicsV1.name_Артикул') == 'Артикул', strip('pdp.characteristicsV1.name_Артикул'))
check('префикс состояния убран из списка',
  strip('отмечено, controls.checkbox Флажок') == 'отмечено, Флажок', strip('отмечено, controls.checkbox Флажок'))
check('обычная фраза не тронута', strip('Доступны для заказа') == 'Доступны для заказа', strip('Доступны для заказа'))

-- имена разметки из живых деревьев Ozon
for _, s in ipairs({ 'grid', 'tile-name', 'tile-list-rating', 'tile-blackFridayStockbar',
  'priceDiscount', 'favorite-button', 'TileGrid2KebabIV', 'PagerIndicatorPosition.0',
  'messengerCounterV2', 'backgroundImageView', 'socialProfileCell_CENTER_BLOCK_TITLE',
  'CELL_LEFT_BLOCK_ICON', 'secondRight0', 'topDefault', 'thirdDefault', 'text', 'title',
  'subtitle', 'leftTitle', 'rightTitle', 'disclosure', 'productMedia', 'icon', 'bigPromoTimerView' }) do
  check('служебное: ' .. s, tech(s) == true, tech(s))
end

-- обычные надписи и названия товаров — не служебные
for _, s in ipairs({ 'Реклама', 'Корзина', 'Искать на Ozon', 'Носки Omsa мужские Eco, 10 пар',
  'Умное реле Zigbee 16A…', '  4.9  325 486 отзывов', 'Алексей М.', 'ул. Одинцова, 113',
  'В службе доставки', '2', '7', 'Скидки до 90%', 'Мой Ozon' }) do
  check('обычное: ' .. s, tech(s) == false, tech(s))
end

-- невидимый символ и длинное тире
check('невидимый символ убран', clean('\226\128\130\226\136\17271%') == '-71%', clean('\226\128\130\226\136\17271%'))
check('мягкий перенос убран', clean('мо\194\173локо') == 'молоко', clean('мо\194\173локо'))
check('обычный текст не тронут', clean('583 ед осталось') == '583 ед осталось')
check('word joiner убран', clean('a\226\128\160b') == 'ab', clean('a\226\128\160b'))
check('BOM убран', clean('\239\187\19180,42 BYN') == '80,42 BYN', clean('\239\187\19180,42 BYN'))
check('неразрывный пробел стал обычным', clean('80,42\194\160BYN') == '80,42 BYN', clean('80,42\194\160BYN'))

-- переписывание озвучки: подпись-мусор заменяется текстом узла
local function say(item, text) return FOCUS_HOOK(item, text) end
-- сборка текстов отложена: первый фокус ничего не меняет, onContentChange добирает
-- кэш, и второй фокус уже говорит собранное
local function say2(item, text)
  CLOCK = CLOCK + 1000            -- скан кэшей раз в 600 мс, не чаще
  FOCUS_HOOK(item, text)
  CHANGE_HOOK({})
  return FOCUS_HOOK(item, text)
end
check('служебная подпись отдаёт текст узла',
  say({ text = 'Носки Omsa мужские Eco, 10 пар' }, 'tile-name') == 'Носки Omsa мужские Eco, 10 пар',
  say({ text = 'Носки Omsa мужские Eco, 10 пар' }, 'tile-name'))
check('нормальная подпись не трогается', say({ text = 'что-то' }, 'Реклама') == nil, say({ text = 'что-то' }, 'Реклама'))
check('служебная подпись без человеческих слов молчит',
  say({ text = 'tileId=123' }, 'grid') == false, tostring(say({ text = 'tileId=123' }, 'grid')))
check('латинское название товара проходит', say({ text = 'iPhone' }, 'title') == 'iPhone', say({ text = 'iPhone' }, 'title'))
check('подпись совпадает с текстом — не меняем', say({ text = 'Реклама' }, 'Реклама') == nil, 'изменилось')
check('смесь названия и имени разметки оставляет название',
  say({ text = nil }, 'Изюм малаяр, tile-name') == 'Изюм малаяр',
  tostring(say({ text = nil }, 'Изюм малаяр, tile-name')))

reload()
-- главное за этот вечер: хук фокуса не имеет права ходить по дереву, за это
-- SandFly выключает скрипт. Ловушка считает каждый заход в дерево.
local CALLS = { children = 0, parent = 0, find = 0 }
local function trap()
  CALLS = { children = 0, parent = 0, find = 0 }
  return {
    text = nil,
    bounds = { top = 0, bottom = 100, left = 0, right = 100 },
    clickable = false,
    children = function() CALLS.children = CALLS.children + 1; return {} end,
    parent = function() error('хук полез к родителю') end,
    find = function() CALLS.find = CALLS.find + 1; return nil end,
  }
end
local okList, resList = pcall(FOCUS_HOOK, trap(), 'leftTitle, rightTitle')
check('верблюжий список имён хук не трогает: лечат правила', okList and resList == nil, tostring(resList))
local okBare, resBare = pcall(FOCUS_HOOK, trap(), 'Без ярлыка')
check('«Без ярлыка» без детей остаётся как есть', okBare and resBare == nil, tostring(resBare))
local okTech, resTech = pcall(FOCUS_HOOK, trap(), 'tile-name')
check('служебное имя без своего текста молчит', okTech and resTech == false, tostring(resTech))
local okGrid, resGrid = pcall(FOCUS_HOOK, trap(), 'tileId=856957085 grid Кнопка')
check('карточка без имени молчит, а не говорит «Кнопка»', okGrid and resGrid == false, tostring(resGrid))
check('хук не трогает дерево вообще', CALLS.children == 0 and CALLS.parent == 0 and CALLS.find == 0,
  'детей ' .. CALLS.children .. ', find ' .. CALLS.find)

-- то, что хук всё же делает: берёт собственный текст узла и чистит служебное
local function node(text, kids)
  return { text = text, children = function() return kids or {} end }
end
check('служебная подпись со своим текстом меняется на текст',
  say(node('Носки Omsa'), 'tile-name') == 'Носки Omsa', say(node('Носки Omsa'), 'tile-name'))
check('латинское название товара проходит', say(node('iPhone'), 'title') == 'iPhone', say(node('iPhone'), 'title'))
check('служебный собственный текст не подставляется', say(node('tileId=99'), 'grid') == false, tostring(say(node('tileId=99'), 'grid')))
check('нормальная подпись не трогается', say(node('что-то'), 'Реклама') == nil, say(node('что-то'), 'Реклама'))
check('текст чистится от невидимого символа',
  say({ text = 'x' }, '\226\128\130\226\136\17260%') == '-60%', say({ text = 'x' }, '\226\128\130\226\136\17260%'))

-- ------------------------- вариант товара в карточке -------------------------
local HANDLES = 0
AT = nil          -- что отдаёт sf.screen.at под центром строки цены
local function vnode(o)
  local b = o.bounds
  if b then
    b.top = b.top or 0
    b.bottom = b.bottom or (b.top + 70)
    b.left = b.left or 0
    b.right = b.right or 200
  end
  HANDLES = HANDLES + 1
  local n = { clickable = o.clickable, bounds = b, text = o.text, kids = o.kids or {},
              contentDescription = o.desc, id = o.id, handle = HANDLES, scrollable = o.scrollable }
  n.find = function(_, q)
    if q and q.id == 'image' and o.hasImage then return { text = nil } end
    if q and q.id then
      local function same(x)
        if type(x) ~= 'string' then return false end
        if x == q.id then return true end
        local tail = '/' .. q.id
        return x:sub(-#tail) == tail
      end
      for _, k in ipairs(n.kids) do
        if same(k.id) then return k end
        if k.find then
          local deep = k:find(q)
          if deep then return deep end
        end
      end
    end
    return nil
  end
  n.recognizeText = function() return o.ocr end
  n.parent = function() return o.parent end
  n.children = function() return n.kids end
  n.focus = function()
    FOCUS_MOVES = (FOCUS_MOVES or 0) + 1
    FOCUS_LAST = n
    if STEPS then STEPS[#STEPS + 1] = 'focus' end
    return true
  end
  return n
end

FINDALL = {}
sf.screen.findAll = function(q)
  if q and q.id == 'image' then return FINDALL['image'] or {} end
  if q and q.scrollable then return FINDALL['scrollable'] or {} end
  if q and q.id == 'tileGridItemCl' then return FINDALL['tiles'] or {} end
  if q and q.id == 'rootLl' then return FINDALL['carousel'] or {} end
  return {}
end

reload()
local row = vnode({ scrollable = true })
local squares, images = {}, {}
for i = 1, 3 do
  local sq = vnode({ clickable = true, parent = row, bounds = { top = 0, bottom = 260 }, hasImage = true })
  local img = vnode({ id = 'image', parent = sq })
  sq.kids = { img }
  squares[i], images[i] = sq, img
end
row.kids = { squares[1], squares[2], squares[3] }
FINDALL['image'] = images
FINDALL['scrollable'] = {}

-- номер ряда считается прямо в хуке: ни скана, ни таймера больше не нужно
check('второй вариант назван по положению',
  FOCUS_HOOK(squares[2], 'Вариант товара') == 'Вариант 2 из 3', FOCUS_HOOK(squares[2], 'Вариант товара'))
check('номер варианта важнее «Без ярлыка» от Ozon',
  FOCUS_HOOK(squares[3], 'Без ярлыка') == 'Вариант 3 из 3', FOCUS_HOOK(squares[3], 'Без ярлыка'))
check('первый вариант назван без всяких подсказок Ozon',
  FOCUS_HOOK(squares[1], 'Кнопка') == 'Вариант 1 из 3', FOCUS_HOOK(squares[1], 'Кнопка'))

reload()
-- как в 0.17: база ставится первым изменением экрана после входа в карточку,
-- фокус на плитке открывает окно в восемь секунд, перемену говорит клик
SPOKEN = {}
TIMERS = {}
FIND['^Размер'] = nil
FIND['^Цвет'] = { text = 'Цвет ХАКИ' }
FIND['pdp.priceV4.price'] = vnode({ kids = { vnode({ text = '40,00 BYN' }) } })
CHANGE_HOOK({})
check('первый проход только запоминает базу', #SPOKEN == 0, SPOKEN[1])
FOCUS_HOOK(squares[2], 'Вариант товара')
runTimersAll()
check('на наведении плитка молчит: только номер ряда', not hasSpoken('выбрано: Цвет ХАКИ'),
  table.concat(SPOKEN, ' | '))
FIND['^Цвет'] = { text = 'Цвет ЧЁРНЫЙ' }
FIND['pdp.priceV4.price'] = vnode({ kids = { vnode({ text = '44,19 BYN' }) } })
CLICK_HOOK(squares[2])
runTimersAll()
check('после выбора сказано и про цвет, и про цену',
  hasSpoken('Цвет ЧЁРНЫЙ, 44,19 BYN'), table.concat(SPOKEN, ' | '))

-- без события клика (Compose его не шлёт): достаточно изменения экрана
SPOKEN = {}
CLOCK = CLOCK + 2600
FIND['^Цвет'] = { text = 'Цвет Оливковый' }
CHANGE_HOOK({})
runTimersAll()
check('смена выбора озвучена без клика', SPOKEN[#SPOKEN] == 'Цвет Оливковый, 44,19 BYN', SPOKEN[#SPOKEN])

-- одна и та же строка выбора не повторяется
SPOKEN = {}
CLOCK = CLOCK + 3000
CHANGE_HOOK({})
check('без перемены молчим', #SPOKEN == 0, SPOKEN[1])

-- чип размера в ряду чипов: своя подпись и новая цена
SPOKEN = {}
CLOCK = CLOCK + 3000
local srow = vnode({})
local s1 = vnode({ clickable = true, parent = srow, bounds = { top = 0, bottom = 70 }, text = '52 RU, XL' })
local s2 = vnode({ clickable = true, parent = srow, bounds = { top = 0, bottom = 70 }, text = '56 RU, 2XL' })
srow.kids = { s1, s2 }
FIND['^Цвет'] = nil
FIND['^Размер'] = nil
FIND['pdp.priceV4.price'] = vnode({ kids = { vnode({ text = '44,19 BYN' }) } })
FOCUS_HOOK(s1, '52 RU, XL')
runTimersAll()
CLOCK = CLOCK + 3000                 -- кэш замера живёт 400 мс, не берём устаревшее
FIND['pdp.priceV4.price'] = vnode({ kids = { vnode({ text = '51,00 BYN' }) } })
CLICK_HOOK(s1)
runTimersAll()
CHANGE_HOOK({})
runTimersAll()
check('чип размера озвучен с новой ценой', SPOKEN[#SPOKEN] == '51,00 BYN', SPOKEN[#SPOKEN])

-- одинокая кнопка вне ряда таких же (например «В корзину») — скрипт молчит
SPOKEN = {}
CLOCK = CLOCK + 3000
TIMERS = {}
local lone = vnode({ clickable = true, bounds = { top = 0, bottom = 70 }, text = 'В корзину', parent = vnode({}) })
CLICK_HOOK(lone)
runTimers()
check('одинокая кнопка не озвучивается скриптом', #SPOKEN == 0, SPOKEN[1])

-- цена в выдаче нарисована: в дереве это строка без текста и без описания,
-- но с точными координатами. Команда распознаёт именно эти координата.
-- (замер 01.12.2026, выдача «изюм черный»: строка цены 28,1229-304,1300,
--  id=nil, text=nil, desc=nil, детей ноль; распознавание 183–539 мс)
reload()
SPOKEN = {}

-- карточка как в живом дереве: плитка → contentElementsVAL → строка цены
local function makeTile(priceText, rowBounds, under)
  TILESEQ = (TILESEQ or 0) + 1
  local tile = vnode({ clickable = true, id = 'tileGridItemCl', text = 'tileId=' .. (700000000 + TILESEQ),
    bounds = { top = 358, bottom = 1752, left = 0, right = 617 } })
  local ce = vnode({ id = 'contentElementsVAL', parent = tile,
    bounds = { top = 1229, bottom = 1584, left = 21, right = 596 } })
  local row = vnode({ parent = ce, bounds = rowBounds,
    ocr = (priceText == nil) and nil or { text = priceText,
      blocks = { { lines = { { text = priceText, bounds = rowBounds } } } } } })
  local name = vnode({ parent = ce, text = 'Изюм черный без косточек 1 кг', desc = 'tile-name',
    bounds = { top = 1372, bottom = 1512, left = 28, right = 589 } })
  ce.kids = { row, name }
  tile.kids = { ce }
  AT = under or row
  return tile, name, row, ce
end

local tile1, node1 = makeTile('22,88 ВУМ', { top = 1229, bottom = 1300, left = 28, right = 304 })
COMMAND_HOOK.fn({ node = node1 })
check('команда говорит распознанную цену карточки', hasSpoken('цена 22,88 BYN'), table.concat(SPOKEN, ' | '))

SPOKEN = {}
local tile2, node2 = makeTile('23,30 BYN 54,0= -56%', { top = 1229, bottom = 1300, left = 651, right = 1196 })
COMMAND_HOOK.fn({ node = node2 })
check('из строки с новой и старой ценой берётся первая', hasSpoken('цена 23,30 BYN'), table.concat(SPOKEN, ' | '))

SPOKEN = {}
local wrong = vnode({ id = 'ru.ozon.app.android:id/tapTags',
  bounds = { top = 139, bottom = 190, left = 0, right = 1240 } })
local tile3, node3 = makeTile('22,88 ВУМ', { top = 1229, bottom = 1300, left = 28, right = 304 }, wrong)
COMMAND_HOOK.fn({ node = node3 })
check('если под строкой цены чужой узел, цена не обещается, а называется причина',
  hasSpoken('цена под открытой панелью, закрой её'), table.concat(SPOKEN, ' | '))

SPOKEN = {}
local tile4, node4 = makeTile('9,64 ВУМ', { top = 253, bottom = 85, left = 28, right = 563 })
COMMAND_HOOK.fn({ node = node4 })
check('перевёрнутые границы при прокрутке — та же честная фраза',
  hasSpoken('карточка не целиком на экране'), table.concat(SPOKEN, ' | '))

SPOKEN = {}
local nav = vnode({ id = 'bottomNavigationTabsContainer',
  bounds = { top = 2433, bottom = 2772, left = 0, right = 1240 } })
FIND['bottomNavigationTabsContainer'] = nav
local tile5, node5 = makeTile('9,64 ВУМ', { top = 2637, bottom = 2708, left = 28, right = 563 }, nav)
COMMAND_HOOK.fn({ node = node5 })
check('строка под нижней навигацией не распознаётся вслепую',
  hasSpoken('цена под шапкой или панелью'), table.concat(SPOKEN, ' | '))

-- ряд, который накрыл чужой слой (не родитель и не ребёнок строки), тоже не
-- распознаём: распознавание читает то, что нарисовано сверху
SPOKEN = {}
FIND['bottomNavigationTabsContainer'] = nil
local sheet = vnode({ id = 'ru.ozon.app.android:id/reviewSheetV',
  bounds = { top = 2440, bottom = 2772, left = 0, right = 1240 } })
local tile6b, node6b = makeTile('9,64 ВУМ', { top = 2101, bottom = 2172, left = 28, right = 563 }, sheet)
COMMAND_HOOK.fn({ node = node6b })
check('ряд под чужим слоем не распознаётся, и это слышно',
  hasSpoken('цена под открытой панелью, закрой её'), table.concat(SPOKEN, ' | '))

-- а если под центром строки её родитель (блок подписей), строка читается: так
-- устроена карточка «Пакеты фасовочные», где цена раньше не звучала вовсе
SPOKEN = {}
local tile6c, node6c, row6c, ce6c = makeTile('7,21 ВУМ', { top = 2101, bottom = 2172, left = 28, right = 498 })
-- блок подписей в живой карточке накрывает свою строку цены: так у «Пакетов
-- фасовочных», где строка не является самостоятельной областью обхода
ce6c.bounds = { top = 2101, bottom = 2454, left = 21, right = 596 }
AT = ce6c
COMMAND_HOOK.fn({ node = node6c })
check('ряд, под которым его родитель, читается нормально', hasSpoken('цена 7,21 BYN'),
  table.concat(SPOKEN, ' | '))

SPOKEN = {}
local lone = vnode({ clickable = true, text = 'Каталог', bounds = { top = 2433, bottom = 2604 } })
COMMAND_HOOK.fn({ node = lone })
check('вне карточки команда говорит, что это не товар',
  hasSpoken('это не карточка товара'), table.concat(SPOKEN, ' | '))

SPOKEN = {}
local tile6, node6 = makeTile('', { top = 1229, bottom = 1300, left = 28, right = 304 })
COMMAND_HOOK.fn({ node = node6 })
check('пустое распознавание не выдаётся за цену', hasSpoken('цена не прочиталась'),
  table.concat(SPOKEN, ' | '))

SPOKEN = {}
local tile7, node7 = makeTile('22,88 ВУМ', { top = 1229, bottom = 1300, left = 28, right = 304 })
tile7.kids = {}
COMMAND_HOOK.fn({ node = node7 })
check('без блока подписей команда не угадывает', hasSpoken('в карточке нет строки цены'),
  table.concat(SPOKEN, ' | '))
check('команда объявлена под тем же id, что в манифесте',
  COMMAND_HOOK and COMMAND_HOOK.id == 'price', tostring(COMMAND_HOOK and COMMAND_HOOK.id))

-- плитка выдачи: озвучка склеена из имён разметки, внутри настоящие тексты
local tileNode = {
  text = nil,
  bounds = { top = 0, bottom = 400, left = 0, right = 600 },
  clickable = false,
  children = function()
    return { { text = 'Изюм малаяр без косточек' }, { text = '4.9  20659 отзывов' } }
  end,
}
check('карточка выдачи молчит: названия дают её текстовые узлы',
  FOCUS_HOOK(tileNode, 'grid, tile-name, tile-list-rating') == false,
  tostring(FOCUS_HOOK(tileNode, 'grid, tile-name, tile-list-rating')))
local emptyKids = {
  text = nil,
  bounds = { top = 0, bottom = 400, left = 0, right = 600 },
  clickable = false,
  children = function() return { { text = nil }, { text = nil } } end,
}
check('если детей без текстов нечем заменить, имена разметки просто выбрасываются',
  FOCUS_HOOK(emptyKids, 'grid, tile-name, 13,01 BYN') == '13,01 BYN',
  tostring(FOCUS_HOOK(emptyKids, 'grid, tile-name, 13,01 BYN')))

check('служебное имя с типом элемента тоже меняется на текст узла',
  say({ text = 'Послезавтра' }, 'ozonAddToCart Кнопка') == 'Послезавтра',
  say({ text = 'Послезавтра' }, 'ozonAddToCart Кнопка'))
check('служебное слово типа из подписи выкидывается',
  say({ text = nil }, 'Перейти Кнопка') == 'Перейти', tostring(say({ text = nil }, 'Перейти Кнопка')))

local deepTile = {
  text = nil,
  bounds = { top = 0, bottom = 400, left = 0, right = 600 },
  clickable = true,
  children = function()
    return {
      { text = nil, children = function()
          return { { text = 'Изюм малаяр без косточек' }, { text = '4.9  20659 отзывов' } }
        end },
    }
  end,
}
check('текстовый узел карточки говорит своё название',
  FOCUS_HOOK({ text = 'Изюм малаяр без косточек' }, 'tile-name') == 'Изюм малаяр без косточек',
  tostring(FOCUS_HOOK({ text = 'Изюм малаяр без косточек' }, 'tile-name')))

check('карточка выдачи без имени молчит, а не бормочет идентификатор',
  FOCUS_HOOK(deepTile, 'tileId=856957085 grid Кнопка') == false,
  tostring(FOCUS_HOOK(deepTile, 'tileId=856957085 grid Кнопка')))

-- объявления Ozon о изменении узла не проходят через хук фокуса: их глушит
-- хук речи, и только когда в реплике нет ничего, кроме имён разметки
check('объявление «grid» молчит', SPEECH_HOOK('grid') == false, tostring(SPEECH_HOOK('grid')))
check('объявление «tile-blackFridayStockbar» молчит',
  SPEECH_HOOK('tile-blackFridayStockbar') == false, tostring(SPEECH_HOOK('tile-blackFridayStockbar')))
check('объявление «grid» молчит', ANNOUNCE_HOOK({ text = 'grid' }) == false, tostring(ANNOUNCE_HOOK({ text = 'grid' })))
check('человеческое объявление проходит', ANNOUNCE_HOOK({ text = 'Чёрная пятница' }) == nil, tostring(ANNOUNCE_HOOK({ text = 'Чёрная пятница' })))
check('человеческая реплика через хук речи проходит',
  SPEECH_HOOK('Чёрная пятница') == nil, tostring(SPEECH_HOOK('Чёрная пятница')))
check('метка бейджа без номера говорит своё слово',
  say({ text = nil }, 'Продукт: -255163295, Чёрная пятница') == 'Чёрная пятница',
  tostring(say({ text = nil }, 'Продукт: -255163295, Чёрная пятница')))

-- меню действий узла больше не используется: корень плитки скрыт из обхода,
-- фокус на него не встаёт, и пункта там было не доискаться
reload()
SPOKEN = {}
check('скрипт не регистрирует меню действий узла', ACTIONS_HOOK == nil, tostring(ACTIONS_HOOK))

-- распознанная цена держится на карточку 20 секунд: второй вызов команды не
-- гоняет распознавание ещё раз (на телефоне это 150–650 мс на вызов)
local tile8, node8, row8 = makeTile('22,88 ВУМ', { top = 1229, bottom = 1300, left = 28, right = 304 })
local calls = 0
local orig = row8.recognizeText
row8.recognizeText = function(...) calls = calls + 1; return orig(...) end
COMMAND_HOOK.fn({ node = node8 })
COMMAND_HOOK.fn({ node = node8 })
check('повтор команды на той же карточке не гоняет распознавание заново', calls == 1, 'вызовов ' .. calls)
CLOCK = CLOCK + 5000
SCROLL_HOOK({})
COMMAND_HOOK.fn({ node = node8 })
check('прокрутка не стирает цену того же товара', calls == 1, 'вызовов ' .. calls)
CLOCK = CLOCK + 30000
COMMAND_HOOK.fn({ node = node8 })
check('через 20 секунд цена распознаётся снова', calls == 2, 'вызовов ' .. calls)

-- неудачная попытка живёт коротко: чаще всего ряд цены в этот момент заехал под
-- нижнюю навигацию, и после свайпа его надо пробовать снова
reload()
SPOKEN = {}
local tileF, nodeF, rowF = makeTile(nil, { top = 1229, bottom = 1300, left = 28, right = 304 })
local callsF = 0
local origF = rowF.recognizeText
rowF.recognizeText = function(...) callsF = callsF + 1; return origF(...) end
COMMAND_HOOK.fn({ node = nodeF })
COMMAND_HOOK.fn({ node = nodeF })
check('неудачу не пробуем дважды подряд', callsF == 1, 'вызовов ' .. callsF)
CLOCK = CLOCK + 5000
COMMAND_HOOK.fn({ node = nodeF })
check('через 4 секунду неудача повторяется', callsF == 2, 'вызовов ' .. callsF)

-- та же карточка под другим узлом: ключом служит tileId, а не узел
local tile9 = vnode({ clickable = true, id = 'ru.ozon.app.android:id/tileGridItemCl',
  text = 'tileId=732465643', bounds = { top = 358, bottom = 1752, left = 0, right = 617 } })
local ce9 = vnode({ id = 'ru.ozon.app.android:id/contentElementsVAL', parent = tile9,
  bounds = { top = 1229, bottom = 1584, left = 21, right = 596 } })
local row9 = vnode({ parent = ce9, bounds = { top = 1229, bottom = 1300, left = 28, right = 304 },
  ocr = { text = '22,88 ВУМ' } })
ce9.kids = { row9 }
tile9.kids = { ce9 }
AT = row9
local calls9 = 0
local orig9 = row9.recognizeText
row9.recognizeText = function(...) calls9 = calls9 + 1; return orig9(...) end
COMMAND_HOOK.fn({ node = vnode({ parent = ce9, text = 'Изюм', bounds = { top = 1372, bottom = 1512 } }) })
COMMAND_HOOK.fn({ node = row9 })
check('карточка узнаётся по tileId, а не по узлу', calls9 == 1, 'вызовов ' .. calls9)

-- число с пробелом внутри: «7, 35 BYN» из живого распознавания
SPOKEN = {}
local tile10, node10, row10 = makeTile('7, 35 ВУМ 168,34. -93%', { top = 1229, bottom = 1300, left = 28, right = 304 })
COMMAND_HOOK.fn({ node = node10 })
check('пробел внутри числа не ломает цену', hasSpoken('цена 7,35 BYN'), table.concat(SPOKEN, ' | '))

-- ------------------------- цена в первой фразе -------------------------
-- холодная карточка: таймер сначала читает цену, потом говорит карточку одной
-- фразой, поэтому «цена» стоит в начале и на самом первом касании
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local tileA, nameA, rowA, ceA = makeTile('22,88 ВУМ', { top = 1229, bottom = 1300, left = 28, right = 304 })
local saidA = FOCUS_HOOK(tileA, 'Стало дешевле, Изюм черный без косточек 1 кг, 4.9 13 578 отзывов')
check('холодная карточка молчит в хуке: строка соберётся в таймере', saidA == false, tostring(saidA))
runTimersAll()
check('цена стоит ПЕРВОЙ в той же фразе', hasSpoken('цена 22,88 BYN, Изюм черный без косточек 1 кг'),
  table.concat(SPOKEN, ' | '))
check('отдельной реплики про цену больше нет', not hasSpoken('цена 22,88 BYN'), table.concat(SPOKEN, ' | '))

-- если цену прочитать нельзя (ряд заехал под нижнюю навигацию), карточка всё
-- равно звучит: молчать она не имеет права
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
FIND['bottomNavigationTabsContainer'] = vnode({ id = 'bottomNavigationTabsContainer',
  bounds = { top = 1240, bottom = 2772, left = 0, right = 1240 } })
local tileE = makeTile('12,34 BYN', { top = 1229, bottom = 1300, left = 28, right = 304 })
FOCUS_HOOK(tileE, 'grid')
runTimersAll()
check('без цены карточка всё равно говорит название',
  hasSpoken('Изюм черный без косточек 1 кг'), table.concat(SPOKEN, ' | '))
FIND['bottomNavigationTabsContainer'] = nil

reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local tileB, nameB, rowB, ceB = makeTile('23,30 BYN 54,0= -56%', { top = 1229, bottom = 1300, left = 651, right = 1196 })
local saidB = FOCUS_HOOK(tileB, 'Изюм терма крупный без обработки 1кг, 4.9 30 539 отзывов')
runTimersAll()
check('холодная карточка не говорит «grid», даже пока диктор занят',
  saidB == false and not hasSpoken('grid'), table.concat(SPOKEN, ' | '))

reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local tileC, nameC, rowC, ceC = makeTile('11,11 ВУМ', { top = 1229, bottom = 1300, left = 28, right = 304 })
local tileD, nameD, rowD, ceD = makeTile('12,12 BYN 40,00 -30%', { top = 1229, bottom = 1300, left = 651, right = 1120 })
FOCUS_HOOK(tileC, 'Изюм малаяр без косточек, 4.9 20 659 отзывов')
FOCUS_HOOK(tileD, 'Изюм черный крупный 1 кг, 4.8 12 078 отзывов')
runTimersAll()
check('ушедшую карточку не говорим',
  not hasSpoken('цена 11,11 BYN, Изюм черный без косточек 1 кг'), table.concat(SPOKEN, ' | '))
check('на текущей карточке цена в начале строки',
  hasSpoken('цена 12,12 BYN, Изюм черный без косточек 1 кг'), table.concat(SPOKEN, ' | '))

reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
FOCUS_HOOK(vnode({ text = 'Каталог', bounds = { top = 2433, bottom = 2604 } }), 'Каталог')
runTimersAll()
check('на обычной кнопке цену не заказываем', #SPOKEN == 0, table.concat(SPOKEN, ' | '))

-- ------------------------- карточка одной остановкой -------------------------
-- живьём (speak-walk.txt) остановка говорила только «Список.»/имена разметки:
-- название приходилось доискиваться свайпом. Теперь остановка — корень плитки,
-- и хук собирает всю карточку одной строкой.
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local rowT = vnode({ bounds = { top = 1229, bottom = 1300, left = 28, right = 505 },
  kids = { vnode({ id = 'priceDiscount', text = '\226\128\130\226\136\17261%',
                   bounds = { top = 1236, bottom = 1297, left = 384, right = 505 } }) } })
local nameT = vnode({ text = 'Изюм черный без косточек 1 кг', desc = 'tile-name',
  bounds = { top = 1372, bottom = 1512, left = 28, right = 589 } })
local labelT = vnode({ text = '  Бренд проверен', desc = 'tile-list-labels',
  bounds = { top = 1300, bottom = 1372, left = 28, right = 589 } })
local stockT = vnode({ text = '591 ед осталось', desc = 'tile-blackFridayStockbar',
  bounds = { top = 1300, bottom = 1372, left = 28, right = 589 } })
local ratingT = vnode({ text = '  4.9  13 578 отзывов', desc = 'tile-list-rating',
  bounds = { top = 1512, bottom = 1584, left = 28, right = 589 } })
local ceT = vnode({ id = 'contentElementsVAL', bounds = { top = 1229, bottom = 1584, left = 21, right = 596 } })
ceT.kids = { rowT, labelT, stockT, nameT, ratingT }
local TILESEQT = (TILESEQT or 0) + 1
local tileT = vnode({ clickable = true, id = 'tileGridItemCl',
  text = 'tileId=' .. (900000000 + TILESEQT),
  bounds = { top = 358, bottom = 1752, left = 0, right = 617 } })
ceT.parent = tileT
local badgeT = vnode({ id = 'leftBottomBadge', text = 'ВАУ-ЦЕНЫ', parent = tileT,
  bounds = { top = 1248, bottom = 1304, left = 21, right = 291 } })
tileT.kids = { ceT, badgeT }
-- первая остановка молчит (кэша строки ещё нет, к дереву в хуке не лезем),
-- строка приходит из таймера: там бюджет 2 с, а не 30 мс
local saidT = FOCUS_HOOK(tileT, 'grid')
check('первая остановка плитки молчит: кэша строки ещё нет', saidT == false, tostring(saidT))
runTimersAll()
local WANT_CARD =
  'Изюм черный без косточек 1 кг, Бренд проверен, 591 ед осталось, 4.9 13 578 отзывов, скидка 61%, ВАУ-ЦЕНЫ'
check('корень плитки говорит собранную карточку, а не «grid»', hasSpoken(WANT_CARD),
  table.concat(SPOKEN, ' | '))
SPOKEN = {}; TIMERS = {}
local againT = FOCUS_HOOK(tileT, 'grid')
check('цена уже пробована и не читается: строка отдаётся сразу, а не молчит',
  againT == WANT_CARD, tostring(againT))
runTimersAll()
check('повтора той же карточки из таймера нет', not hasSpoken(WANT_CARD),
  table.concat(SPOKEN, ' | '))

-- та же карточка, но с читаемой строкой цены: цена встаёт в начало первой же фразы
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local tileW, nameW, rowW, ceW = makeTile('20,52 BYN 53,45 -61%',
  { top = 1229, bottom = 1300, left = 28, right = 505 })
FOCUS_HOOK(tileW, 'grid')
runTimersAll()
check('на первой же остановке цена в начале строки',
  hasSpoken('цена 20,52 BYN, Изюм черный без косточек 1 кг'), table.concat(SPOKEN, ' | '))
check('цена не дублируется отдельной репликой', not hasSpoken('цена 20,52 BYN'),
  table.concat(SPOKEN, ' | '))

-- строка скидки внутри карточки не шагает отдельной остановкой: скидка уже
-- вклеена в строку карточки словами. Озон кладёт её в промежуточную обёртку,
-- поэтому прямой родитель — не блок подписей (живое дерево 19.49.1)
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local tileY, nameY, rowY, ceY = makeTile('12,34 BYN', { top = 1229, bottom = 1300, left = 28, right = 304 })
local wrapY = vnode({ parent = ceY, bounds = { top = 1229, bottom = 1290, left = 28, right = 505 } })
local discY = vnode({ parent = wrapY, text = '\226\128\130\226\136\17280%', id = 'priceDiscount',
  bounds = { top = 1236, bottom = 1297, left = 384, right = 505 } })
local discZ = vnode({ parent = wrapY, text = '\226\128\130\226\136\17277%',
  bounds = { top = 1236, bottom = 1297, left = 28, right = 300 } })
wrapY.kids = { discY, discZ }
table.insert(ceY.kids, 1, wrapY)
local saidY = FOCUS_HOOK(discY, '\226\128\130\226\136\17280%')
check('скидка с id внутри карточки молчит', saidY == false, tostring(saidY))
local saidZ = FOCUS_HOOK(discZ, '\226\128\130\226\136\17277%')
check('скидка без id внутри карточки тоже молчит', saidZ == false, tostring(saidZ))
local pdp = vnode({ id = 'pdpPriceBlock', bounds = { top = 0, bottom = 400 } })
local outside = vnode({ id = 'priceDiscount', text = '\226\136\14610%', parent = pdp,
  bounds = { top = 100, bottom = 160 } })
check('скидка вне карточки остаётся слышной', FOCUS_HOOK(outside, '\226\136\14610%') == nil,
  tostring(FOCUS_HOOK(outside, '\226\136\14610%')))

-- ребёнок блока подписей молчит: его текст уже сказан на блоке одной строкой
reload()
local tileS, nameS, rowS, ceS = makeTile('22,88 ВУМ', { top = 1229, bottom = 1300, left = 28, right = 304 })
local kid = vnode({ parent = ceS, text = 'Изюм черный без косточек', desc = 'tile-name',
  bounds = { top = 1372, bottom = 1512, left = 28, right = 589 } })
check('название внутри блока молчит: оно уже сказано на блоке',
  FOCUS_HOOK(kid, 'tile-name') == false, tostring(FOCUS_HOOK(kid, 'tile-name')))
local ratingKid = vnode({ parent = ceS, text = '  4.9  13 578 отзывов', desc = 'tile-list-rating',
  bounds = { top = 1512, bottom = 1584, left = 28, right = 589 } })
check('рейтинг внутри блока молчит', FOCUS_HOOK(ratingKid, 'tile-list-rating') == false,
  tostring(FOCUS_HOOK(ratingKid, 'tile-list-rating')))
local other = vnode({ id = 'pdpRichContentRv', bounds = { top = 0, bottom = 70 } })
local orphan = vnode({ parent = other, text = 'Изюм черный без косточек', desc = 'tile-name',
  bounds = { top = 0, bottom = 70 } })
check('такое же название вне блока остаётся слышным',
  FOCUS_HOOK(orphan, 'tile-name') == 'Изюм черный без косточек',
  tostring(FOCUS_HOOK(orphan, 'tile-name')))

-- если строка цены обрезана при неполной прокрутке («52,8... -61%» без BYN),
-- вторая попытка идёт по всему блоку подписей
reload()
SPOKEN = {}
local tileR, nodeR, rowR, ceR = makeTile('52,8... -61%', { top = 1229, bottom = 1300, left = 28, right = 304 })
ceR.recognizeText = function() return { text = '20,52 BYN 53,45 -61%' } end
COMMAND_HOOK.fn({ node = nodeR })
check('обрезанную строку цены дочитывает из блока', hasSpoken('цена 20,52 BYN'),
  table.concat(SPOKEN, ' | '))

-- ------------------------- цена в начале строки карточки -------------------------
-- соседние карточки распознаются заранее, пока ты стоишь на одной и диктор
-- молчит; тогда на следующей карточке цена уже известна и встаёт в начало
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local RB = { top = 1229, bottom = 1300, left = 28, right = 505 }
local p1, n1, r1, c1 = makeTile('11,11 ВУМ', RB)
local p2, n2, r2, c2 = makeTile('12,12 BYN 40,00', RB)
FINDALL['tiles'] = { p1, p2 }
local calls = 0
for _, r in ipairs({ r1, r2 }) do
  local o = r.recognizeText
  r.recognizeText = function(...) calls = calls + 1; return o(...) end
end
FOCUS_HOOK(p1, 'Список.')
runTimersMany(40)
check('соседняя карточка распознаётся заранее', calls >= 2, 'вызовов ' .. calls)
SPOKEN = {}; TIMERS = {}
local said2 = FOCUS_HOOK(p2, 'Список.')
check('на заранее распознанной карточке цена стоит в начале строки',
  said2 == 'цена 12,12 BYN, Изюм черный без косточек 1 кг', tostring(said2))
runTimersAll()
check('отдельная реплика про цену больше не нужна', #SPOKEN == 0, table.concat(SPOKEN, ' | '))

-- строка цены заехала под липкую шапку поиска: границы правильные, а на
-- снимке виден только хвост без «BYN» (живой случай 02.12, карточка 1 выдачи)
reload()
SPOKEN = {}
FIND['etSearch'] = { bounds = { top = 191, bottom = 344, left = 196, right = 918 } }
local tileH, nodeH, rowH = makeTile('52,8... -61%', { top = 200, bottom = 271, left = 28, right = 505 })
local callsH = 0
local origH = rowH.recognizeText
rowH.recognizeText = function(...) callsH = callsH + 1; return origH(...) end
COMMAND_HOOK.fn({ node = nodeH })
check('цену под шапкой не распознаём и не выдумываем',
  callsH == 0 and hasSpoken('цена под шапкой или панелью'),
  'вызовов ' .. callsH .. ' | ' .. table.concat(SPOKEN, ' | '))
FIND['etSearch'] = nil

-- ------------------------- прогрев: цена первой -------------------------
-- цена не влезает в речевой хук (30 мс против 110–650 мс распознавания), поэтому
-- она может стоять ПЕРВОЙ только если распознана заранее. Прогрев стартует, когда
-- читалка стоит на строке поиска или чипе фильтра — то есть до первого касания
-- карточки.
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local RB2 = { top = 1229, bottom = 1300, left = 28, right = 505 }
local tileP = makeTile('12,12 BYN 40,00', RB2)
FINDALL['tiles'] = { tileP }
FOCUS_HOOK(vnode({ id = 'tagItemV3', bounds = { top = 342, bottom = 454, left = 56, right = 182 } }), 'Сортировка')
runTimersMany(30)
local saidP = FOCUS_HOOK(tileP, 'grid')
check('после прогрева цена стоит первой даже на самой первой карточке',
  saidP == 'цена 12,12 BYN, Изюм черный без косточек 1 кг', tostring(saidP))

-- второй бейдж («ИЗ-ЗА РУБЕЖА») отдельной остановкой не звучит: его слово
-- вклеено в строку карточки
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local tileQ, nameQ, rowQ, ceQ = makeTile('15,00 ВУМ', RB2)
local badge2 = vnode({ id = 'secondLeftBottomBadge', text = 'ИЗ-ЗА РУБЕЖА', parent = tileQ,
  bounds = { top = 1185, bottom = 1241, left = 21, right = 330 } })
table.insert(tileQ.kids, badge2)
local okQ = FOCUS_HOOK(badge2, 'Продукт: 2131267012, Из-за рубежа')
check('второй бейдж не говорит «Продукт: …» и не шумит отдельной остановкой',
  okQ == false, tostring(okQ))

-- карусельная плитка («Рекомендуем», «Похожие товары»): другой контейнер подписей,
-- smalltile_info_list внутри корня rootLl. До 0.62 такие карточки молчали: правила
-- прячут тексты по desc, а строку собирал только contentElementsVAL.
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local root = vnode({ clickable = true, id = 'rootLl',
  bounds = { top = 1940, bottom = 2772, left = 14, right = 364 } })
local info = vnode({ id = 'smalltile_info_list', parent = root,
  bounds = { top = 2421, bottom = 2772, left = 14, right = 364 } })
local prow = vnode({ parent = info, bounds = { top = 2421, bottom = 2491, left = 42, right = 283 },
  ocr = { text = '31,95 BYN 63,90 -50%' } })
local pstock = vnode({ parent = info, text = '2 ед осталось', desc = 'tile-blackFridayStockbar',
  bounds = { top = 2547, bottom = 2617, left = 42, right = 336 } })
local pname = vnode({ parent = info, text = 'Блузка Di Lusinte', desc = 'tile-name',
  bounds = { top = 2617, bottom = 2757, left = 42, right = 336 } })
info.kids = { prow, pstock, pname }
root.kids = { info }
AT = prow
-- внимание: FOCUS_HOOK вызывается ровно один раз на проверку — повторный вызов
-- в тексте детали сдвинул бы очередь сборки строки
local first = FOCUS_HOOK(root, 'Без ярлыка')
check('карточка карусели не молчит: первая остановка отдаёт стройку в таймер',
  first == false, tostring(first))
runTimersAll()
check('корень rootLl говорит карточку карусели с ценой в начале',
  hasSpoken('цена 31,95 BYN, Блузка Di Lusinte, 2 ед осталось'), table.concat(SPOKEN, ' | '))
SPOKEN = {}; TIMERS = {}
local again = FOCUS_HOOK(root, 'Без ярлыка')
check('после сборки цена карусельной плитки стоит ПЕРВОЙ в той же строке',
  again == 'цена 31,95 BYN, Блузка Di Lusinte, 2 ед осталось', tostring(again))
check('внутри карусели блок подписей отдельной остановкой не звучит',
  FOCUS_HOOK(info, 'Список.') == false, tostring(FOCUS_HOOK(info, 'Список.')))

-- ------------------------- корзина: цена позиции -------------------------
-- в дереве 19.49.1 цена корзины — `priceV2Atom` без текста, сам узел не остановка,
-- поэтому цена не звучала совсем. Первый фокус на названии молчит и дочитывает
-- цену, строка приходит целиком, с ценой в начале; повторный фокус даёт её сразу.
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local cartWrap = vnode({ id = 'CartProductProductDynamicElementsRv',
  bounds = { top = 860, bottom = 1442, left = 420, right = 1184 } })
local cartRow = vnode({ id = 'priceV2Atom', parent = cartWrap,
  bounds = { top = 860, bottom = 931, left = 420, right = 883 },
  ocr = { text = '19,66 BYN 41,30 -52%' } })
local cartTitle = vnode({ id = 'textAtom', desc = 'cart-item-title-text', parent = cartWrap,
  text = 'Изюм Малаяр сушеный без косточек, Иран 1000 гр',
  bounds = { top = 1029, bottom = 1218, left = 420, right = 1184 } })
cartWrap.kids = { cartRow, cartTitle }
cartTitle.kids = {}
AT = cartRow
local firstC = FOCUS_HOOK(cartTitle, 'Изюм Малаяр сушеный без косточек, Иран 1000 гр')
check('корзина: первый фокус молчит, пока цена не прочитана', firstC == false, tostring(firstC))
runTimersAll()
check('корзина: строка приходит одной фразой с ценой в начале',
  hasSpoken('цена 19,66 BYN, Изюм Малаяр сушеный без косточек, Иран 1000 гр'),
  table.concat(SPOKEN, ' | '))
check('корзина: отдельной реплики про цену нет', not hasSpoken('цена 19,66 BYN'),
  table.concat(SPOKEN, ' | '))
SPOKEN = {}; TIMERS = {}
local againC = FOCUS_HOOK(cartTitle, 'Изюм Малаяр сушеный без косточек, Иран 1000 гр')
check('корзина: на повторе цена стоит в начале той же строки',
  againC == 'цена 19,66 BYN, Изюм Малаяр сушеный без косточек, Иран 1000 гр', tostring(againC))

-- ------------------------- ход по товарам -------------------------
-- команда «Обойти товары»: лента листается сама, карточки собираются в список,
-- у карточки без цены цена пробуется ещё раз после каждой прокрутки
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; SWIPES = 0; CHOSEN = nil; PICK = '1'
FINDALL['tiles'] = {}
local WALK_RB = { top = 1229, bottom = 1300, left = 28, right = 505 }
local walkT1 = makeTile('31,41 BYN 60,00 -47%', WALK_RB)
local walkT2 = makeTile(nil, WALK_RB)
FINDALL['tiles'] = { walkT1, walkT2 }
local clickT1 = 0
local origClickT1 = walkT1.click
walkT1.click = function(...) clickT1 = clickT1 + 1; if origClickT1 then return origClickT1(...) end return true end
FIND['text:' .. walkT1.text] = walkT1
COMMAND_HOOKS.walk({})
check('ход: лента прокручивается сама', SWIPES >= 1, 'свайпов ' .. SWIPES)
check('ход: список для выбора собран из двух карточек', CHOSEN and #CHOSEN == 2,
  CHOSEN and #CHOSEN or 'нет списка')
check('ход: у первой пункта цена в начале',
  CHOSEN and CHOSEN[1].label:find('^цена 31,41 BYN, ') == 1,
  CHOSEN and CHOSEN[1].label or 'нет')
check('ход: карточка без цены не выброшена, а помечена',
  CHOSEN and CHOSEN[2].label:find('^без цены, ') == 1,
  CHOSEN and CHOSEN[2].label or 'нет')
check('ход: выбранный пункт открывается', clickT1 == 1, 'кликов ' .. clickT1)
SPOKEN = {}
COMMAND_HOOKS.walk({})
check('ход: второй вызов, пока идёт обход, не дублирует список',
  hasSpoken('обход уже идёт') or #SPOKEN == 0, table.concat(SPOKEN, ' | '))

-- ------------------------- команды на жесты -------------------------
-- «Добавить в корзину» и «В избранное»: кнопка ищется внутри плитки, поэтому
-- жест можно делать, стоя на названии или на фото карточки
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local WALK_RB2 = { top = 1229, bottom = 1300, left = 28, right = 505 }
local tileC = makeTile('12,00 BYN', WALK_RB2)
local nameC = tileC.kids[1].kids[2]
local cartBtn = vnode({ id = 'ozonAddToCart', parent = tileC, desc = 'ozonAddToCart',
  text = 'В корзину', bounds = { top = 1300, bottom = 1400, left = 28, right = 300 } })
local clicksC = 0
cartBtn.click = function() clicksC = clicksC + 1; return true end
table.insert(tileC.kids, cartBtn)
sf.screen.focused = function() return nameC end
COMMAND_HOOKS.cart({})
check('жест корзины нашёл кнопку в плитке и нажал её', clicksC == 1, 'нажатий ' .. clicksC)
check('жест корзины сказал человеческое имя кнопки, а не ozonAddToCart',
  hasSpoken('В корзину, нажато'), table.concat(SPOKEN, ' | '))

reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local tileF = makeTile('13,00 BYN', WALK_RB2)
local favBtn = vnode({ id = 'favIcon', parent = tileF, desc = 'favorite-button',
  bounds = { top = 400, bottom = 500, left = 470, right = 600 } })
local clicksF = 0
favBtn.click = function() clicksF = clicksF + 1; return true end
table.insert(tileF.kids, favBtn)
COMMAND_HOOKS.fav({ node = tileF.kids[1].kids[2] })
check('жест избранного нажал кнопку внутри плитки', clicksF == 1, 'нажатий ' .. clicksF)
check('жест избранного не кричит служебное имя', hasSpoken('избранное, нажато'),
  table.concat(SPOKEN, ' | '))
SPOKEN = {}
COMMAND_HOOKS.cart({ node = vnode({ text = 'Каталог', bounds = { top = 2433, bottom = 2604 },
  parent = vnode({ bounds = { top = 0, bottom = 2772 } }) }) })
check('вне карточки команда корзины честно говорит, что кнопки нет',
  hasSpoken('в этой карточке нет кнопки корзины'), table.concat(SPOKEN, ' | '))

-- прокрутка обхода: список крутится действием scrollForward, а не жестом,
-- потому что включённая читалка съедает одиночный свайп как свой жест
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; SWIPES = 0; CHOSEN = nil; PICK = nil
local listNode = vnode({ id = 'listRv', scrollable = true, bounds = { top = 0, bottom = 2772 } })
local scrolls = 0
listNode.scrollForward = function() scrolls = scrolls + 1; return true end
FIND['listRv'] = listNode
local walkT3 = makeTile('41,10 BYN', WALK_RB)
FINDALL['tiles'] = { walkT3 }
sf.screen.findAll = function(q)
  if q and q.id == 'tileGridItemCl' then
    if scrolls == 0 then return { walkT3 } end
    local again = makeTile('9,90 ВУМ', WALK_RB)
    FINDALL['tiles'] = { again }
    return FINDALL['tiles']
  end
  if q and q.scrollable then return { listNode } end
  return {}
end
COMMAND_HOOKS.walk({})
check('обход крутит ленту действием списка', scrolls >= 1, 'прокруток ' .. scrolls)
check('обход не зовёт жест прокрутки, когда список слушается', SWIPES == 0, 'жестов ' .. SWIPES)
check('обход собирает карточки с разных экранов',
  CHOSEN and #CHOSEN >= 2, CHOSEN and #CHOSEN or 'нет')

-- ------------------------- жесты перехода -------------------------
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
local cartTab = vnode({ id = 'menu_cart', desc = 'Корзина', bounds = { top = 2433, bottom = 2604, left = 746, right = 986 } })
local tabClicks = 0
cartTab.click = function() tabClicks = tabClicks + 1; return true end
FIND['menu_cart'] = cartTab
COMMAND_HOOKS.gotocart({})
check('жест корзины нашёл вкладку и нажал её', tabClicks == 1, 'нажатий ' .. tabClicks)
check('жест корзины сказал коротко, что перешёл', hasSpoken('корзина'),
  table.concat(SPOKEN, ' | '))
SPOKEN = {}
FIND['menu_cart'] = nil
COMMAND_HOOKS.gotocart({})
check('без вкладки жест говорит, что не нашёл', hasSpoken('не нашёл: корзина'),
  table.concat(SPOKEN, ' | '))

-- ------------------------- «Товары»: элемент управления чтением -------------------------
-- команда объявлена с control = true: в списке чтения появляется пункт, и пока
-- он выбран, свайп вверх или вниз приходит командой с direction, а не прокруткой
-- (проверки собраны функцией: в основном чанке Lua 5.1 лимит локальных переменных)
function cardsChecks()
-- предыдущие блоки подменяли sf.screen.findAll под свои сценарии обхода:
-- возвращаем обычный разбор по FINDALL
local function restore()
  sf.screen.findAll = function(q)
    if q and q.id == 'image' then return FINDALL['image'] or {} end
    if q and q.scrollable then return FINDALL['scrollable'] or {} end
    if q and q.id == 'tileGridItemCl' then return FINDALL['tiles'] or {} end
    if q and q.id == 'rootLl' then return FINDALL['carousel'] or {} end
    return {}
  end
end
restore()
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; SWIPES = 0
FOCUS_MOVES = 0; FOCUS_LAST = nil; STEPS = {}
FINDALL['tiles'] = {}; FINDALL['carousel'] = {}
local function hasControl()
  for _, c in ipairs(EXPORT.manifest.commands) do
    if c.id == 'cards' then return c.control == true end
  end
  return false
end
check('«Товары» заявлены элементом управления чтением', hasControl(), 'нет control у cards')

local cardA = makeTile('21,00 BYN', { top = 1229, bottom = 1300, left = 28, right = 404 })
local cardB = makeTile('33,00 BYN', { top = 1600, bottom = 1671, left = 28, right = 404 })
local rowA, rowB = cardA.kids[1].kids[1], cardB.kids[1].kids[1]
cardA.bounds = { top = 358, bottom = 1400, left = 0, right = 617 }
cardB.bounds = { top = 1400, bottom = 2400, left = 0, right = 617 }
local origB = rowB.recognizeText
rowB.recognizeText = function(...) STEPS[#STEPS + 1] = 'ocr'; return origB(...) end
FINDALL['tiles'] = { cardA, cardB }
sf.screen.at = function(x, y)
  for _, r in ipairs({ rowA, rowB }) do
    if y >= r.bounds.top and y <= r.bounds.bottom then return r end
  end
  return nil
end
FOCUS_LAST = cardA
sf.screen.focused = function() return FOCUS_LAST end
COMMAND_HOOKS.cards({ direction = 'next' })
check('свайп вниз при выбранном пункте ставит фокус на следующую карточку',
  FOCUS_LAST == cardB, 'фокус не там')
check('цена следующей карточки читается до перестановки фокуса',
  STEPS[1] == 'ocr' and STEPS[2] == 'focus', table.concat(STEPS, ','))
check('переход сам ничего не говорит: фразу даёт хук фокуса', #SPOKEN == 0,
  table.concat(SPOKEN, ' | '))
STEPS = {}; SPOKEN = {}
COMMAND_HOOKS.cards({ direction = 'previous' })
check('свайп вверх по тому же пункту возвращает к предыдущей карточке',
  FOCUS_LAST == cardA, 'фокус не там')

-- на краю экрана лента поднимается сама, и берётся карточка, которой не было видно
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; SWIPES = 0; STEPS = {}; LOGS = {}
FINDALL['carousel'] = {}
local cardC = makeTile('41,10 BYN', { top = 1229, bottom = 1300, left = 28, right = 404 })
cardC.bounds = { top = 1400, bottom = 2400, left = 0, right = 617 }
local rowC = cardC.kids[1].kids[1]
local cardD = makeTile('7,20 BYN', { top = 2100, bottom = 2171, left = 28, right = 404 })
cardD.bounds = { top = 1500, bottom = 2430, left = 0, right = 617 }
local rowD = cardD.kids[1].kids[1]
local listC = vnode({ id = 'listRv', scrollable = true, bounds = { top = 0, bottom = 2772 } })
local scrolls = 0
listC.scrollForward = function()
  scrolls = scrolls + 1
  FINDALL['tiles'] = { cardD }
  return true
end
FIND['listRv'] = listC
FINDALL['tiles'] = { cardC }
sf.screen.at = function(x, y)
  -- карточка D появляется на экране только после прокрутки: до неё точка
  -- промазывает, как и в жизни
  local seen = scrolls > 0 and { rowC, rowD } or { rowC }
  for _, r in ipairs(seen) do
    if y >= r.bounds.top and y <= r.bounds.bottom then return r end
  end
  return nil
end
FOCUS_LAST = cardC
sf.screen.focused = function() return FOCUS_LAST end
COMMAND_HOOKS.cards({ direction = 'next' })
check('на последней видимой карточке лента поднимается действием списка',
  scrolls == 1, 'прокруток ' .. scrolls)
check('после подъёма фокус встаёт на карточку, которой не было видно',
  FOCUS_LAST == cardD, 'фокус не там')
check('точный жест пробуется первым, а действие списка остаётся запасным',
  SWIPES >= 1 and scrolls == 1, 'жестов ' .. SWIPES .. ', прокруток ' .. scrolls)

-- лента не двигается: честная фраза про край списка, а не молчание
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; SWIPES = 0; STEPS = {}
FINDALL['carousel'] = {}
local cardE = makeTile('15,00 BYN', { top = 1229, bottom = 1300, left = 28, right = 404 })
cardE.bounds = { top = 358, bottom = 1400, left = 0, right = 617 }
local rowE = cardE.kids[1].kids[1]
local listE = vnode({ id = 'listRv', scrollable = true, bounds = { top = 0, bottom = 2772 } })
listE.scrollForward = function() return false end
listE.scrollBackward = function() return false end
FIND['listRv'] = listE
FINDALL['tiles'] = { cardE }
sf.screen.at = function(x, y)
  if y >= rowE.bounds.top and y <= rowE.bounds.bottom then return rowE end
  return nil
end
FOCUS_LAST = cardE
sf.screen.focused = function() return FOCUS_LAST end
local movedE = FOCUS_MOVES or 0
COMMAND_HOOKS.cards({ direction = 'next' })
check('неподвижная лента не выдумывает переход', FOCUS_LAST == cardE, 'фокус ушёл')
check('на конце списка говорится честно',
  hasSpoken('это последняя карточка'), table.concat(SPOKEN, ' | '))

-- фокус вне карточек (шапка, вкладка): вперёд — первая карточка экрана
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; SWIPES = 0; STEPS = {}
FINDALL['carousel'] = {}
local cardF = makeTile('18,40 BYN', { top = 1229, bottom = 1300, left = 28, right = 404 })
cardF.bounds = { top = 358, bottom = 1400, left = 0, right = 617 }
local rowF = cardF.kids[1].kids[1]
FINDALL['tiles'] = { cardF }
sf.screen.at = function(x, y)
  if y >= rowF.bounds.top and y <= rowF.bounds.bottom then return rowF end
  return nil
end
FOCUS_LAST = vnode({ id = 'searchTv', bounds = { top = 100, bottom = 240, left = 0, right = 1240 } })
sf.screen.focused = function() return FOCUS_LAST end
COMMAND_HOOKS.cards({ direction = 'next' })
check('из-за пределов карточек переход идёт к первой карточке', FOCUS_LAST == cardF,
  'фокус не там')

-- быстрые повторы не выбрасываются: второй свайп исполняется сразу за первым
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; SWIPES = 0; STEPS = {}
FINDALL['carousel'] = {}
local cardG = makeTile('11,00 BYN', { top = 1229, bottom = 1300, left = 28, right = 404 })
local cardH = makeTile('12,00 BYN', { top = 1600, bottom = 1671, left = 28, right = 404 })
cardG.bounds = { top = 358, bottom = 1400, left = 0, right = 617 }
cardH.bounds = { top = 1400, bottom = 2400, left = 0, right = 617 }
local rowG, rowH = cardG.kids[1].kids[1], cardH.kids[1].kids[1]
FINDALL['tiles'] = { cardG, cardH }
sf.screen.at = function(x, y)
  for _, r in ipairs({ rowG, rowH }) do
    if y >= r.bounds.top and y <= r.bounds.bottom then return r end
  end
  return nil
end
FOCUS_LAST = cardG
sf.screen.focused = function() return FOCUS_LAST end
local movesBefore = FOCUS_MOVES
-- шаг идёт подходами через таймеры: второй свайп, сделанный, пока первый ещё
-- читается, не теряется, а исполняется сразу после него
RAW_HOOKS.cards({ direction = 'next' })
RAW_HOOKS.cards({ direction = 'previous' })
runTimersAll()
check('пока читается карточка, новый свайп исполняется следом, а не теряется',
  FOCUS_MOVES - movesBefore >= 2, 'перестановок ' .. (FOCUS_MOVES - movesBefore))
check('оба свайпа исполняются подряд', FOCUS_MOVES - movesBefore == 2,
  'перестановок ' .. (FOCUS_MOVES - movesBefore))
check('после пары свайпов фокус возвращается на первую карточку', FOCUS_LAST == cardG,
  'фокус не там')

-- те же шаги отдельными командами: жест не приносит направление, поэтому их две
SPOKEN = {}; STEPS = {}
COMMAND_HOOKS.cardnext({})
check('команда «Следующий товар» ставит фокус на следующую карточку',
  FOCUS_LAST == cardH, 'фокус не там')
COMMAND_HOOKS.cardprev({})
check('команда «Предыдущий товар» возвращает фокус на предыдущую карточку',
  FOCUS_LAST == cardG, 'фокус не там')
end
cardsChecks()

-- ------------------------- затемнённый экран -------------------------
-- цена у Ozon нарисована картинкой: на чёрном снимке читать нечего, и карточка
-- обязана сказать об этом вслух, а не молча остаться без цены
local function darkChecks()
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
sf.screen.at = function() return AT end
local tileD = makeTile('21,00 BYN', { top = 1229, bottom = 1300, left = 28, right = 404 })
local rowD = tileD.kids[1].kids[1]
rowD.recognizeText = function() return { text = '', blocks = {} } end
local blockD = FOCUS_HOOK(tileD, 'Без ярлыка')
check('затемнённый экран: первый фокус молчит до конца сборки', blockD == false, tostring(blockD))
runTimersAll()
check('затемнённый экран: строка карточки сказана без цены',
  hasSpoken('Изюм черный без косточек 1 кг'), table.concat(SPOKEN, ' | '))
local hintAt = 0
for i, s in ipairs(SPOKEN) do if s == 'экран затемнён, цену не видно' then hintAt = i end end
check('затемнённый экран: говорится вслух', hintAt > 0, table.concat(SPOKEN, ' | '))
check('затемнённый экран: предупреждение идёт после строки карточки',
  hintAt > 1 or #SPOKEN < 2, table.concat(SPOKEN, ' | '))
local hints = 0
for _, s in ipairs(SPOKEN) do if s == 'экран затемнён, цену не видно' then hints = hints + 1 end end
check('затемнённый экран: предупреждение не повторяется подряд', hints == 1, 'раз ' .. hints)
end
darkChecks()

-- ------------------------- открытая панель поверх цены -------------------------
-- живьём 27.12: лист «Поблагодарите продавца» выехал на нижнюю половину экрана,
-- строки цены двух средних карточек оказались под его фотографиями, и цены
-- пропадали молча. Теперь отказ слышен, а обход ленты сам уходит из-под панели
function panelChecks()
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false
sf.screen.findAll = function(q)
  if q and q.id == 'tileGridItemCl' then return FINDALL['tiles'] or {} end
  if q and q.scrollable then return FINDALL['scrollable'] or {} end
  return {}
end
local sheet = vnode({ id = 'ru.ozon.app.android:id/productMedia',
  bounds = { top = 2110, bottom = 2371, left = 84, right = 280 } })
local raised = false
sf.screen.at = function(x, y)
  if not raised and x >= sheet.bounds.left and x <= sheet.bounds.right
      and y >= sheet.bounds.top and y <= sheet.bounds.bottom then return sheet end
  return AT
end
local tileP = makeTile('21,00 BYN', { top = 2163, bottom = 2234, left = 28, right = 494 })
local blocked = FOCUS_HOOK(tileP, 'Без ярлыка')
check('панель: первый фокус на накрытой карточке молчит', blocked == false, tostring(blocked))
runTimersAll()
check('панель: строка карточки всё равно сказана',
  hasSpoken('Изюм черный без косточек 1 кг'), table.concat(SPOKEN, ' | '))
check('панель: вслух сказано, что цену накрыло панелью',
  hasSpoken('цена под открытой панелью, закрой её'), table.concat(SPOKEN, ' | '))

-- команда «Прочитать цену» на той же карточке говорит то же самое
reload()
SPOKEN = {}; TIMERS = {}
raised = false
local tileP2 = makeTile('21,00 BYN', { top = 2163, bottom = 2234, left = 28, right = 494 })
COMMAND_HOOKS.price({ node = tileP2 })
check('команда цены на накрытой карточке называет причину',
  hasSpoken('цена под открытой панелью, закрой её'), table.concat(SPOKEN, ' | '))

-- ряд вылез за край читаемой зоны — это не панель, молчим
reload()
SPOKEN = {}; TIMERS = {}
raised = true
FIND['bottomNavigationTabsContainer'] = vnode({ id = 'bottomNavigationTabsContainer',
  bounds = { top = 2433, bottom = 2772, left = 0, right = 1240 } })
local tileB = makeTile('21,00 BYN', { top = 2391, bottom = 2462, left = 28, right = 404 })
local bandBlock = FOCUS_HOOK(tileB, 'Без ярлыка')
runTimersAll()
check('за край зоны: панель не обвиняем зря',
  not hasSpoken('цена под открытой панелью, закрой её'), table.concat(SPOKEN, ' | '))
check('за край зоны: карточка сказана без цены',
  hasSpoken('Изюм черный без косточек 1 кг') or bandBlock == false,
  table.concat(SPOKEN, ' | '))

-- обход больше не поднимает ленту из-за панели: лента идёт своим экраном, а
-- панель называется причиной — иначе шаг прыгал через несколько товаров
reload()
SPOKEN = {}; TIMERS = {}; RUNS = {}; SWIPES = 0; FOCUS_MOVES = 0; FOCUS_LAST = nil
raised = false
local curP = makeTile('9,00 BYN', { top = 700, bottom = 771, left = 28, right = 404 })
curP.bounds = { top = 26, bottom = 1278, left = 0, right = 617 }
local tgtP = makeTile('85,23 BYN', { top = 2163, bottom = 2234, left = 28, right = 494 })
tgtP.bounds = { top = 1292, bottom = 2474, left = 0, right = 617 }
FINDALL['tiles'] = { curP, tgtP }
local listP = vnode({ id = 'listRv', scrollable = true, bounds = { top = 0, bottom = 2772 } })
local scrollsP = 0
listP.scrollForward = function() scrollsP = scrollsP + 1; return true end
FIND['listRv'] = listP
sf.screen.at = function(x, y)
  if x >= sheet.bounds.left and x <= sheet.bounds.right
      and y >= sheet.bounds.top and y <= sheet.bounds.bottom then return sheet end
  return AT
end
FOCUS_LAST = curP
sf.screen.focused = function() return FOCUS_LAST end
COMMAND_HOOKS.cardnext({})
check('под панелью обход встаёт на соседнюю карточку, не поднимая ленту',
  FOCUS_LAST == tgtP and scrollsP == 0, 'прокруток ' .. scrollsP)

-- неудачная проба цены запоминается: следующий фокус на той же карточке
-- отдаёт строку сразу, а не молчит, и не повторяет подсказку про панель
SPOKEN = {}; TIMERS = {}
local repK = FOCUS_HOOK(tgtP, 'Без ярлыка')
check('непрочитанная цена: карточка названа строкой сразу, а не «карточка»',
  repK == 'Изюм черный без косточек 1 кг', tostring(repK))
runTimersAll()
check('при известном отказе строка не произносится второй раз таймером',
  not hasSpoken('Изюм черный без косточек 1 кг'), table.concat(SPOKEN, ' | '))
end
panelChecks()

-- ------------------------- прыжок через товары -------------------------
-- карточка, которая до прокрутки была нулевой высоты (ещё не доехала до экрана),
-- после подъёма ленты уезжает вверх; прежнее правило «новая — это ниже прежней
-- самой нижней» её не видело, и шаг делался через две карточки сразу
function skipChecks()
local function restore2()
  sf.screen.findAll = function(q)
    if q and q.id == 'tileGridItemCl' then return FINDALL['tiles'] or {} end
    if q and q.scrollable then return FINDALL['scrollable'] or {} end
    return {}
  end
end
restore2()
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; SWIPES = 0; STEPS = {}; LOGS = {}
FOCUS_MOVES = 0; FOCUS_LAST = nil
local rb = { top = 1100, bottom = 1171, left = 28, right = 404 }
local kA = makeTile('1,00 BYN', rb); kA.bounds = { top = 26, bottom = 1278, left = 0, right = 617 }
local kB = makeTile('2,00 BYN', rb); kB.bounds = { top = 1292, bottom = 2474, left = 0, right = 617 }
local kC = makeTile('3,00 BYN', rb); kC.bounds = { top = 2488, bottom = 2488, left = 0, right = 617 }
local kD = makeTile('4,00 BYN', rb); kD.bounds = { top = 3668, bottom = 4000, left = 0, right = 617 }
FINDALL['tiles'] = { kA, kB, kC, kD }
local listK = vnode({ id = 'listRv', scrollable = true, bounds = { top = 0, bottom = 2772 } })
local scrollsK = 0
listK.scrollForward = function()
  scrollsK = scrollsK + 1
  if scrollsK == 1 then
    kB.bounds = { top = 136, bottom = 1318, left = 0, right = 617 }
    kC.bounds = { top = 1292, bottom = 2474, left = 0, right = 617 }
    kD.bounds = { top = 2488, bottom = 3670, left = 0, right = 617 }
  else
    kA.bounds = { top = -1170, bottom = 82, left = 0, right = 617 }
    kB.bounds = { top = -1060, bottom = 122, left = 0, right = 617 }
    kC.bounds = { top = 96, bottom = 1278, left = 0, right = 617 }
    kD.bounds = { top = 1292, bottom = 2474, left = 0, right = 617 }
  end
  return true
end
FIND['listRv'] = listK
sf.screen.at = function(x, y)
  for _, t in ipairs({ kA, kB, kC, kD }) do
    local r = t.kids[1].kids[1]
    local yb = r.bounds.top + (t.bounds.top - 358)
    if y >= yb and y <= yb + (r.bounds.bottom - r.bounds.top) then return r end
  end
  return nil
end
FOCUS_LAST = kB
sf.screen.focused = function() return FOCUS_LAST end
COMMAND_HOOKS.cardnext({})
check('после подъёма ленты берется ближайшая карточка, а не через одну',
  FOCUS_LAST == kC, 'фокус: ' .. tostring(FOCUS_LAST and FOCUS_LAST.text) ..
  ', ждали ' .. tostring(kC.text) .. ' (kA=' .. tostring(kA.text) .. ', kB=' .. tostring(kB.text) ..
  ', kD=' .. tostring(kD.text) .. ')')
check('прыжок записан в журнал шагом', (function()
  for _, m in ipairs(LOGS or {}) do if tostring(m):find('шаг:') then return true end end
  return false
end)(), 'нет строки журнала')
SPOKEN = {}
COMMAND_HOOKS.cardnext({})
check('шаг с последней видимой карточки снова поднимает ленту и берёт следующую',
  FOCUS_LAST == kD and scrollsK == 2, 'фокус: ' .. tostring(FOCUS_LAST and FOCUS_LAST.text) ..
  ', прокруток ' .. scrollsK)
end
skipChecks()

-- ------------------------- защита экрана -------------------------
-- при входе в Ozon скрипт проверяет, не затемнён ли экран, и снимает защиту, а
-- при выходе возвращает её; если затемнено не было — ничего не трогает
function dimChecks()
STORE = {}; RUN_CMDS = {}; LEAVE_HOOK = nil
FIND['menu_cart'] = vnode({ id = 'menu_cart', bounds = { top = 2433, bottom = 2604, left = 746, right = 986 },
  ocr = { text = '', blocks = {} } })
SPOKEN = {}; TIMERS = {}; RUNS = {}
reload()
check('затемнённый экран при входе: защита снимается командой SandFly',
  (function() for _, v in ipairs(RUN_CMDS or {}) do if v == 'SHOW_HIDE SCREEN' then return true end end return false end)(),
  table.concat(RUN_CMDS or {}, ','))
check('затемнённый экран при входе: это сказано вслух',
  hasSpoken('снимаю защиту экрана: под ней цен не видно'), table.concat(SPOKEN, ' | '))
SPOKEN = {}
RUN_CMDS = {}
if LEAVE_HOOK then LEAVE_HOOK({}) end
check('при выходе защита возвращается той же командой', #(RUN_CMDS or {}) == 1,
  table.concat(RUN_CMDS or {}, ','))
check('при выходе это сказано вслух', hasSpoken('экран снова под защитой'),
  table.concat(SPOKEN, ' | '))
SPOKEN = {}
RUN_CMDS = {}
if LEAVE_HOOK then LEAVE_HOOK({}) end
check('повторный выход ничего не делает', #(RUN_CMDS or {}) == 0, 'лишние вызовы')

-- если текст читается, экран не затемнён: команду не зовём и молчим
STORE = {}; RUN_CMDS = {}; LEAVE_HOOK = nil
SPOKEN = {}; TIMERS = {}; RUNS = {}
FIND['menu_cart'] = vnode({ id = 'menu_cart', bounds = { top = 2433, bottom = 2604, left = 746, right = 986 },
  ocr = { text = 'Корзина', blocks = { { text = 'Корзина' } } } })
reload()
check('обычный экран: защита не тронута', #(RUN_CMDS or {}) == 0, table.concat(RUN_CMDS or {}, ','))
check('обычный экран: вслух ничего не про защиту',
  not hasSpoken('снимаю защиту экрана: под ней цен не видно'), table.concat(SPOKEN, ' | '))
end
dimChecks()

-- ------------------------- ход назад по прочитанному -------------------------
-- товары выше по ленте уже прочитаны — шаг назад всё равно должен по ним идти,
-- а не говорить «это первая карточка»
function backChecks()
STORE = {}; RUN_CMDS = {}
local function restore3()
  sf.screen.findAll = function(q)
    if q and q.id == 'tileGridItemCl' then return FINDALL['tiles'] or {} end
    if q and q.scrollable then return FINDALL['scrollable'] or {} end
    return {}
  end
end
restore3()
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; SWIPES = 0; STEPS = {}
FOCUS_MOVES = 0; FOCUS_LAST = nil
FINDALL['carousel'] = {}
local rbB = { top = 1100, bottom = 1171, left = 28, right = 404 }
local bA = makeTile('1,00 BYN', rbB); bA.bounds = { top = 26, bottom = 1278, left = 0, right = 617 }
local bB = makeTile('2,00 BYN', rbB); bB.bounds = { top = 1292, bottom = 2400, left = 0, right = 617 }
FINDALL['tiles'] = { bA, bB }
local rowsB = { bA.kids[1].kids[1], bB.kids[1].kids[1] }
sf.screen.at = function(x, y)
  for _, r in ipairs(rowsB) do
    if y >= r.bounds.top and y <= r.bounds.bottom then return r end
  end
  return nil
end
FOCUS_LAST = bA
sf.screen.focused = function() return FOCUS_LAST end
COMMAND_HOOKS.cardnext({})
check('шаг вперёд с первой карточки идёт ко второй', FOCUS_LAST == bB, 'фокус не там')
COMMAND_HOOKS.cardprev({})
check('шаг назад идёт к прочитанной карточке выше', FOCUS_LAST == bA, 'фокус не там')
check('назад не говорит про первую карточку', not hasSpoken('это первая карточка'),
  table.concat(SPOKEN, ' | '))

-- вверх упираемся в начало: выше этих двух карточек ничего нет, и край честный
SPOKEN = {}
COMMAND_HOOKS.cardprev({})
check('над первой карточкой действительно край', hasSpoken('это первая карточка'),
  table.concat(SPOKEN, ' | '))
end
backChecks()

-- чужое окно (кнопки системной навигации) — не «открытая панель»: закрывать там
-- нечего, и совет «закрой её» был бы ложным
function sysChecks()
reload()
SPOKEN = {}; TIMERS = {}; RUN_CMDS = {}
local navsys = vnode({ id = 'com.android.launcher3:id/recent_apps',
  bounds = { top = 2604, bottom = 2772, left = 147, right = 383 } })
local tileN = makeTile('21,00 BYN', { top = 2578, bottom = 2649, left = 28, right = 496 }, navsys)
FIND['bottomNavigationTabsContainer'] = nil
COMMAND_HOOKS.price({ node = tileN })
check('ряд под кнопками системы не зовёт закрыть панель',
  not hasSpoken('цена под открытой панелью, закрой её'), table.concat(SPOKEN, ' | '))
check('ряд под кнопками системы назван тем, чем он есть',
  hasSpoken('карточка не целиком на экране') or hasSpoken('цена под шапкой или панелью'),
  table.concat(SPOKEN, ' | '))
end
sysChecks()

-- ------------------------- подведение ленты под ряд цены -------------------------
-- нижняя карточка ленты стоит рядом цены ПОД нижней навигацией Озона: узел ряда
-- при этом настоящий, и с точки зрения Android он виден, поэтому раньше такая
-- карточка объявлялась без цены. Теперь перед чтением лента сдвигается ровно на
-- недостающие пиксели, а команда «Прочитать цену» после распознавания возвращает
-- список на место
function alignChecks()
local function restore5()
  sf.screen.findAll = function(q)
    if q and q.id == 'image' then return FINDALL['image'] or {} end
    if q and q.scrollable then return FINDALL['scrollable'] or {} end
    if q and q.id == 'tileGridItemCl' then return FINDALL['tiles'] or {} end
    if q and q.id == 'rootLl' then return FINDALL['carousel'] or {} end
    return {}
  end
end
local plainSwipe = sf.touch.swipe
restore5()
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; STEPS = {}
FOCUS_MOVES = 0; FOCUS_LAST = nil; SLIDES = 0
FINDALL['carousel'] = {}
FIND['bottomNavigationTabsContainer'] = vnode({ id = 'bottomNavigationTabsContainer',
  bounds = { top = 2433, bottom = 2772, left = 0, right = 1240 } })
local aB = makeTile('44,55 BYN', { top = 1100, bottom = 1171, left = 28, right = 494 })
aB.bounds = { top = 26, bottom = 1278, left = 0, right = 617 }
local aC = makeTile('7,35 BYN', { top = 2701, bottom = 2772, left = 28, right = 495 })
aC.bounds = { top = 1830, bottom = 2772, left = 0, right = 617 }
FINDALL['tiles'] = { aB, aC }
local rowsA = { aB.kids[1].kids[1], aC.kids[1].kids[1] }
local tilesA = { aB, aC }
local origC = rowsA[2].recognizeText
rowsA[2].recognizeText = function(...) STEPS[#STEPS + 1] = 'ocr'; return origC(...) end
sf.screen.at = function(x, y)
  for _, r in ipairs(rowsA) do
    if y >= r.bounds.top and y <= r.bounds.bottom
        and x >= r.bounds.left and x <= r.bounds.right then return r end
  end
  return nil
end
-- палец двигает ленту: ряд и плитка уезжают ровно на столько, на сколько прошёл
-- жест. Без этого шага тест не отличает «подвели» от «просто не читали»
GESTURE_HOOK = function(strokes)
  local pts = strokes and strokes[1] and strokes[1].points
  if not pts or #pts < 2 then return end
  local dy = pts[1].y - pts[#pts].y
  if dy == 0 then return end
  SLIDES = SLIDES + 1
  for _, r in ipairs(rowsA) do
    r.bounds.top = r.bounds.top - dy
    r.bounds.bottom = r.bounds.bottom - dy
  end
  for _, t in ipairs(tilesA) do
    t.bounds.top = t.bounds.top - dy
    t.bounds.bottom = t.bounds.bottom - dy
  end
end
FOCUS_LAST = aB
sf.screen.focused = function() return FOCUS_LAST end
STEPS = {}
COMMAND_HOOKS.cardnext({})
check('ход: лента подведена под ряд цены', SLIDES >= 1, 'жестов ' .. SLIDES)
check('ход: ряд цены встал в читаемую зону', rowsA[2].bounds.bottom <= 2433,
   'низ ряда ' .. rowsA[2].bounds.bottom)
check('ход: цена прочитана до фокуса', STEPS[1] == 'ocr' and STEPS[2] == 'focus',
  table.concat(STEPS, ','))
local repA = FOCUS_HOOK(aC, 'Без ярлыка')
check('ход: фраза начинается с подведённой цены',
  type(repA) == 'string' and repA:find('^цена 7,35 BYN') ~= nil, tostring(repA))

-- команда «Прочитать цену» на ряду под навигацией: приподнять, прочитать, вернуть
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; STEPS = {}; SLIDES = 0
FOCUS_LAST = nil
FINDALL['carousel'] = {}
local eB = makeTile('3,20 BYN', { top = 900, bottom = 971, left = 28, right = 494 })
eB.bounds = { top = 26, bottom = 1278, left = 0, right = 617 }
local eC = makeTile('12,34 BYN', { top = 2701, bottom = 2772, left = 28, right = 495 })
eC.bounds = { top = 1830, bottom = 2772, left = 0, right = 617 }
FINDALL['tiles'] = { eB, eC }
local rowsE = { eC.kids[1].kids[1] }
local tilesE = { eB, eC }
local homeTop = rowsE[1].bounds.top
sf.screen.at = function(x, y)
  for _, r in ipairs(rowsE) do
    if y >= r.bounds.top and y <= r.bounds.bottom
        and x >= r.bounds.left and x <= r.bounds.right then return r end
  end
  return nil
end
GESTURE_HOOK = function(strokes)
  local pts = strokes and strokes[1] and strokes[1].points
  if not pts or #pts < 2 then return end
  local dy = pts[1].y - pts[#pts].y
  if dy == 0 then return end
  SLIDES = SLIDES + 1
  for _, r in ipairs(rowsE) do
    r.bounds.top = r.bounds.top - dy
    r.bounds.bottom = r.bounds.bottom - dy
  end
  for _, t in ipairs(tilesE) do
    t.bounds.top = t.bounds.top - dy
    t.bounds.bottom = t.bounds.bottom - dy
  end
end
sf.screen.focused = function() return eC end
COMMAND_HOOKS.price({ node = eC })
check('команда цены приподняла ленту и назвала цену',
  hasSpoken('цена 12,34 BYN'), table.concat(SPOKEN, ' | '))
check('команда цены вернула ленту на место',
  math.abs(rowsE[1].bounds.top - homeTop) <= 6,
  'ряд уехал на ' .. (rowsE[1].bounds.top - homeTop) .. ', navtop=' ..
  tostring(FIND['bottomNavigationTabsContainer'] and FIND['bottomNavigationTabsContainer'].bounds.top) ..
  ', same=' .. tostring(FIND['bottomNavigationTabsContainer'] and
    (FIND['bottomNavigationTabsContainer'].bounds == rowsE[1].bounds or
     FIND['bottomNavigationTabsContainer'] == tilesE[1] or
     FIND['bottomNavigationTabsContainer'] == tilesE[2])))
check('команда цены сделала ровно два движения', SLIDES == 2, 'жестов ' .. SLIDES)
GESTURE_HOOK = nil
sf.touch.swipe = plainSwipe
FIND['bottomNavigationTabsContainer'] = nil
end
alignChecks()

-- ============ сбор карточек без обхода всего окна ============
local function boundedChecks()
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; SWIPES = 0; STEPS = {}; LOGS = {}
local blindCalls = 0
FIND['bottomNavigationTabsContainer'] =
  vnode({ id = 'bottomNavigationTabsContainer', bounds = { top = 2433, bottom = 2772, left = 0, right = 1240 } })
local rowHost = vnode({ id = 'listRv', scrollable = true, bounds = { top = 0, bottom = 2772 } })
local t1 = makeTile('11,00 BYN', { top = 900, bottom = 971, left = 28, right = 404 })
local t2 = makeTile('22,00 BYN', { top = 900, bottom = 971, left = 620, right = 996 })
t1.bounds = { top = 700, bottom = 1100, left = 4, right = 617 }
t2.bounds = { top = 700, bottom = 1100, left = 623, right = 1236 }
t1.parent = function() return rowHost end
t2.parent = function() return rowHost end
rowHost.children = function() return { t1, t2 } end
sf.screen.findAll = function() blindCalls = blindCalls + 1; return {} end
sf.screen.at = function(x, y)
  if y < t1.bounds.top or y > t1.bounds.bottom then return nil end
  return x < 617 and t1 or t2
end
FOCUS_LAST = t1
sf.screen.focused = function() return FOCUS_LAST end
COMMAND_HOOKS.cards({ direction = 'next' })
check('соседей собрали подъёмом от плитки, окна не трогали', blindCalls == 0,
  'слепых поисков ' .. blindCalls)
check('следующая карточка взята из того же ряда', FOCUS_LAST == t2, 'фокус не там')

-- дорогой поиск по окну: помечаем в журнале и больше к нему не ходим
reload()
SPOKEN = {}; TIMERS = {}; SPEAKING = false; RUNS = {}; SWIPES = 0; STEPS = {}; LOGS = {}
blindCalls = 0
local t9 = makeTile('9,00 BYN', { top = 700, bottom = 771, left = 28, right = 404 })
t9.bounds = { top = 600, bottom = 900, left = 0, right = 617 }
sf.screen.at = function() return nil end
sf.screen.findAll = function(q)
  blindCalls = blindCalls + 1
  CLOCK = CLOCK + 3000           -- обход стоил дороже всего вызова
  return { t9 }
end
FOCUS_LAST = t9
sf.screen.focused = function() return FOCUS_LAST end
COMMAND_HOOKS.cards({ direction = 'next' })
local marked = false
for _, m in ipairs(LOGS or {}) do
  if tostring(m):find('обходим без него') then marked = true end
end
check('дорогой поиск по окну помечен в журнале', marked, table.concat(LOGS or {}, ' | '))
local before = blindCalls
COMMAND_HOOKS.cards({ direction = 'next' })
check('после дорогого подхода окном больше не пользуемся', blindCalls == before,
  '+' .. (blindCalls - before))
end
boundedChecks()

print(fails == 0 and 'ОЗВУЧКА OZON ЧИСТАЯ' or ('ПРОВАЛОВ: ' .. fails))
os.exit(fails == 0 and 0 or 1)
