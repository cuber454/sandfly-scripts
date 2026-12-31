-- Тёмный экран: гасит яркость, пока работает читалка, и возвращает её обратно.
--
-- Как это устроено и почему именно так:
-- - скрипт глобальный (без apps), значит SandFly грузит его вместе с собой и
--   выгружает, когда экран гаснет, читалка на паузе или скрипты выключены;
-- -SandFly НЕ даёт глобальному скрипту команду «меня выгрузили»: в ScriptManager
--   appLeave при выгрузке уходит только скриптам, привязанным к приложению
--   (ScriptManager.kt: unload() -> if (!isGlobal) notifyApp("appLeave")), а
--   ScriptRuntime.close() никаких хуков в Lua не зовёт. Поэтому возврат яркости
--   сделан командой, а не автоматическим: тапаешь «Вернуть яркость» — и всё как было;
-- - исходная яркость и режим автояркости запоминаются в sf.storage один раз,
--   чтобы не записать туда нули;
-- - если хочется именно «погас и сам вернулся при выключении читалки» — это умеет
--   штатная команда SandFly «Защитить экран» / «Отменить затемнение экрана»:
--   она гасит дисплей полностью и сама снимает затемнение, когда служба падает.
--
-- Права: java (писать Settings.System), system (sf.device на случай, если java
-- не даст), speech (сказать, что вернули).

local manifest = {
  id = 'ru.cuber.darkscreen',
  name = 'Тёмный экран',
  author = 'Cuber',
  version = '0.1',
  description = 'Как только читалка заработала — яркость экрана в ноль, режим автояркости выключен. Команда «Вернуть яркость» (в меню SandFly) ставит обратно те значения, что были до затемнения.',
  minApiVersion = 6,
  testedApiVersion = 7,
  permissions = { 'java', 'system', 'speech' },

  commands = {
    { id = 'restore', title = 'Вернуть яркость', menu = true },
    { id = 'dark', title = 'Погасить экран', menu = true },
  },
}

local KEY_BRIGHT = 'bright'
local KEY_MODE = 'mode'
local KEY_OFF = 'manual'
local DARK = 0

local function settings()
  local TB = java.import('com.google.android.marvin.talkback.TalkBackService')
  local svc = TB:getInstance()
  if not svc then return nil end
  return java.import('android.provider.Settings$System'), svc:getContentResolver()
end

local function read(name, fallback)
  local S, cr = settings()
  if not S then return fallback end
  local ok, v = pcall(function() return S:getInt(cr, name) end)
  if ok and type(v) == 'number' then return v end
  return fallback
end

local function write(name, value)
  local S, cr = settings()
  if not S then return false end
  local ok, done = pcall(function() return S:setInt(cr, name, value) end)
  return ok and done and true or false
end

-- запасной путь через sf.device, если прямой записи в настройки не получится
local function deviceSet(name, value)
  if not (sf.device and sf.device.set) then return false end
  local ok, done = pcall(sf.device.set, name, value)
  return ok and done and true or false
end

local function dim()
  -- если яркость только что возвращена командой — не трогаем до следующей загрузки
  if sf.storage.get(KEY_OFF) then return end
  -- запоминаем настоящие значения только когда ещё не затемнены
  if not sf.storage.get(KEY_BRIGHT) then
    local now = read('screen_brightness', nil)
    if now ~= nil and now ~= DARK then sf.storage.set(KEY_BRIGHT, now) end
  end
  if not sf.storage.get(KEY_MODE) then
    sf.storage.set(KEY_MODE, read('screen_brightness_mode', 0))
  end
  write('screen_brightness_mode', 0)
  deviceSet('adaptiveBrightness', 'off')
  if not write('screen_brightness', DARK) then
    if not deviceSet('brightness', '0%') then
      write('screen_brightness', 1)
    end
  end
end

local function restore(quiet)
  local b = sf.storage.get(KEY_BRIGHT)
  local m = sf.storage.get(KEY_MODE)
  if b then
    if not write('screen_brightness', b) then deviceSet('brightness', b) end
    sf.storage.remove(KEY_BRIGHT)
  end
  if m ~= nil then
    write('screen_brightness_mode', m)
    if m == 1 then deviceSet('adaptiveBrightness', 'on') end
    sf.storage.remove(KEY_MODE)
  end
  -- с этого момента не засвечиваем, пока скрипт не перезагрузится или не позовут «Погасить экран»
  sf.storage.set(KEY_OFF, 1)
  if not quiet then
    if b then sf.speak('яркость ' .. tostring(b)) else sf.speak('яркость не менялась') end
  end
end

-- засветить сразу, как читалка подняла скрипт, и после каждого изменения экрана
sf.storage.remove(KEY_OFF)
dim()

sf.onAppEnter(function() dim() end)
sf.onAppLeave(function() dim() end)
sf.onWindowChange(function() dim() end)

sf.onCommand('dark', function()
  sf.storage.remove(KEY_OFF)
  dim()
  sf.speak('экран погашен')
end)
sf.onCommand('restore', function() restore(false) end)
