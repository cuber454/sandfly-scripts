-- Офлайновая проверка логики drafts/edostavka-quicknav.lua (версия 25) на макетах
-- дерева. Запуск: lua55 test-edostavka.lua   (из папки drafts)
--
-- Макет повторяет живое дерево Э-доставки 3.12.0, снятое 05.12 23:32 скриптом
-- treedump: список `recyclerView` (335..2408), карточки `cardView` 536 на 935
-- пикселей по две в ряду, внутри `name`, `price`, `basket` с addBtn/subtractBtn/
-- number_counter или isBasketImage. ACTION_SCROLL_TO_POSITION приложение не
-- поддерживает (замер 30.11), поэтому макет отвечает на него false, как телефон.

local path = (arg[0] or '.'):match('^(.*)[/\\]') or '.'
local SCRIPT = path .. '/edostavka-quicknav.lua'
local P = 'by.e_dostavka.edostavka:id/'

local ROOT, FOCUS, SPOKEN, TIMERS, COMMANDS, COMMAND_LIST, RUNS, LIVE_MANIFEST, UNBOUND
local FOCUS_HOOK, ENTER_HOOK, LEAVE_HOOK, SCROLL_HOOK
local CLICKS, SCROLLS, PREFS, store, CLOCK
TIMERS, COMMANDS = {}, {}
UNBOUND = {}

-- ------------------------------------------------------------------ узлы макета
local Node = {}
Node.__index = Node

local function node(spec)
  local n = setmetatable({}, Node)
  n.id = spec.id
  n.text = spec.text
  n.contentDescription = spec.desc
  n.clickable = spec.clickable or false
  n.scrollable = spec.scrollable or false
  n.bounds = spec.bounds
  n.children = {}
  n.on = spec.on
  n.parent_ = spec.parent_
  for _, c in ipairs(spec.children or {}) do
    local child = node(c)
    child.parent_ = n
    n.children[#n.children + 1] = child
  end
  return n
end

local function qmatch(n, q)
  if not q then return false end
  if q.id then
    if not n.id then return false end
    if n.id ~= q.id and n.id:sub(-(#q.id + 1)) ~= '/' .. q.id then return false end
  end
  if q.clickable ~= nil and n.clickable ~= q.clickable then return false end
  if q.scrollable ~= nil and n.scrollable ~= q.scrollable then return false end
  if q.text ~= nil and n.text ~= q.text then return false end
  return true
end

local function collect(root, q, limit, out)
  out = out or {}
  for _, c in ipairs(root.children) do
    if #out < limit and qmatch(c, q) then out[#out + 1] = c end
    collect(c, q, limit, out)
  end
  return out
end

function Node:parent() return self.parent_ end
function Node:children() return self.children end
function Node:refresh() return self end
function Node:focus() FOCUS = self; return true end
function Node:click()
  CLICKS[#CLICKS + 1] = self.id or 'node'
  if self.on and self.on.click then self.on.click(self) end
  return true
end
function Node:tap()
  CLICKS[#CLICKS + 1] = (self.id or 'node') .. ':tap'
  if self.on and self.on.click then self.on.click(self) end
  return true
end
function Node:scrollForward()
  SCROLLS[#SCROLLS + 1] = 'forward'
  if self.on and self.on.scroll then self.on.scroll(self, 1) end
  return true
end
function Node:scrollBackward()
  SCROLLS[#SCROLLS + 1] = 'backward'
  if self.on and self.on.scroll then self.on.scroll(self, -1) end
  return true
end
-- Э-доставка не поддерживает ACTION_SCROLL_TO_POSITION (замерено 30.11)
function Node:scrollTo()
  SCROLLS[#SCROLLS + 1] = 'scrollTo'
  return false
end
function Node:find(q) return collect(self, q, 1)[1] end
function Node:findAll(q, limit) return collect(self, q, limit or 50) end

local function search(root, q, limit)
  return collect(root, q, limit or 50)
end

-- ------------------------------------------------------------- молдинг sf.*
local Editor = {}
function Editor:putBoolean(k, v) PREFS[k] = v; return self end
function Editor:apply() return true end
local Prefs = {}
function Prefs:getBoolean(k, def)
  local v = PREFS[k]
  if v == nil then return def end
  return v
end
function Prefs:edit() return setmetatable({}, { __index = Editor }) end
local TBClass = {}
function TBClass:getInstance() return 'svc' end
local SPUtils = {}
function SPUtils:getSharedPreferences(_) return Prefs end

java = {
  import = function(name)
    if name == 'com.google.android.accessibility.utils.SharedPreferencesUtils' then return SPUtils end
    if name == 'com.google.android.marvin.talkback.TalkBackService' then return TBClass end
    if name == 'android.accessibilityservice.AccessibilityService' then
      return { getInstance = function() return nil end }
    end
    if name == 'java.io.File' then
      return setmetatable({}, { __call = function(_, p) return { path = p } end })
    end
    if name == 'java.io.FileWriter' then
      return setmetatable({}, { __call = function()
        return { write = function() end, close = function() end }
      end })
    end
    error('нет класса ' .. name)
  end,
}

sf = {
  screen = {
    focused = function() return FOCUS end,
    find = function(q) return collect(ROOT, q, 1)[1] end,
    findAll = function(q, limit) return collect(ROOT, q, limit or 50) end,
    root = function() return ROOT end,
  },
  storage = {
    get = function(k) return store[k] end,
    set = function(k, v) store[k] = v end,
    remove = function(k) store[k] = nil end,
  },
  rules = { add = function() end },
  speak = function(t) SPOKEN[#SPOKEN + 1] = t end,
  setTimeout = function(fn) TIMERS[#TIMERS + 1] = fn end,
  sleep = function(ms) CLOCK = CLOCK + (ms or 100) end,
  clock = function() return CLOCK end,
  run = function(fn) fn() end,
  log = { debug = function() end, info = function() end, warn = function() end, error = function() end },
  onCommand = function(id, fn) COMMANDS[id] = fn end,
  onFocus = function(fn) FOCUS_HOOK = fn end,
  onScroll = function(fn) SCROLL_HOOK = fn end,
  onContentChange = function() end,
  onClick = function() end,
  onAppEnter = function(fn) ENTER_HOOK = fn end,
  onAppLeave = function(fn) LEAVE_HOOK = fn end,
  text = { replace = function(t, p, w) return (t:gsub(p, w)) end },
  commands = {
    list = function() return COMMAND_LIST end,
    run = function(id) RUNS[#RUNS + 1] = id; return true end,
  },
  -- 25: живым манифестом считается тот, что лежит в индексе SandFly, а не тот,
  -- что написал скрипт: его макет задаёт тест
  manifest = function() return LIVE_MANIFEST end,
  unbind = function(id, opts) UNBOUND[#UNBOUND + 1] = id .. '/' .. tostring(opts and opts.gesture) end,
}

local function resetWorld()
  FOCUS, SPOKEN, CLICKS, SCROLLS, RUNS = nil, {}, {}, {}, {}
  CLOCK = 1000
  -- таймеры чистим на месте; обработчики команд не трогаем: скрипт регистрирует
  -- их один раз при загрузке
  for k in pairs(TIMERS) do TIMERS[k] = nil end
end

local function runTimers()
  local l = TIMERS
  TIMERS = {}
  for _, fn in ipairs(l) do fn() end
  return #l
end

-- ------------------------------------------------------------------ макет экрана
local LIST

local function cardSpec(name, price, top, left, basketKids)
  return {
    id = P .. 'cardView', clickable = true,
    bounds = { top = top, left = left, bottom = top + 935, right = left + 536 },
    children = {
      { id = P .. 'name', text = name,
        bounds = { top = top + 480, left = left, bottom = top + 560, right = left + 536 } },
      { id = P .. 'price', text = price,
        bounds = { top = top + 380, left = left, bottom = top + 460, right = left + 200 } },
      { id = P .. 'basket', clickable = true,
        bounds = { top = top + 700, left = left, bottom = top + 900, right = left + 536 },
        children = basketKids },
    },
  }
end

local function inCartKids(qty, unit)
  return {
    { id = P .. 'subtractBtn', clickable = true },
    { id = P .. 'number_counter', text = qty .. ' ' .. unit },
    { id = P .. 'addBtn', clickable = true },
  }
end

local function freshKids()
  return {
    { id = P .. 'isBasketImage', clickable = true },
    { id = P .. 'number_counter', text = nil },
  }
end

local function build()
  local listSpec = {
    id = P .. 'recyclerView', scrollable = true,
    bounds = { top = 335, left = 0, bottom = 2408, right = 1240 },
    children = {
      cardSpec('Картофель 1 кг', '0,99 рублей', 335, 56, inCartKids(2, 'кг')),
      cardSpec('Масло 180 г', '3,99 \198\131', 335, 648, inCartKids(1, 'шт')),
      cardSpec('Сметана 400 г', '3,68 \198\131', 1300, 56, freshKids()),
    },
  }
  ROOT = node({ children = { listSpec, { id = P .. 'navigation_basket', clickable = true } } })
  LIST = ROOT.children[1]
  -- живая логика корзины: счётчик меняется от нажатия кнопок
  local function qty(idx, unit)
    local basket = LIST.children[idx].children[3]
    local sub, counter, add = basket.children[1], basket.children[2], basket.children[3]
    local n = tonumber(counter.text:match('^[%d.,]+'))
    sub.on = { click = function()
      n = n - 1
      counter.text = n > 0 and (tostring(n) .. ' ' .. unit) or nil
    end }
    add.on = { click = function()
      n = n + 1
      counter.text = tostring(n) .. ' ' .. unit
    end }
  end
  qty(1, 'кг')
  qty(2, 'шт')
  local basket = LIST.children[3].children[3]
  basket.children[1].on = { click = function() basket.children[2].text = '1 шт' end }
  return LIST
end

resetWorld()
PREFS = { pref_selector_auto_switch = true, pref_auto_enter_table_navigation_key = true }
store = {}
COMMAND_LIST = { { id = 'SET_READING_CONTROL:by.edostavka.quicknav/products' } }
-- индекс SandFly после установки 24 версии: свайпы ещё привязаны к командам
LIVE_MANIFEST = { commands = {
  { id = 'next', gesture = 'swipeDown' },
  { id = 'prev', gesture = 'swipeUp' },
  { id = 'walk', menu = true },
} }
local list = build()
SF_TEST = true
dofile(SCRIPT)

-- ------------------------------------------------------------------- проверки
local fails = 0
local function check(name, condition, detail)
  if condition then
    print('ok   ' .. name)
  else
    fails = fails + 1
    print('FAIL ' .. name .. (detail ~= nil and ('  ->  ' .. tostring(detail)) or ''))
  end
end

local function cards() return search(ROOT, { id = P .. 'cardView' }, 10) end

-- сбросить снимок списка у скрипта (как хук onScroll на телефоне) и включить ход
local function wipe()
  store.walk_off = '0'
  SCROLL_HOOK({ package = 'by.e_dostavka.edostavka' })
end

local function scene()
  resetWorld()
  for k in pairs(store) do store[k] = nil end
  list = build()
  return list
end

-- 1. Плюс у товара, которого ещё нет в корзине.
scene()
FOCUS = cards()[3]
COMMANDS.inc({ id = 'inc' })
check('inc нового товара жмёт isBasketImage', CLICKS[1] == P .. 'isBasketImage', CLICKS[1])
runTimers()
check('inc нового товара читает счётчик', SPOKEN[1] == '1 шт', SPOKEN[1])

-- 2. Плюс у товара в корзине.
scene()
FOCUS = cards()[1]
COMMANDS.inc({ id = 'inc' })
check('inc жмёт addBtn', CLICKS[1] == P .. 'addBtn', CLICKS[1])
runTimers()
check('inc объявляет новое количество', SPOKEN[1] == '3 кг', SPOKEN[1])

-- 3. Минус у товара в корзине.
scene()
FOCUS = cards()[1]
COMMANDS.dec({ id = 'dec' })
check('dec жмёт subtractBtn', CLICKS[1] == P .. 'subtractBtn', CLICKS[1])
runTimers()
check('dec объявляет новое количество', SPOKEN[1] == '1 кг', SPOKEN[1])

-- 4. Минус до нуля: товар уходит из корзины.
scene()
FOCUS = cards()[2]
COMMANDS.dec({ id = 'dec' })
runTimers()
check('dec до нуля объявляет уход', SPOKEN[1] == 'убрано', SPOKEN[1])

-- 5. Минус у товара, которого нет в корзине.
scene()
FOCUS = cards()[3]
COMMANDS.dec({ id = 'dec' })
check('dec без корзины ничего не жмёт', #CLICKS == 0, CLICKS[1])
check('dec без корзины отвечает', SPOKEN[1] == 'этого товара нет в корзине', SPOKEN[1])

-- 6. Фокус вне карточки.
scene()
FOCUS = node({ id = P .. 'toolbar' })
COMMANDS.inc({ id = 'inc' })
check('inc без карточки отвечает', SPOKEN[1] == 'нет товара под фокусом', SPOKEN[1])

-- 7. «В корзину» на уже добавленном товаре.
scene()
FOCUS = cards()[1]
COMMANDS.add({ id = 'add' })
check('add не дублирует корзину', #CLICKS == 0 and SPOKEN[1] == 'уже в корзине, 2 кг', SPOKEN[1])

-- 8. «В корзину» на новом товаре.
scene()
FOCUS = cards()[3]
COMMANDS.add({ id = 'add' })
check('add жмёт isBasketImage', CLICKS[1] == P .. 'isBasketImage', CLICKS[1])
runTimers()
check('add объявляет корзину', SPOKEN[1] == 'в корзине 1 шт', SPOKEN[1])

-- 9. Фокус на названии внутри карточки: скрипт всё равно считает это карточкой.
scene()
FOCUS = cards()[2].children[1]
COMMANDS.inc({ id = 'inc' })
check('inc с внутреннего узла жмёт addBtn', CLICKS[1] == P .. 'addBtn', CLICKS[1])

-- 10. Ход по карточкам свайпом: команды next и prev (жесты из манифеста 24).
scene()
wipe()
FOCUS = cards()[1]
COMMANDS.next({ id = 'next' })
check('next ставит фокус на следующую карточку', FOCUS == cards()[2], FOCUS and FOCUS.id)
COMMANDS.prev({ id = 'prev' })
check('prev возвращает на предыдущую', FOCUS == cards()[1], FOCUS and FOCUS.id)

-- 11. Шаг не обходит экран повторно: снимок один, дальше только фокус.
scene()
wipe()
local scans = 0
local realFindAll = sf.screen.findAll
sf.screen.findAll = function(q, limit) scans = scans + 1; return realFindAll(q, limit) end
FOCUS = cards()[1]
COMMANDS.next({ id = 'next' })
local after1 = scans
COMMANDS.next({ id = 'next' })
check('второй шаг не переснимает экран', scans == after1, scans - after1)
sf.screen.findAll = realFindAll

-- 12. Край списка: скрипт сам прокручивает и сажает по таймеру.
scene()
wipe()
local last = cards()[3]
FOCUS = last
list.on = { scroll = function()
  local fresh = node(cardSpec('Лук 1 кг', '1,69 рубля', 1300, 648, freshKids()))
  fresh.parent_ = list
  table.remove(list.children, 1)
  table.insert(list.children, fresh)
end }
local r = COMMANDS.next({ id = 'next' })
check('на краю жест считается выполненным', r ~= false, tostring(r))
check('список прокручен', SCROLLS[1] == 'forward', SCROLLS[1])
runTimers()
check('после прокрутки фокус на новом товаре',
  FOCUS ~= last and FOCUS.children[1].text == 'Лук 1 кг', FOCUS and FOCUS.children[1].text)

-- 13. Речевой хук: мягкие переносы и значок валюты.
local out = FOCUS_HOOK({}, 'Кар\194\173то\194\173фель 1 кг')
check('onFocus убирает мягкие переносы', out == 'Картофель 1 кг', out)
out = FOCUS_HOOK({}, '3,99 \198\131')
check('onFocus меняет значок валюты', out == '3,99 byn', out)
out = FOCUS_HOOK({}, 'обычная фраза')
check('onFocus не трогает чистый текст', out == nil, out)

-- 14. Открыть корзину.
scene()
COMMANDS.opencart({ id = 'opencart' })
check('opencart жмёт вкладку корзины', CLICKS[1] == P .. 'navigation_basket', CLICKS[1])

-- 15. Управление чтения скрипт больше не выбирает.
scene()
RUNS = {}
ENTER_HOOK({ package = 'by.e_dostavka.edostavka' })
runTimers()
check('на входе управление не выбирается', #RUNS == 0, RUNS[1])
check('а автосмена выключена', PREFS.pref_selector_auto_switch == false, PREFS.pref_selector_auto_switch)
check('и табличная навигация выключена', PREFS.pref_auto_enter_table_navigation_key == false,
  PREFS.pref_auto_enter_table_navigation_key)
check('настоящие значения сохранены', store.autoswitch == '11', store.autoswitch)
LEAVE_HOOK({ package = 'by.e_dostavka.edostavka' })
check('на выходе автосмена вернулась', PREFS.pref_selector_auto_switch == true, PREFS.pref_selector_auto_switch)
check('память очищена', store.autoswitch == nil, store.autoswitch)

-- 16. Переключатель хода в меню.
scene()
wipe()
FOCUS = cards()[1]
COMMANDS.walk({ id = 'walk' })
check('ход выключен', SPOKEN[#SPOKEN] == 'ход по товарам выключен', SPOKEN[#SPOKEN])
local keep = FOCUS
r = COMMANDS.next({ id = 'next' })
check('выключенный свайп идёт обычной навигации', r ~= false and RUNS[#RUNS] == 'NEXT', tostring(r) .. '/' .. tostring(RUNS[#RUNS]))
check('фокус не тронут', FOCUS == keep, FOCUS and FOCUS.id)
check('и список не крутится', #SCROLLS == 0, SCROLLS[1])
COMMANDS.walk({ id = 'walk' })
check('ход включён обратно', SPOKEN[#SPOKEN] == 'ход по товарам включён', SPOKEN[#SPOKEN])
COMMANDS.next({ id = 'next' })
check('и снова шагает', FOCUS == cards()[2], FOCUS and FOCUS.id)

-- 16b. Выключенный ход не трогает жест (назначение остаётся на месте).
scene()
wipe()
FOCUS = cards()[1]
COMMANDS.walk({ id = 'walk' })
check('ход выключен из меню', SPOKEN[#SPOKEN] == 'ход по товарам выключен', SPOKEN[#SPOKEN])
local keep0 = FOCUS
r = COMMANDS.next({ id = 'next' })
check('выключенный свайп сам идёт следующему объекту', r ~= false and RUNS[#RUNS] == 'NEXT', tostring(r) .. '/' .. tostring(RUNS[#RUNS]))
check('и ничего не происходит', FOCUS == keep0 and #SCROLLS == 0, FOCUS and FOCUS.id)
-- 17. Страховка: выбранное вручную старое управление «Товары» включает ход.
scene()
store.walk_off = '1'
FOCUS = cards()[1]
COMMANDS.products({ id = 'products', direction = 'next' })
check('выбор управления включает ход', SPOKEN[#SPOKEN] == 'ход по товарам включён', SPOKEN[#SPOKEN])
check('и тот же свайп шагает', FOCUS == cards()[2], FOCUS and FOCUS.id)

-- 18. Нет карточек на экране: жест возвращается читалке.
scene()
wipe()
for i = #list.children, 1, -1 do table.remove(list.children) end
FOCUS = node({ id = P .. 'toolbar' })
r = COMMANDS.next({ id = 'next' })
check('без карточек свайп идёт обычной навигации', r ~= false and RUNS[#RUNS] == 'NEXT', tostring(r) .. '/' .. tostring(RUNS[#RUNS]))

-- 19. Сброс снимка по хуку прокрутки не ломает ход: шаг идёт дальше.
scene()
wipe()
FOCUS = cards()[1]
COMMANDS.next({ id = 'next' })
check('первый шаг', FOCUS == cards()[2], FOCUS and FOCUS.id)
SCROLL_HOOK({ package = 'by.e_dostavka.edostavka' })
COMMANDS.next({ id = 'next' })
check('после сброса снимка шаг продолжается', FOCUS == cards()[3], FOCUS and FOCUS.id)

-- 20. Загрузка снимает привязку свайпов, оставшуюся в индексе 24 версии.
check('свайп вниз отвязан от «Товар вперёд»', UNBOUND[1] == 'next/swipeDown', table.concat(UNBOUND, ','))
check('свайп вверх отвязан от «Товар назад»', UNBOUND[2] == 'prev/swipeUp', table.concat(UNBOUND, ','))
check('после освобождения ход включён', store.walk_off == '0', store.walk_off)

-- 21. Жест, назначенный пользователем, по-прежнему ведёт по товарам.
scene()
wipe()
FOCUS = cards()[1]
COMMANDS.next({ id = 'next' })
check('назначенный жест шагает по товарам', FOCUS == cards()[2], FOCUS and FOCUS.children[1].text)

-- 22. Чистый манифест (25 версия) не даёт лишней записи: скрипт ничего не снимает.
LIVE_MANIFEST = { commands = { { id = 'next' }, { id = 'prev' } } }
UNBOUND = {}
store = {}
dofile(SCRIPT)
check('без привязок в манифесте снятий нет', #UNBOUND == 0, table.concat(UNBOUND, ','))

-- 23. В манифесте самого скрипта жестов нет: их назначает пользователь.
local own = 0
for _, c in ipairs(EXPORT.manifest.commands) do
  if c.gesture ~= nil or type(c.gestures) == 'table' then own = own + 1 end
end
check('манифест 25 версии жёст не привязывает', own == 0, own)

print(fails == 0 and 'Э-ДОСТАВКА: ВСЕ ПРОВЕРКИ ЧИСТЫЕ' or ('ПРОВАЛОВ: ' .. fails))
os.exit(fails == 0 and 0 or 1)
