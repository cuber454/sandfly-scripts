-- Проверка хода по товарам WB 0.40 (drafts/ru.cuber.wildberries.lua).
-- Запуск: lua55 test-wbwalk.lua   (из папки drafts)
--
-- Молдинг повторяет живые правила SandFly: каждый запрос выдаёт НОВЫЙ снимок узла,
-- номер (handle) снимка одного узла одинаковый и меняется, когда Compose
-- пересоздал карточку; сравнение узлов идёт по номеру, как Node.__eq в prelude.lua.
-- Здесь считаются обращения к дереву (FINDS, FINDALLS, REFRESHES): шаг обязан быть
-- дешёвым, потому что команда скрипта живёт 2000 мс, а хук onFocus — 30 мс.

local SCRIPT = './ru.cuber.wildberries.lua'
LOGS = (os.getenv('WBLOGS') == '1')

local ROOT -- логическое дерево экрана
local FOCUS -- логический узел под фокусом
local SPOKEN, TIMERS, RUNS, SCROLLS, REFRESHES, STORE
local FINDS, FINDALLS, CLOCK
local ENTER_HOOK, LEAVE_HOOK, COMMANDS, COMMAND_LIST
local W = { handles = {}, seq = 0 }
FILES = {} -- «файлы», которые пишет скрипт через java.io.FileWriter
local VIEW = { left = 0, top = 139, right = 1240, bottom = 2408 }

local function nid()
  W.seq = W.seq + 1
  return W.seq
end

local Node = {}
Node.__index = Node
Node.__eq = function(a, b) return rawget(a, 'handle') == rawget(b, 'handle') end

local function snap(n)
  if not n then return nil end
  local h = W.handles[n.nid]
  if not h then
    W.seq = W.seq + 1
    h = W.seq
    W.handles[n.nid] = h
  end
  local b = n.bounds
  return setmetatable({
    handle = h, id = n.id, text = n.text, contentDescription = n.desc,
    clickable = n.clickable or false, scrollable = n.scrollable or false,
    bounds = b and { left = b.left, top = b.top, right = b.right, bottom = b.bottom } or nil,
    _n = n,
  }, Node)
end

local function mk(spec, parent)
  local n = {
    nid = spec.nid or nid(), id = spec.id, text = spec.text, desc = spec.desc,
    clickable = spec.clickable, scrollable = spec.scrollable, bounds = spec.bounds,
    parent = parent, children = {}, later = spec.later, rc = 0,
  }
  for _, c in ipairs(spec.children or {}) do
    n.children[#n.children + 1] = mk(c, n)
  end
  return n
end

local function walkDown(n, fn)
  fn(n)
  for _, c in ipairs(n.children) do walkDown(c, fn) end
end

local function tick(n)
  n.rc = n.rc + 1
  for _, e in ipairs(n.later or {}) do
    if n.rc >= e.at and not e.done then
      e.done = true
      e.fn(n)
    end
  end
  for _, c in ipairs(n.children) do tick(c) end
end

-- виден ли узел: пересекается с областью списка, как isVisibleToUser на телефоне
local function shown(n)
  local b = n.bounds
  if not b then return false end
  if n.offscreen then return false end
  return b.bottom > VIEW.top and b.top < VIEW.bottom and b.right > VIEW.left
end

local qmatch
local function hasInside(n, q, depth)
  if depth <= 0 then return false end
  for _, c in ipairs(n.children) do
    if qmatch(c, q) then return true end
  end
  for _, c in ipairs(n.children) do
    if hasInside(c, q, depth - 1) then return true end
  end
  return false
end

qmatch = function(n, q)
  if not q then return false end
  if q.id then
    if not n.id then return false end
    if n.id ~= q.id and n.id:sub(-(#q.id + 1)) ~= '/' .. q.id then return false end
  end
  if q.clickable ~= nil and (n.clickable and true or false) ~= q.clickable then return false end
  if q.scrollable ~= nil and (n.scrollable and true or false) ~= q.scrollable then return false end
  if q.visible ~= nil and shown(n) ~= q.visible then return false end
  if q.matches then
    local field = q.field or 'text'
    local v = (field == 'id') and n.id or (field == 'text') and n.text or n.desc
    if not v or not v:find(q.matches) then return false end
  end
  if q.has and not hasInside(n, q.has, q.hasDepth or 6) then return false end
  return true
end

Node.parent = function(self) return snap(self._n.parent) end
Node.refresh = function(self)
  REFRESHES = REFRESHES + 1
  tick(self._n)
  return snap(self._n)
end
Node.focus = function(self) FOCUS = self._n; return true end
Node.click = function(self) return true end
Node.tap = function(self) return true end
Node.showOnScreen = function(self)
  SCROLLS[#SCROLLS + 1] = 'show'
  if self._n.onShow then self._n.onShow(self._n) end
  return true
end
Node.children = function(self)
  local out = {}
  for _, c in ipairs(self._n.children) do out[#out + 1] = snap(c) end
  return out
end
Node.find = function(self, q)
  FINDS = FINDS + 1
  local out
  walkDown(self._n, function(n)
    if n ~= self._n and not out and qmatch(n, q) then out = n end
  end)
  return snap(out)
end
Node.findAll = function(self, q, limit)
  FINDALLS = FINDALLS + 1
  local out = {}
  walkDown(self._n, function(n)
    if n ~= self._n and #out < (limit or 50) and qmatch(n, q) then out[#out + 1] = snap(n) end
  end)
  return out
end
Node.scrollForward = function(self)  SCROLLS[#SCROLLS + 1] = 'forward'
  if self._n.onScroll then self._n.onScroll(self._n, 1) end
  return true
end
Node.scrollBackward = function(self)
  SCROLLS[#SCROLLS + 1] = 'backward'
  if self._n.onScroll then self._n.onScroll(self._n, -1) end
  return true
end

-- ------------------------------------------------------------- молдинг SandFly
local PREFS = { pref_selector_auto_switch = true, pref_auto_enter_table_navigation_key = true }
local Editor = {}
function Editor:putBoolean(k, v) PREFS[k] = v; return self end
function Editor:apply() return true end
local Prefs = {}
function Prefs:getBoolean(k, def) local v = PREFS[k]; if v == nil then return def end return v end
function Prefs:edit() return setmetatable({}, { __index = Editor }) end
local Svc = {}
function Svc:getContentResolver() return 'cr' end
local TBClass = {}
function TBClass:getInstance() return Svc end
local SPUtils = {}
function SPUtils:getSharedPreferences(ctx) return Prefs end

java = {
  import = function(name)
    if name == 'com.google.android.accessibility.utils.SharedPreferencesUtils' then return SPUtils end
    if name == 'com.google.android.marvin.talkback.TalkBackService' then return TBClass end
    if name == 'android.accessibilityservice.AccessibilityService' then
      return { getInstance = function() return nil end }
    end
    if name == 'java.io.File' then
      return setmetatable({}, { __call = function(_, path)
        return {
          path = path,
          getParentFile = function(self)
            local dir = self.path:match('^(.*)[/\\\\][^/\\\\]*$') or self.path
            return { exists = function() return true end, mkdirs = function() return true end, path = dir }
          end,
          exists = function() return FILES[path] ~= nil end,
        }
      end })
    end
    if name == 'java.io.FileWriter' then
      return setmetatable({}, { __call = function(_, f, append)
        return {
          write = function(self, s)
            if not append then FILES[f.path] = '' end
            FILES[f.path] = (FILES[f.path] or '') .. s
          end,
          close = function() end,
        }
      end })
    end
    error('нет класса ' .. name)
  end,
}

sf = {
  screen = {
    focused = function() return snap(FOCUS) end,
    findAll = function(q, limit) return snap(ROOT):findAll(q, limit) end,
    find = function(q) return snap(ROOT):find(q) end,
    root = function() return snap(ROOT) end,
    windows = function() return {} end,
  },
  storage = {
    get = function(k) return STORE[k] end,
    set = function(k, v) STORE[k] = v end,
    remove = function(k) STORE[k] = nil end,
  },
  rules = { add = function() end },
  speak = function(t) SPOKEN[#SPOKEN + 1] = t end,
  setTimeout = function(fn) TIMERS[#TIMERS + 1] = fn end,
  sleep = function() CLOCK = CLOCK + 90 end,
  run = function(fn) fn() end,
  clock = function() return CLOCK end,
  log = { debug = function() end, warn = function() end,
          info = function(m) if LOGS then print('    . ' .. tostring(m)) end end,
          error = function() end },
  onCommand = function(id, fn) COMMANDS[id] = fn end,
  onFocus = function() end,
  onContentChange = function() end,
  onScroll = function() end,
  onClick = function() end,
  onAppEnter = function(fn) ENTER_HOOK = fn end,
  onAppLeave = function(fn) LEAVE_HOOK = fn end,
  text = { replace = function(t, p, w) return (t:gsub(p, w)) end },
  commands = {
    list = function() return COMMAND_LIST end,
    run = function(id) RUNS[#RUNS + 1] = id; return true end,
  },
}
SF_TEST = true

local function reset()
  FOCUS, SPOKEN, TIMERS, RUNS, SCROLLS, STORE = nil, {}, {}, {}, {}, {}
  REFRESHES, FINDS, FINDALLS = 0, 0, 0
  CLOCK = 1000
  W = { handles = {}, seq = 0 }
  COMMANDS = {}
  COMMAND_LIST = { { id = 'SET_READING_CONTROL:ru.cuber.wildberries/products' } }
end

-- --------------------------------------------------------------- экран WB 7.9
-- Карточка: обёртка productCart_N и узел с именем и номером, внутри цена и
-- название — как в живом дереве (05.12 20:30 на выдаче поиска WB нумерует
-- карточки по порядку списка).
local function card(i, name, price, top, left, stem)
  stem = stem or 'productCardGrid'
  return {
    id = 'productCart_' .. i,
    bounds = { left = left, top = top, right = left + 616, bottom = top + 1140 },
    children = { {
      id = stem .. '_' .. i, clickable = true,
      bounds = { left = left, top = top, right = left + 616, bottom = top + 1140 },
      children = {
        { id = 'currentPriceText', text = price,
          bounds = { left = left + 20, top = top + 600, right = left + 300, bottom = top + 690 } },
        { id = 'productNameText', text = name,
          bounds = { left = left + 20, top = top + 700, right = left + 596, bottom = top + 860 } },
      },
    } },
  }
end

local function nodeById(id)
  local out
  walkDown(ROOT, function(n)
    if n.id == id and not out then out = n end
  end)
  return out
end

local function focusId() return FOCUS and FOCUS.id or 'нет' end

local fails = 0
local function check(name, cond, detail)
  if cond then
    print('ok   ' .. name)
  else
    fails = fails + 1
    print('FAIL ' .. name .. '  ->  ' .. tostring(detail))
  end
end

local function fwd() return COMMANDS.next() end
local function back() return COMMANDS.prev() end
local function ctrlNext() return COMMANDS.products({ id = 'products', direction = 'next' }) end
local function ctrlPrev() return COMMANDS.products({ id = 'products', direction = 'previous' }) end
local function noScroll() return #SCROLLS == 0 end
local function enable() STORE.walk_off = '0' end
-- докрутить таймеры (прокрутка края списка заканчивается посадкой по таймеру)
local function flush(rounds)
  for _ = 1, (rounds or 6) do
    local l = TIMERS
    TIMERS = {}
    if #l == 0 then return end
    for _, fn in ipairs(l) do fn() end
  end
end
local function walkLog()
  return FILES['/sdcard/Android/data/io.github.aaron_gh.sandfly/files/wb-walk.log'] or ''
end

-- каталог: шесть карточек в двух колонках и трёх рядах, последняя уже за списком
local function grid(opts)
  opts = opts or {}
  local rows = {
    card(0, 'Кофе 1 кг Арабика', '40,07 ƃ', 200, 0, opts.stem),
    card(1, 'Гель для душа 1 л', '19,45 ƃ', 200, 623, opts.stem),
    card(2, 'Молоко сухое 400 г', '12,10 ƃ', 1400, 0, opts.stem),
    card(3, 'Батарейки AA 8 шт', '24,01 ƃ', 1400, 623, opts.stem),
    card(4, 'Зерно кофе 1 кг', '52,85 ƃ', 2600, 0, opts.stem),
    card(5, 'Молоко 1 л', '6,20 ƃ', 2600, 623, opts.stem),
  }
  local list = {
    id = 'productsLazyGrid', scrollable = true, bounds = VIEW,
    children = { rows[1], rows[2], rows[3], rows[4] },
  }
  local root = {
    id = 'productCardRootContent', bounds = { left = 0, top = 0, right = 1240, bottom = 2576 },
    children = { { id = 'productCardContentList', scrollable = true, bounds = VIEW,
                   children = { list } } },
  }
  if opts.carousel then
    -- карусель «Похожие»: горизонтальная лента высотой 77 пикселей, как в дереве
    -- экрана товара 25.11; при прокрутке карточки уезжают влево, новые приезжают
    list.children[#list.children + 1] = {
      id = 'HorizontalScrollView', scrollable = true,
      bounds = { left = 0, top = 900, right = 1240, bottom = 977 },
      onScroll = function(n, dir)
        for _, c in ipairs(n.children) do
          for _, nd in ipairs({ c, c.children and c.children[1] }) do
            if nd and nd.bounds then
              nd.bounds = { left = nd.bounds.left - 300 * dir, top = nd.bounds.top,
                            right = nd.bounds.right - 300 * dir, bottom = nd.bounds.bottom }
              if nd.bounds.right <= 0 then nd.offscreen = true end
            end
          end
        end
        if dir == 1 then
          n.children[#n.children + 1] =
            mk(card(91 + #n.children, 'Похожий товар ' .. (91 + #n.children), '41,00 ƃ', 900, 1240,
              'productCardGridRedesign'), n)
        end
      end,
      children = { card(90, 'Похожий кофе', '41,00 ƃ', 900, 0, 'productCardGridRedesign'),
                   card(91, 'Похожий гель', '41,00 ƃ', 900, 623, 'productCardGridRedesign') },
    }
  end
  ROOT = mk(root)
  -- возвращаем СОБРАННЫЙ узел списка: на него тесты вешают onScroll, как на
  -- живой RecyclerView
  local out
  walkDown(ROOT, function(n)
    if n.id == 'productsLazyGrid' then out = n end
  end)
  return out
end

-- ===== 1. обычный шаг: один снимок на вход, дальше только refresh =====
reset(); grid(); dofile(SCRIPT); enable()
FOCUS = nodeById('productCardGrid_0')
local r = fwd()
check('шаг вперёд идёт на следующий номер', focusId() == 'productCardGrid_1', focusId())
check('и не прокручивает список', noScroll(), table.concat(SCROLLS, ','))
local f, fa = FINDS, FINDALLS
fwd()
check('второй шаг не обходит экран целиком', FINDALLS == fa, 'findAll=' .. (FINDALLS - fa))
check('и проверяет название только внутри карточки', FINDS - f <= 2, 'find=' .. (FINDS - f))
check('шаг через вторую колонку ряда', focusId() == 'productCardGrid_2', focusId())
back()
check('шаг назад возвращается', focusId() == 'productCardGrid_1', focusId())
check('ход записан в журнал файла', walkLog():find('шаг вперёд c=0', 1, true) ~= nil, 'пусто')
check('и время шага', walkLog():find('t=%d+мс') ~= nil, walkLog():sub(-80))

-- ===== 2. дошли до края: скрипт прокручивает список сам и сажает по таймеру =====
local function scrollingGrid()
  local box = grid()
  local seq = 4
  box.onScroll = function(n, dir)
    if dir ~= 1 then return end
    for _, c in ipairs(n.children) do
      for _, nd in ipairs({ c, c.children and c.children[1] }) do
        if nd and nd.bounds then
          nd.bounds = { left = nd.bounds.left, top = nd.bounds.top - 1200,
                        right = nd.bounds.right, bottom = nd.bounds.bottom - 1200 }
        end
      end
      walkDown(c, function(x) x.nid = nid() end)
    end
    table.remove(n.children, 1)
    table.remove(n.children, 1)
    n.children[#n.children + 1] = mk(card(seq, 'Питьевая вода 12 л', '38,39 ƃ', 1400, 0), n)
    n.children[#n.children + 1] = mk(card(seq + 1, 'Соль морская 1 кг', '9,79 ƃ', 1400, 623), n)
    seq = seq + 2
  end
  return box
end

reset(); scrollingGrid(); dofile(SCRIPT); enable()
FOCUS = nodeById('productCardGrid_3')
rr = fwd()
check('на краю жест считается выполненным', rr ~= false, tostring(rr))
check('список прокручен один раз', SCROLLS[1] == 'forward' and #SCROLLS == 1, table.concat(SCROLLS, ','))
flush()
check('и после прокрутки фокус на новой карточке', focusId() == 'productCardGrid_4', focusId())
rr = fwd()
flush()
check('следующий шаг не прокручивает второй раз', #SCROLLS == 1, table.concat(SCROLLS, ','))
check('и ведёт по порядку', focusId() == 'productCardGrid_5', focusId())

-- ===== 2b. за последним товаром прокручиваем дважды и отступаемся =====
reset(); grid(); dofile(SCRIPT); enable()
FOCUS = nodeById('productCardGrid_3')
local keep = FOCUS
rr = fwd()
flush(12)
check('до конца списка прокрутили дважды', #SCROLLS == 2, table.concat(SCROLLS, ','))
check('и никуда не сели', FOCUS == keep, focusId())
check('в журнале записан пустой край', walkLog():find('край пуст', 1, true) ~= nil, walkLog():sub(-120))

-- ===== 3. карточка торчит обрезком: её тоже прокручиваем сами =====
reset(); grid(); dofile(SCRIPT); enable()
-- четвёртая карточка торчит из списка на четверть (правишь уже собранное дерево:
-- границы снимок берёт из узла в момент запроса)
local cut = nodeById('productCardGrid_3')
cut.bounds.top, cut.bounds.bottom = 2300, 3440
cut.parent.bounds.top, cut.parent.bounds.bottom = 2300, 3440
FOCUS = nodeById('productCardGrid_2')
keep = FOCUS
rr = fwd()
check('обрезанную не берут сразу', FOCUS == keep, focusId())
check('и просят прокрутку', SCROLLS[1] == 'forward', table.concat(SCROLLS, ','))

-- ===== 4. карусель «Похожие»: одна полоса — это не список товаров =====
reset(); do
  ROOT = mk({
    id = 'productCardContentList', scrollable = true, bounds = VIEW,
    children = { {
      id = 'HorizontalScrollView', scrollable = true,
      bounds = { left = 0, top = 805, right = 1240, bottom = 882 },
      children = { card(0, 'Похожий кофе', '40,07 ƃ', 805, 0),
                   card(1, 'Похожий гель', '19,45 ƃ', 805, 623) },
    } },
  })
  dofile(SCRIPT); enable()
  enable()
end
FOCUS = nodeById('productCardGrid_0')
keep = FOCUS
rr = fwd()
check('на экране товара свайп идёт обычной навигации', rr ~= false and RUNS[#RUNS] == 'NEXT', tostring(rr) .. '/' .. tostring(RUNS[#RUNS]))
check('фокус не переставлен', FOCUS == keep, focusId())
check('диагностика записана', walkLog():find('нет списка товаров') ~= nil, walkLog():sub(-90))

-- ===== 5. шаг из карусели на фоне каталога остаётся в каталоге =====
reset(); grid({ carousel = true }); dofile(SCRIPT); enable()
FOCUS = nodeById('productCardGrid_0')
fwd()
check('первый шаг по каталогу', focusId() == 'productCardGrid_1', focusId())
FOCUS = nodeById('productCardGridRedesign_90')
rr = fwd()
check('из карусели не уходит в неё, а идёт по каталогу',
  focusId() == 'productCardGrid_2' or focusId() == 'productCardGrid_3', focusId())

-- ===== 6. фокус на обёртке списка: садимся на карточку, а не на обёртку =====
reset(); grid(); dofile(SCRIPT); enable()
FOCUS = nodeById('productCardContentList')
rr = fwd()
check('с обёртки список — вход на карточку', focusId():match('^productCardGrid_%d+$') ~= nil, focusId())

-- ===== 7. карточка под фокусом не из блока-списка (другая разметка) =====
reset(); grid({ stem = 'productCardGridRedesign' }); dofile(SCRIPT); enable()
FOCUS = nodeById('productCardGridRedesign_0')
fwd()
check('главная с Redesign ходит так же', focusId() == 'productCardGridRedesign_1', focusId())
fwd()
check('и держится той же сетки', focusId() == 'productCardGridRedesign_2', focusId())

-- ===== 7b. разрыв в номерах: WB вставила в список свой раздел =====
-- Номера 0, 1, 3, 4: двойку съел заголовок блока «Товары из Беларуси», которого в
-- запросе карточек нет. Шаг обязан перепрыгнуть через дыру, а не прокручивать
-- список и не отдавать жест обычной навигации (иначе фокус встанет на заголовок).
reset()
ROOT = mk({
  id = 'productsLazyGrid', scrollable = true, bounds = VIEW,
  children = {
    card(0, 'Кофе 1 кг Арабика', '40,07 ƃ', 200, 0),
    card(1, 'Гель для душа 1 л', '19,45 ƃ', 200, 623),
    card(3, 'Молоко сухое 400 г', '12,10 ƃ', 1400, 0),
    card(4, 'Батарейки AA 8 шт', '24,01 ƃ', 1400, 623),
  },
})
dofile(SCRIPT); enable()
FOCUS = nodeById('productCardGrid_1')
rr = fwd()
check('через дыру в номерах шаг идёт на следующую карточку',
  focusId() == 'productCardGrid_3', focusId())
check('и список не прокручен', noScroll(), table.concat(SCROLLS, ','))
rr = back()
check('и назад через дыру', focusId() == 'productCardGrid_1', focusId())

-- ===== 7c. другой блок карточек на том же экране =====
-- После каретки productCardGrid_* идёт блок productCardGridRedesign_*: шаг должен
-- продолжить по экрану, а не встать.
reset()
ROOT = mk({
  id = 'productsLazyGrid', scrollable = true, bounds = VIEW,
  children = {
    card(0, 'Кофе 1 кг Арабика', '40,07 ƃ', 200, 0),
    card(1, 'Гель для душа 1 л', '19,45 ƃ', 200, 623),
    card(2, 'Молоко сухое 400 г', '12,10 ƃ', 1400, 0, 'productCardGridRedesign'),
    card(3, 'Батарейки AA 8 шт', '24,01 ƃ', 1400, 623, 'productCardGridRedesign'),
  },
})
dofile(SCRIPT); enable()
FOCUS = nodeById('productCardGrid_1')
rr = fwd()
check('шаг продолжается в блоке с другим именем карточки',
  focusId() == 'productCardGridRedesign_2', focusId())
check('и без прокрутки', noScroll(), table.concat(SCROLLS, ','))

-- ===== 8. Compose пересобрала карточку под курсором: шаг по точному запросу =====
reset(); grid(); dofile(SCRIPT); enable()
FOCUS = nodeById('productCardGrid_0')
fwd()
check('шаг до пересборки', focusId() == 'productCardGrid_1', focusId())
-- узлы, лежавшие под номерами 2 и 3, переименованы (Recycler переиспользовал их)
local a, b = nodeById('productCardGrid_2'), nodeById('productCardGrid_3')
a.id, b.id = 'productCardGrid_9', 'productCardGrid_2'
f, fa = FINDS, FINDALLS
fwd()
check('после пересборки шаг идёт по номеру, а не по старому узлу',
  focusId() == 'productCardGrid_2' and FOCUS == b, focusId())
check('и обошёлся без обхода экрана', FINDALLS == fa, 'findAll=' .. (FINDALLS - fa))

-- ===== 9. курсор теряется (тап по фильтру): снимок и вход =====
reset(); grid(); dofile(SCRIPT); enable()
FOCUS = nodeById('productCardGrid_1')
fwd()
check('шаг от карточки', focusId() == 'productCardGrid_2', focusId())
FOCUS = mk({ id = 'filterButton', clickable = true, bounds = { left = 0, top = 100, right = 300, bottom = 200 } })
CLOCK = CLOCK + 60000 -- снимок устарел
f, fa = FINDS, FINDALLS
rr = fwd()
check('после ухода с карточки список переснят', FINDALLS > fa, 'findAll=' .. (FINDALLS - fa))
check('и фокус встал на карточку', focusId():match('^productCardGrid_%d+$') ~= nil, focusId())

-- ===== 10. переключатель хода в меню =====
reset(); grid(); dofile(SCRIPT); enable()
FOCUS = nodeById('productCardGrid_0')
rr = fwd()
check('по умолчанию шаг идёт', rr ~= false and focusId() == 'productCardGrid_1', focusId())
COMMANDS.walk()
check('ход выключён словом из меню', SPOKEN[1] == 'ход по товарам выключен', SPOKEN[1])
local keep0 = FOCUS
f, fa = FINDS, FINDALLS
local runsBefore = #RUNS
rr = fwd()
check('выключенный жест сам запускает следующий объект', RUNS[runsBefore + 1] == 'NEXT', RUNS[runsBefore + 1])
check('и жест не съеден молча', rr ~= false, tostring(rr))
check('и ничего не ищет', FINDS == f and FINDALLS == fa, 'q=' .. (FINDS - f + FINDALLS - fa))
check('фокус остался на месте', FOCUS == keep0, focusId())
COMMANDS.walk()
check('ход снова включён', SPOKEN[2] == 'ход по товарам включён', SPOKEN[2])
rr = fwd()
check('и снова идёт', rr ~= false and focusId() == 'productCardGrid_2', focusId())

-- ===== 10z. переключатель из меню освобождает жест, не снимая назначения =====
reset(); grid(); dofile(SCRIPT); enable()
FOCUS = nodeById('productCardGrid_0')
COMMANDS.walk()
check('ход выключен словом из меню', SPOKEN[1] == 'ход по товарам выключен', SPOKEN[1])
local keepz = FOCUS
f, fa = FINDS, FINDALLS
runsBefore = #RUNS
rr = fwd()
check('выключенный жест отдаётся навигации по объектам сам', RUNS[runsBefore + 1] == 'NEXT', RUNS[runsBefore + 1])
check('и ничего не ищет', FINDS == f and FINDALLS == fa, 'q=' .. (FINDS - f + FINDALLS - fa))
check('фокус не тронут', FOCUS == keepz, focusId())
COMMANDS.walk()
check('из меню ход включается', SPOKEN[2] == 'ход по товарам включён', SPOKEN[2])
rr = fwd()
check('и после этого шагает', focusId() == 'productCardGrid_1', focusId())
-- ===== 11. путь через управление чтения (нужен, пока в индексе манифест 0.40) =====
reset(); grid(); dofile(SCRIPT); enable()
FOCUS = nodeById('productCardGrid_0')
ctrlNext()
check('управление чтения: вперёд', focusId() == 'productCardGrid_1', focusId())
ctrlPrev()
check('управление чтения: назад', focusId() == 'productCardGrid_0', focusId())
local controls = 0
for _, c in ipairs(EXPORT.manifest.commands) do
  if c.control then controls = controls + 1 end
end
check('в манифесте 0.42 пункта управления хода уже нет', controls == 0, controls)

-- ===== 11b. управление хода выбрано, а ход выключен: оно его и включает =====
reset(); grid(); dofile(SCRIPT); enable()
COMMANDS.walk()
check('ход выключен', SPOKEN[1] == 'ход по товарам выключен', SPOKEN[1])
FOCUS = nodeById('productCardGrid_0')
rr = ctrlNext()
check('выбор управления хода включает ход', SPOKEN[2] == 'ход по товарам включён', SPOKEN[2])
check('и тот же свайп шагает', focusId() == 'productCardGrid_1', focusId())
check('обычное управление при этом не навязывается', #RUNS == 0, table.concat(RUNS, ','))

-- ===== 12. карточка без названия: ждём дорисовку и всё равно садимся =====
reset(); grid(); dofile(SCRIPT); enable()
nodeById('productCardGrid_1').children[2].text = nil
FOCUS = nodeById('productCardGrid_0')
rr = fwd()
check('безымянную пропускаем, если рядом с названием', focusId() == 'productCardGrid_2', focusId() .. ' ' .. tostring(rr))
check('ход не встал', rr ~= false, tostring(rr))
check('её попросили показать целиком', SCROLLS[1] == 'show', table.concat(SCROLLS, ','))

-- ===== 12b. название дорисовалось за ожидание =====
reset(); grid(); dofile(SCRIPT); enable()
local late = nodeById('productCardGrid_1').children[2]
late.text = nil
late.later = { { at = 1, fn = function(n) n.text = 'Чай зелёный Greenfield, 100 г' end } }
FOCUS = nodeById('productCardGrid_0')
rr = fwd()
check('дождались названия', focusId() == 'productCardGrid_1' and FOCUS.children[2].text == 'Чай зелёный Greenfield, 100 г',
  focusId())

-- ===== 12c. названий нет вообще: садимся всё равно, чтобы не встать =====
reset(); grid(); dofile(SCRIPT); enable()
walkDown(ROOT, function(n)
  if n.id == 'productNameText' then n.text = nil end
end)
FOCUS = nodeById('productCardGrid_0')
rr = fwd()
check('без названий ход не встаёт', focusId() == 'productCardGrid_1' and rr ~= false, focusId())

-- ===== 13. вход и выход: автосмена режима, управление хода не выбирается =====
reset(); grid({ carousel = true }); dofile(SCRIPT); enable()
PREFS.pref_selector_auto_switch = true
PREFS.pref_auto_enter_table_navigation_key = true
STORE = {}
ENTER_HOOK({ package = 'com.wildberries.ru' })
check('на входе автосмена выключена', PREFS.pref_selector_auto_switch == false, PREFS.pref_selector_auto_switch)
check('значения сохранены', STORE.autoswitch == '11', STORE.autoswitch)
for _ = 1, 5 do
  local l = TIMERS
  TIMERS = {}
  for _, fn in ipairs(l) do fn() end
end
check('управление хода на входе НЕ выбирается', #RUNS == 0, table.concat(RUNS, ','))
LEAVE_HOOK({ package = 'com.wildberries.ru' })
check('на выходе автосмена вернулась', PREFS.pref_selector_auto_switch == true, PREFS.pref_selector_auto_switch)
check('память очищена', STORE.autoswitch == nil, STORE.autoswitch)

-- ===== 15. пустой экран: жест читалке, обход один за 10 секунд =====
reset()
ROOT = mk({ id = 'toolbar', clickable = true, bounds = { left = 0, top = 0, right = 1240, bottom = 200 } })
dofile(SCRIPT); enable()
enable()
FOCUS = ROOT
rr = fwd()
check('без карточек свайп идёт обычной навигации', rr ~= false and RUNS[#RUNS] == 'NEXT', tostring(rr) .. '/' .. tostring(RUNS[#RUNS]))
fa = FINDALLS
rr = fwd()
check('повторная диагностика не гоняется', FINDALLS - fa < 4, FINDALLS - fa)

print(fails == 0 and 'ХОД WB ЧИСТЫЙ' or ('ПРОВАЛОВ: ' .. fails))
os.exit(fails == 0 and 0 or 1)
