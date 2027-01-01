-- Проверка озвучки выбранного варианта WB 0.45 (drafts/ru.cuber.wildberries.lua).
-- Запуск: lua55 test-wbsel.lua   (из папки drafts)
--
-- Две живые формы карточки (снято деревом 22.12 через treedump):
--  • обычная: цена в подписи «Цена товара NN,NN» (itemPriceText);
--  • распродажа: itemPriceText НЕТ, большая цена в wbWalletPriceText, а
--    «Цена товара без скидки» — зачёркнутая, её брать не надо.
-- У каждого варианта свой артикул — productTitle меняется, и это и есть
-- наименование варианта. Озвучка: сначала цена, потом название.

local SCRIPT = './ru.cuber.wildberries.lua'

local SCREEN, SPOKEN, TIMERS, CONTENT_HOOK, NOW, REGEX_ERRORS

-- SandFly матчит matches как Java-регулярку; голый Lua-класс (%d) в ней ложен.
local function toLuaPattern(p)
  if p:find('%%[dsnw]') then REGEX_ERRORS = REGEX_ERRORS + 1 end
  return (p:gsub('\\(%d)', '%%1'):gsub('\\s', '%%s'))
end
local function rematch(v, p) return v:find(toLuaPattern(p)) ~= nil end

local function fieldOf(n, q)
  local field = q.field or 'text'
  if field == 'id' then
    local v = n.id
    if v and v:find('/') then v = v:match('/(.*)$') end
    return v
  elseif field == 'contentDescription' or field == 'description' then
    return n.contentDescription
  end
  return n.text
end

local function nodeMatch(n, q)
  if q.id and n.id ~= 'com.wildberries.ru:id/' .. q.id and n.id ~= q.id then return false end
  if q.matches then
    local v = fieldOf(n, q)
    if not (v and rematch(v, q.matches)) then return false end
  end
  if q.className and n.className ~= q.className then return false end
  if q.inside and n.inBlock ~= q.inside.id then return false end
  return (q.id or q.matches or q.className) ~= nil
end

sf = {
  screen = {
    find = function(q)
      for _, n in ipairs(SCREEN) do if nodeMatch(n, q) then return n end end
      return nil
    end,
    findAll = function(q, lim)
      local out = {}
      for _, n in ipairs(SCREEN) do
        if nodeMatch(n, q) and #out < (lim or 50) then out[#out + 1] = n end
      end
      return out
    end,
    focused = function() return nil end,
    root = function() return nil end,
    windows = function() return {} end,
  },
  storage = { get = function() return nil end, set = function() end, remove = function() end },
  rules = { add = function() end },
  speak = function(t) SPOKEN[#SPOKEN + 1] = t end,
  setTimeout = function(fn) TIMERS[#TIMERS + 1] = fn end,
  sleep = function() NOW = NOW + 100 end,
  clock = function() return NOW end,
  log = { info = function() end, warn = function() end, error = function() end, debug = function() end },
  onCommand = function() end,
  onFocus = function() end,
  onClick = function() end,
  onScroll = function() end,
  onAppEnter = function() end,
  onAppLeave = function() end,
  onContentChange = function(fn) CONTENT_HOOK = fn end,
  text = { replace = function(t, p, w) return (t:gsub(p, w)) end },
  commands = { run = function() end, list = function() return {} end },
}
java = nil
SF_TEST = true

local function load()
  SPOKEN, TIMERS, CONTENT_HOOK = {}, {}, nil
  REGEX_ERRORS = 0
  NOW = 1000
  dofile(SCRIPT)
end
local function flush()
  local guard = 0
  while #TIMERS > 0 and guard < 30 do
    local l = TIMERS; TIMERS = {}
    for _, fn in ipairs(l) do fn() end
    guard = guard + 1
  end
end

local fails = 0
local function check(name, cond, detail)
  if cond then print('ok   ' .. name)
  else fails = fails + 1; print('FAIL ' .. name .. '  ->  ' .. tostring(detail)) end
end

local CUR = '\226\131\133'   -- новый значок валюты WB (U+20C5)
local PKG = 'com.wildberries.ru:id/'

-- обычная карточка: цена в подписи itemPriceText, зачёркнутая рядом
local function cardNormal(sel, title, price)
  SCREEN = {
    { id = PKG .. 'productTitle', text = title },
    { id = PKG .. 'itemPriceText', text = price .. ' ' .. CUR,
      contentDescription = 'Цена товара ' .. price .. ' ' .. CUR },
    { id = PKG .. 'itemPriceWithoutDiscountText', text = '150,82 ' .. CUR,
      contentDescription = 'Цена товара без скидки 150,82 ' .. CUR },
    { id = PKG .. 'colorsAndSizesBlock' },
    { id = PKG .. ('colorItem_' .. sel .. '_selected') },
    { id = PKG .. ('colorItem_' .. sel) },
  }
end
-- распродажа: itemPriceText нет, большая цена в wbWalletPriceText
local function cardSale(sel, title, wallet)
  SCREEN = {
    { id = PKG .. 'productTitle', text = title },
    { id = PKG .. 'wbWalletPriceText', text = wallet and (wallet .. ' ' .. CUR) or '' },
    { id = PKG .. 'itemPriceWithoutDiscountText', text = '40,07 ' .. CUR,
      contentDescription = 'Цена товара без скидки 40,07 ' .. CUR },
    { id = PKG .. 'colorsAndSizesBlock' },
    { id = PKG .. ('colorItem_' .. sel .. '_selected') },
    { id = PKG .. ('colorItem_' .. sel) },
  }
end

-- ===== самопроверка мока: голый %d = ошибка регулярки =====
load()
REGEX_ERRORS = 0
rematch('colorItem_5', '^colorItem_%d+')
check('мок ловит голый %d как ошибку', REGEX_ERRORS > 0, 'не поймал')

-- 0.46: объявление ОДНОЙ фразой, по порядку цена, потом наименование.
-- (0.47 — раздельные куски — откатана, тест сверяем с текущей сборкой.)
local function chunksAfter(before)
  local out = {}
  for i = before + 1, #SPOKEN do out[#out + 1] = SPOKEN[i] end
  return out
end

-- ===== обычная карточка: вход молчит, тап = одна фраза «цена, название» =====
load()
cardNormal(5, 'EXXE • Гель Увлажняющий 400мл', '55,64')
CONTENT_HOOK({ package = 'com.wildberries.ru' })
flush()
check('обычная: вход молчит', #SPOKEN == 0, table.concat(SPOKEN, ' | '))

local b = #SPOKEN
cardNormal(3, 'EXXE • Гель Сила природы 400мл', '49,90')
CONTENT_HOOK({ package = 'com.wildberries.ru' })
flush()
local parts = chunksAfter(b)
local said = table.concat(parts, ' | ')
check('обычная: одна фраза', #parts == 1, table.concat(parts, ' || '))
check('обычная: озвучена цена', said:find('49,90', 1, true) ~= nil, said)
check('обычная: озвучено название', said:find('Сила природы', 1, true) ~= nil, said)
check('обычная: цена ПЕРЕД названием', said:find('49,90', 1, true) < said:find('Сила природы', 1, true), said)
check('обычная: валюта byn', said:find('byn', 1, true) ~= nil, said)
check('обычная: зачёркнутая 150,82 не попала', not said:find('150,82', 1, true), said)

-- ===== распродажа: цена из wbWalletPriceText, «без скидки» игнор =====
load()
cardSale(4, 'EXXE • Гель Ледяная свежесть 1л', '19,78')
CONTENT_HOOK({ package = 'com.wildberries.ru' })
flush()
check('распродажа: вход молчит', #SPOKEN == 0, table.concat(SPOKEN, ' | '))
b = #SPOKEN
cardSale(6, 'EXXE • Гель Энергия и сила 400мл', '21,40')
CONTENT_HOOK({ package = 'com.wildberries.ru' })
flush()
local s2 = table.concat(chunksAfter(b), ' | ')
check('распродажа: цена из кошелька озвучена', s2:find('21,40', 1, true) ~= nil, s2)
check('распродажа: название озвучено', s2:find('Энергия', 1, true) ~= nil, s2)
check('распродажа: цена перед названием', s2:find('21,40', 1, true) < s2:find('Энергия', 1, true), s2)
check('распродажа: зачёркнутая 40,07 не попала', not s2:find('40,07', 1, true), s2)

-- ===== повтор на том же варианте и возврат в карточку: молчим =====
load()
cardSale(6, 'EXXE • Гель Энергия и сила 400мл', '21,40')
CONTENT_HOOK({ package = 'com.wildberries.ru' }); flush()
local before = #SPOKEN
CONTENT_HOOK({ package = 'com.wildberries.ru' }); flush()
check('без смены выбора не болтаем', #SPOKEN == before, table.concat(SPOKEN, ' | '))

SCREEN = { { id = PKG .. 'productTitle', text = 'список' } }
CONTENT_HOOK({ package = 'com.wildberries.ru' }); flush()
cardSale(1, 'EXXE • Гель Океан 400мл', '40,00')
CONTENT_HOOK({ package = 'com.wildberries.ru' }); flush()
check('возврат в карточку не объявляет дефолт', #SPOKEN == before, table.concat(SPOKEN, ' | '))

-- ===== чужой пакет: тихо =====
before = #SPOKEN
CONTENT_HOOK({ package = 'ru.ozon.app.android' }); flush()
check('на чужом пакете тихо', #SPOKEN == before, table.concat(SPOKEN, ' | '))

print(fails == 0 and 'ВЫБОР ВАРИАНТА WB ЧИСТЫЙ' or ('ПРОВАЛОВ: ' .. fails))
os.exit(fails == 0 and 0 or 1)
