-- Офлайновая проверка логики drafts/darkscreen.lua. Запуск: lua55 test-darkscreen.lua

local sys = { screen_brightness = 120, screen_brightness_mode = 1 }
local writes = {}
local device = {}
local SPOKEN = {}
local COMMANDS = {}
local HOOKS = {}
local store = {}

local Settings = {}
function Settings:getInt(cr, name)
  local v = sys[name]
  if v == nil then error('SettingNotFoundException') end
  return v
end
function Settings:setInt(cr, name, value)
  sys[name] = value
  writes[#writes + 1] = name .. '=' .. tostring(value)
  return true
end

local Service = { getContentResolver = function() return 'cr' end }
local TB = { getInstance = function() return Service end }

java = {
  import = function(name)
    if name == 'android.provider.Settings$System' then return Settings end
    if name == 'com.google.android.marvin.talkback.TalkBackService' then return TB end
    error('нет такого класса: ' .. name)
  end,
}

sf = {
  storage = {
    get = function(k) return store[k] end,
    set = function(k, v) store[k] = v end,
    remove = function(k) store[k] = nil end,
  },
  speak = function(t) SPOKEN[#SPOKEN + 1] = t end,
  onCommand = function(id, fn) COMMANDS[id] = fn end,
  onAppEnter = function(fn) HOOKS.enter = fn end,
  onAppLeave = function(fn) HOOKS.leave = fn end,
  onWindowChange = function(fn) HOOKS.window = fn end,
  device = {
    set = function(name, value)
      device[#device + 1] = name .. '=' .. tostring(value)
      return true
    end,
  },
}

local path = (arg[0] or '.'):match('^(.*)[/\\]') or '.'
dofile(path .. '/darkscreen.lua')

local fails = 0
local function check(name, cond, detail)
  if cond then
    print('ok   ' .. name)
  else
    fails = fails + 1
    print('FAIL ' .. name .. (detail ~= nil and ('  ->  ' .. tostring(detail)) or ''))
  end
end

-- 1. загрузка скрипта: запомнили настоящие значения и погасили
check('запомнена яркость', store.bright == 120, store.bright)
check('запомнен режим автояркости', store.mode == 1, store.mode)
check('автояркость выключена', sys.screen_brightness_mode == 0, sys.screen_brightness_mode)
check('яркость в нуле', sys.screen_brightness == 0, sys.screen_brightness)

-- 2. смена приложения не должна перезаписать запоминаемые нулями
sys.screen_brightness = 0
HOOKS.enter({ package = 'tw.nekomimi.nekogram' })
HOOKS.leave({ package = 'tw.nekomimi.nekogram' })
HOOKS.window({})
check('память не затёрта нулём', store.bright == 120, store.bright)
check('снова погашено', sys.screen_brightness == 0, sys.screen_brightness)

-- 3. команда «Вернуть яркость»
COMMANDS.restore({ id = 'restore' })
check('яркость вернулась', sys.screen_brightness == 120, sys.screen_brightness)
check('ре автояркости вернулся', sys.screen_brightness_mode == 1, sys.screen_brightness_mode)
check('сказано вслух', SPOKEN[#SPOKEN] == 'яркость 120', SPOKEN[#SPOKEN])
check('флаг ручного режима снят с памяти', store.bright == nil, store.bright)

-- 4. после возврата hooks не должны снова гасить
HOOKS.enter({ package = 'by.e_dostavka.edostavka' })
HOOKS.window({})
check('после возврата не погасило', sys.screen_brightness == 120, sys.screen_brightness)

-- 5. команда «Погасить экран» возвращает эффект
COMMANDS.dark({ id = 'dark' })
check('погасило по команде', sys.screen_brightness == 0, sys.screen_brightness)
check('запомнила настоящую яркость снова', store.bright == 120, store.bright)
check('сказано вслух', SPOKEN[#SPOKEN] == 'экран погашен', SPOKEN[#SPOKEN])

-- 6. путь через sf.device тоже дергался
local usedDevice = false
for _, v in ipairs(device) do if v:find('brightness=0%%') then usedDevice = true end end
check('sf.device.set яркостью вызван', usedDevice or (#device > 0), table.concat(device, ','))

print(fails == 0 and 'ВСЕ ПРОВЕРКИ ЧИСТЫЕ' or ('ПРОВАЛОВ: ' .. fails))
os.exit(fails == 0 and 0 or 1)
