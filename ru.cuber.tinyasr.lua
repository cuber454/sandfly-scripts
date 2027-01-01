-- Офлайн-диктовка TinyASR для SandFly.
--
-- Что это. Одна кнопка (жест, который назначаешь ты сам): подносишь телефон и
-- говоришь — фраза встаёт в поле по курсору и проговаривается. Интернет, ключи и
-- подписка не нужны: распознавание идёт на телефоне движком TinyASR
-- (github.com/dkaraush/tinyasr, GPL-3.0-or-later).
--
-- Языки. 36 пакетов: русский, английский, украинский, белорусский, китайский,
-- немецкий, польский, турецкий, казахский и другие. Каждый пакет весит около
-- 30-40 МБ и скачивается один раз в служебную папку SandFly; после этого
-- диктовка работает без сети. Внутри пакета можно задать один язык или оставить
-- автоматическое определение.
--
-- Настройки. Режим (пауза кончает запись или только повторный жест), пауза после
-- речи, уровень шума, символы после фразы, автоматическая отправка, подсказки
-- пустого поля, щелчки и их громкость, озвучивание вставленного текста,
-- вибрация и её длительность, выгрузка модели из памяти, сервер загрузки,
-- текст без знаков препинания. Жест или команда вне поля ввода открывает окно
-- настроек; те же значения видны на странице скрипта.
--
-- Голосовые команды. Скажи вместо фразы «отмена» — уберётся последнее
-- предложение, «очистить» — поле очистится, «настройки» — откроются настройки,
-- «режим» — переключится способ заканчивать запись.
--
-- Откуда файлы. Мост к движку (dex) вшит в этот файл и выкладывается в папку
-- скрипта при первом запуске. Библиотеку и служебные модели скрипт берёт из
-- пакета .ppk, который лежит в Загрузках или во внутренней памяти, и распаковывает
-- один раз. Языковые пакеты качаются сами.
--
-- Жест командам назначает пользователь: SandFly → Команды → Скрипты →
-- «Диктовка TinyASR».

local manifest = {
  id = 'ru.cuber.tinyasr',
  name = 'Диктовка TinyASR',
  author = 'Cuber',
  version = '2',
  description =
    'Офлайн-диктовка: жест начинает запись, пауза после речи её кончает, фраза встаёт в поле по курсору и проговаривается. 36 языковых пакетов по 30-40 МБ, скачиваются один раз, дальше интернет не нужен. Настройки: режим окончания записи, пауза, уровень шума, символы после фразы, автоматическая отправка, подсказки пустого поля, щелчки, озвучивание, вибрация, выгрузка модели. Голосовые команды: отмена, очистить, настройки, режим. Первый запуск распаковывает движок из пакета TinyASR (.ppk) и укладывает свой мост в служебную папку.',
  minApiVersion = 6,
  testedApiVersion = 7,
  apps = {},
  permissions = { 'screen', 'actions', 'speech', 'input', 'java', 'clipboard', 'dialogs' },
  settings = {
    {
      key = 'package', type = 'button', title = 'Пакет языков',
      summary = 'Русский, английский, украинский — скачан',
    },
    {
      key = 'language', type = 'list', title = 'Язык распознавания', default = 'auto',
      summary = 'Автоопределение выбирает один язык записи; для смешанных фраз выбери язык сам',
      options = {
        { value = 'auto', label = 'Определять автоматически' },
        { value = 'ru', label = 'Русский' },
        { value = 'en', label = 'Английский' },
        { value = 'uk', label = 'Украинский' },
      },
    },
    {
      key = 'mode', type = 'list', title = 'Режим диктовки', default = 1,
      options = {
        { value = 1, label = 'Автоматически: текст вставляется после паузы' },
        { value = 2, label = 'Вручную: текст вставляется по повторному жесту' },
      },
    },
    {
      key = 'pause', type = 'list', title = 'Период тишины для конца фразы', default = 1500,
      summary = 'Через сколько молчания фраза считается законченной',
      options = {
        { value = 500, label = '0,5 секунды' },
        { value = 1000, label = '1 секунда' },
        { value = 1500, label = '1,5 секунды' },
        { value = 2000, label = '2 секунды' },
        { value = 2500, label = '2,5 секунды' },
        { value = 3000, label = '3 секунды' },
        { value = 4000, label = '4 секунды' },
        { value = 5000, label = '5 секунд' },
      },
    },
    {
      key = 'noise', type = 'list', title = 'Уровень шума', default = 5,
      summary = 'Чем выше, тем громче надо говорить, чтобы шум не считался речью',
      options = {
        { value = 1, label = 'Уровень 1, самый чувствительный' },
        { value = 2, label = 'Уровень 2' },
        { value = 3, label = 'Уровень 3' },
        { value = 4, label = 'Уровень 4' },
        { value = 5, label = 'Уровень 5, по умолчанию' },
        { value = 6, label = 'Уровень 6' },
        { value = 7, label = 'Уровень 7' },
        { value = 8, label = 'Уровень 8' },
        { value = 9, label = 'Уровень 9' },
        { value = 10, label = 'Уровень 10, нужен громкий голос' },
      },
    },
    {
      key = 'endSymbols', type = 'text', title = 'Символы после фразы', default = ' ',
      summary = 'Добавляются в конец каждой фразы. \\n — перенос строки, \\t — табуляция',
    },
    { key = 'autoSend', type = 'switch', title = 'Отправлять сообщение после диктовки', default = false },
    { key = 'hintDetect', type = 'switch', title = 'Считать поле с подписью пустым', default = true },
    {
      key = 'hints', type = 'text', title = 'Подписи пустого поля', default = 'Сообщение|Комментарий',
      summary = 'Через вертикальную черту. Если в поле такая подпись, фраза заменяет её, а не добавляется',
    },
    { key = 'clicks', type = 'switch', title = 'Щелчки вместо слов о начале и конце', default = true },
    {
      key = 'clickVolume', type = 'list', title = 'Громкость щелчков', default = 80,
      options = {
        { value = 0, label = 'Без звука' },
        { value = 10, label = '10 процентов' },
        { value = 20, label = '20 процентов' },
        { value = 30, label = '30 процентов' },
        { value = 40, label = '40 процентов' },
        { value = 50, label = '50 процентов' },
        { value = 60, label = '60 процентов' },
        { value = 70, label = '70 процентов' },
        { value = 80, label = '80 процентов' },
        { value = 90, label = '90 процентов' },
        { value = 100, label = '100 процентов' },
      },
    },
    { key = 'sounds', type = 'switch', title = 'Звук в конце записи', default = false },
    {
      key = 'echo', type = 'list', title = 'Озвучивать вставленный текст', default = 3,
      options = {
        { value = 1, label = 'Не озвучивать' },
        { value = 2, label = 'Озвучивать сразу' },
        { value = 3, label = 'Озвучивать с задержкой в десятую долю секунды' },
      },
    },
    { key = 'vib', type = 'switch', title = 'Вибрация начала, конца и ошибки', default = true },
    {
      key = 'vibMs', type = 'list', title = 'Длительность вибрации', default = 80,
      options = {
        { value = 30, label = '30 миллисекунд' },
        { value = 50, label = '50 миллисекунд' },
        { value = 80, label = '80 миллисекунд' },
        { value = 100, label = '100 миллисекунд' },
        { value = 150, label = '150 миллисекунд' },
        { value = 200, label = '200 миллисекунд' },
        { value = 300, label = '300 миллисекунд' },
      },
    },
    {
      key = 'unload', type = 'list', title = 'Выгружать модель из памяти', default = 1800000,
      summary = 'Дольше держится — быстрее начинает, но занимает память',
      options = {
        { value = 0, label = 'Сразу после распознавания' },
        { value = 60000, label = 'Через 1 минуту' },
        { value = 300000, label = 'Через 5 минут' },
        { value = 900000, label = 'Через 15 минут' },
        { value = 1800000, label = 'Через 30 минут' },
        { value = -1, label = 'Не выгружать' },
      },
    },
    { key = 'reboot', type = 'switch', title = 'Перезапускать движок после сбоя', default = true },
    { key = 'plain', type = 'switch', title = 'Писать без знаков препинания', default = false },
    {
      key = 'server', type = 'list', title = 'Сервер загрузки пакетов', default = 'hf',
      options = {
        { value = 'hf', label = 'Hugging Face' },
        { value = 'mirror', label = 'Зеркало hf-mirror.com' },
      },
    },
    { key = 'check', type = 'button', title = 'Проверить установку', summary = 'Скажет вслух, готов ли движок' },
    { key = 'wipe', type = 'button', title = 'Сбросить настройки', summary = 'Вернуть всё, как при установке' },
  },
  commands = {
    { id = 'voice', title = 'Диктовать' },
    { id = 'settings', title = 'Настройки диктовки' },
    { id = 'package', title = 'Сменить пакет языков' },
    { id = 'last', title = 'Последний текст' },
  },
}

-- Каталог пакетов и dex моста добавляет сборка (build-dictation.ps1).
local CATALOG = nil
local DEX64 = nil
--CATALOG--
--DEX--

local REVISION = '444b8ff30da9237f4b0e9532bf483d158dde40cb'
local HOSTS = { hf = 'https://huggingface.co', mirror = 'https://hf-mirror.com' }
local BRIDGE_CLASS = 'ru.cuber.dictation.TinyBridge'
local CACHE_KEY = 'ru.cuber.tinyasr.bridge.v3'

if CATALOG == nil then
  CATALOG = {
    {
      id = 'en-ru-uk', title = 'Русский, английский, украинский', bytes = 33400935,
      sha256 = '5215d4e6c90b9c119f1267862d83833ba5b6ea9c28c5df4ebefe4265e26f2f53',
      langs = { 'ru', 'en', 'uk' }, names = { 'Русский', 'Английский', 'Украинский' },
    },
  }
end

-- ============================================================ служебное

local function J(name)
  if java == nil then return nil end
  local ok, cls = pcall(java.import, name)
  return ok and cls or nil
end

local File = J('java.io.File')
local System = J('java.lang.System')

local function setting(key, fallback)
  local ok, v = pcall(sf.settings.get, key)
  if not ok or v == nil then return fallback end
  return v
end

local function trim(s)
  s = tostring(s or '')
  s = s:gsub('^%s+', ''):gsub('%s+$', '')
  return s
end

local RU_LOWER = {
  ['А']='а',['Б']='б',['В']='в',['Г']='г',['Д']='д',['Е']='е',['Ё']='ё',['Ж']='ж',['З']='з',
  ['И']='и',['Й']='й',['К']='к',['Л']='л',['М']='м',['Н']='н',['О']='о',['П']='п',['Р']='р',
  ['С']='с',['Т']='т',['У']='у',['Ф']='ф',['Х']='х',['Ц']='ц',['Ч']='ч',['Ш']='ш',['Щ']='щ',
  ['Ъ']='ъ',['Ы']='ы',['Ь']='ь',['Э']='э',['Ю']='ю',['Я']='я',
}
local function lowerRu(s)
  s = tostring(s or '')
  s = s:gsub('%u', function(c) return c:lower() end)
  for up, low in pairs(RU_LOWER) do
    s = s:gsub(up, low)
  end
  return s
end

local function nowMs()
  if System == nil then return tostring(os.time()) end
  local ok, t = pcall(function() return System:currentTimeMillis() end)
  if ok and t ~= nil then return tostring(t) end
  return tostring(os.time())
end

-- Папка SandFly, куда скрипт кладёт мост, библиотеку и модели.
local DIR, MODELS, WORK, DEXDIR, CACHE, JAR, LIB
do
  local base = '/data/user/0/io.github.aaron_gh.sandfly/files'
  local ok, d = pcall(function()
    local TB = J('com.google.android.marvin.talkback.TalkBackService')
    local svc = TB:getInstance()
    return tostring(svc:getFilesDir():getAbsolutePath())
  end)
  if ok and type(d) == 'string' and d ~= '' then base = d end
  DIR = base .. '/tinyasr'
  MODELS, WORK, DEXDIR, CACHE = DIR .. '/models', DIR .. '/work', DIR .. '/dex', DIR .. '/cache'
  JAR, LIB = DIR .. '/bridge2.jar', DIR .. '/libtinyasr2.so'
end

local LOGFILE = nil

local function log(s)
  local line = tostring(s):sub(1, 3800)
  pcall(sf.log.info, line)
  if LOGFILE == nil then
    if DIR == nil then return end
    LOGFILE = DIR .. '/log2.txt'
  end
  pcall(function()
    local f = File(LOGFILE)
    if f:exists() and f:length() > 200000 then f:delete() end
    local FileWriter = J('java.io.FileWriter')
    local w = FileWriter(File(LOGFILE), true)
    w:write(os.date('%d.%m %H:%M:%S ') .. line:gsub('[\r\n]+', ' ') .. '\n')
    w:close()
  end)
end

local function say(text, interrupt)
  if text == nil or text == '' then return end
  pcall(sf.speak, tostring(text), { interrupt = interrupt and true or false })
end

local function shortErr(e)
  local s = tostring(e or 'неизвестная ошибка')
  s = s:gsub('\n.*', ''):gsub('^.-Exception:%s*', ''):gsub('^.-Error:%s*', '')
  if #s > 160 then s = s:sub(1, 160) end
  return s
end

local function context()
  local TB = J('com.google.android.marvin.talkback.TalkBackService')
  if TB == nil then return nil end
  local svc = nil
  pcall(function() svc = TB:getInstance() end)
  return svc
end

local function path(p)
  if File == nil or p == nil then return nil end
  local ok, f = pcall(function() return File(p) end)
  return ok and f or nil
end

local function hasFile(p, size)
  local f = path(p)
  if f == nil then return false end
  local ok, yes = pcall(function() return f:isFile() and (size == nil or f:length() >= size) end)
  return ok and yes == true
end

local function mb(n)
  return string.format('%.0f МБ', (tonumber(n) or 0) / 1048576)
end

-- ============================================================ пакеты языков

local function pkgById(id)
  for i = 1, #CATALOG do
    if CATALOG[i].id == id then return CATALOG[i] end
  end
  return nil
end

local function pkgId()
  local v = nil
  pcall(function() v = sf.storage.get('package', 'en-ru-uk') end)
  return tostring(v or 'en-ru-uk')
end

local function pkg()
  return pkgById(pkgId()) or CATALOG[1]
end

local function setPackage(p)
  pcall(sf.storage.set, 'package', p.id)
end

local function pkgTzf(p) return WORK .. '/' .. p.id .. '.tzf' end
local function pkgGz(p) return MODELS .. '/' .. p.id .. '.tzf.gz' end
local function pkgReady(p) return hasFile(pkgTzf(p), 1000000) end

local function pkgLabel(p)
  local size = p.bytes and mb(p.bytes) or '??'
  if pkgReady(p) then return p.title .. ' — скачан' end
  return p.title .. ' — ' .. size
end

-- Список языков пакета для настройки «Язык».
local function languageItems(p)
  local opts = { { value = 'auto', label = 'Определять автоматически' } }
  for i = 1, #(p.names or {}) do
    opts[#opts + 1] = { value = p.langs[i], label = p.names[i] }
  end
  return opts
end

local function applyLanguageOptions(p)
  local opts = languageItems(p)
  pcall(sf.settings.setOptions, 'language', opts)
  local cur = setting('language', 'auto')
  if cur ~= 'auto' then
    local found = false
    for i = 1, #p.langs do
      if p.langs[i] == cur then found = true break end
    end
    if not found then pcall(sf.settings.set, 'language', 'auto') end
  end
end

-- Пакет выбран кнопкой: подписью кнопки служит название пакета и его состояние.
local function applyPackageOptions()
  pcall(sf.settings.setSummary, 'package', pkg().title .. (pkgReady(pkg()) and ' — скачан' or ' — не скачан'))
end

-- ============================================================ файлы движка

local SHARED = { 'silero_vad.onnx', 'tinylid.bin', 'tinypar.tpar' }

local function engineReady()
  if java == nil then return false, 'скрипту нужно разрешение Java' end
  if DEX64 == nil then return false, 'в файле скрипта нет моста к движку' end
  if not hasFile(JAR) then return false, 'мост ещё не уложен' end
  if not hasFile(LIB, 500000) then return false, 'нет библиотеки движка' end
  for i = 1, #SHARED do
    if not hasFile(MODELS .. '/' .. SHARED[i] .. '.gz') then
      return false, 'нет файла ' .. SHARED[i] .. '.gz'
    end
  end
  local p = pkg()
  if not pkgReady(p) then return false, 'пакет «' .. p.title .. '» не скачан' end
  return true
end

local PACKAGE_DIRS = { '/storage/emulated/0/Download', '/storage/emulated/0' }

-- Ищем пакет .ppk с движком: сначала Загрузки, потом корень памяти.
local function findPackage()
  if File == nil then return nil end
  for _, dir in ipairs(PACKAGE_DIRS) do
    local d = path(dir)
    if d ~= nil then
      local ok, names = pcall(function() return d:list() end)
      if ok and names then
        for i = 1, #names do
          local name = lowerRu(tostring(names[i]))
          if name:match('%.ppk$') then
            if name:find('tinyasr', 1, true) or name:find('диктовка', 1, true)
              or name:find('dictation', 1, true) then
              return dir .. '/' .. tostring(names[i])
            end
          end
        end
        for i = 1, #names do
          local name = lowerRu(tostring(names[i]))
          if name:match('%.ppk$') then return dir .. '/' .. tostring(names[i]) end
        end
      end
    end
  end
  return nil
end

local function copyStream(input, output)
  local Channels, ByteBuffer = J('java.nio.channels.Channels'), J('java.nio.ByteBuffer')
  if Channels == nil or ByteBuffer == nil then error('нет java.nio') end
  local src = Channels:newChannel(input)
  local dst = Channels:newChannel(output)
  local buf = ByteBuffer:allocate(65536)
  local since = 0
  while true do
    buf:clear()
    local read = src:read(buf)
    buf:flip()
    if read == nil or tonumber(read) <= 0 then break end
    while buf:hasRemaining() do dst:write(buf) end
    since = since + 1
    if since >= 32 then
      since = 0
      pcall(sf.sleep, 1)
    end
  end
  pcall(function() src:close() end)
  pcall(function() dst:close() end)
end

local function extract(zf, entry, target)
  local out = path(target)
  if out == nil then error('нет пути для ' .. tostring(target)) end
  pcall(function() if out:exists() then out:delete() end end)
  local Files = J('java.nio.file.Files')
  local copied = false
  if Files ~= nil then
    local input = nil
    pcall(function() input = zf:getInputStream(entry) end)
    if input ~= nil then
      pcall(function() Files:copy(input, out:toPath()) end)
      pcall(function() input:close() end)
      local ok, yes = pcall(function() return out:isFile() end)
      copied = ok and yes == true
    end
  end
  if copied then return true end
  local FileOutputStream = J('java.io.FileOutputStream')
  if FileOutputStream == nil then error('нет java.io.FileOutputStream') end
  local tmp = path(target .. '.tmp')
  local stream = FileOutputStream(tmp)
  local input = nil
  pcall(function() input = zf:getInputStream(entry) end)
  local ok, err = pcall(copyStream, input, stream)
  pcall(function() stream:close() end)
  if not ok then error('копирование не вышло: ' .. tostring(err)) end
  local moved = false
  pcall(function() moved = tmp:renameTo(out) end)
  if not moved then error('не удалось сохранить ' .. tostring(target)) end
  return true
end

-- Распаковывает из .ppk библиотеку и служебные модели. Делается один раз.
local function installFrom(ppk)
  local ZipFile = J('java.util.zip.ZipFile')
  if ZipFile == nil then error('нет java.util.zip') end
  pcall(function() path(MODELS):mkdirs() end)
  pcall(function() path(WORK):mkdirs() end)
  pcall(function() path(DEXDIR):mkdirs() end)
  pcall(function() path(CACHE):mkdirs() end)
  local abi = 'armeabi-v7a'
  local Process = J('android.os.Process')
  pcall(function() if Process:is64Bit() then abi = 'arm64-v8a' end end)
  local want = {
    ['tinyasr/lib/' .. abi .. '/libtinyasr_jni.so'] = LIB,
    ['lib/' .. abi .. '/libtinyasr_jni.so'] = LIB,
  }
  for i = 1, #SHARED do
    want['tinyasr/' .. SHARED[i] .. '.gz'] = MODELS .. '/' .. SHARED[i] .. '.gz'
    want['models/' .. SHARED[i] .. '.gz'] = MODELS .. '/' .. SHARED[i] .. '.gz'
    want[SHARED[i] .. '.gz'] = MODELS .. '/' .. SHARED[i] .. '.gz'
  end
  local p = pkg()
  want['tinyasr/models/' .. p.id .. '.tzf.gz'] = pkgGz(p)
  want['models/' .. p.id .. '.tzf.gz'] = pkgGz(p)
  local zf = ZipFile(path(ppk))
  local got = 0
  local seen = {}
  local names = {}
  for name in pairs(want) do names[#names + 1] = name end
  for i = 1, #names do
    local name = names[i]
    local target = want[name]
    if not seen[target] and not hasFile(target) then
      local entry = nil
      pcall(function() entry = zf:getEntry(name) end)
      if entry ~= nil then
        extract(zf, entry, target)
        seen[target] = true
        got = got + 1
        log('распаковано ' .. name)
      end
    end
  end
  pcall(function() zf:close() end)
  -- Android не грузит записываемый dex и библиотеку.
  pcall(function() path(LIB):setReadOnly() end)
  if got == 0 then error('в пакете нет нужных файлов') end
  return true
end

-- Укладывает мост из текста скрипта в файл.
local function writeDex()
  if DEX64 == nil then error('в файле скрипта нет моста') end
  local Base64 = J('android.util.Base64')
  if Base64 == nil then error('нет android.util.Base64') end
  local bytes = Base64:decode(DEX64, 0)
  local FileOutputStream = J('java.io.FileOutputStream')
  local f = path(JAR)
  pcall(function() if f:exists() then f:delete() end end)
  local out = FileOutputStream(f)
  out:write(bytes)
  out:close()
  pcall(function() path(JAR):setReadOnly() end)
  if not hasFile(JAR, 1000) then error('мост не записался') end
  log('мост уложен: ' .. JAR)
end

local function copyFile(from, to)
  local FIS, FOS = J('java.io.FileInputStream'), J('java.io.FileOutputStream')
  if FIS == nil or FOS == nil then return false end
  local inp, outp = FIS(path(from)), FOS(path(to))
  local ok, err = pcall(copyStream, inp, outp)
  pcall(function() outp:close() end)
  if not ok then error('копирование не вышло: ' .. tostring(err)) end
  pcall(function() path(to):setReadOnly() end)
  return true
end

-- Каждому загрузчику — своя копия библиотеки: Android не даёт открыть одну
-- и ту же дважды, а загрузчик остаётся в процессе после выгрузки скрипта.
local function tidyCopies()
  local dir = path(DIR)
  if dir == nil then return end
  local names = nil
  pcall(function() names = dir:list() end)
  if names == nil then return end
  local copies = {}
  for i = 1, #names do
    local n = tostring(names[i])
    local stamp = n:match('^libtinyasr2_(%d+)%.so$')
    if stamp then copies[#copies + 1] = { name = n, stamp = tonumber(stamp) } end
  end
  table.sort(copies, function(a, b) return a.stamp > b.stamp end)
  for i = 3, #copies do
    pcall(function() path(DIR .. '/' .. copies[i].name):delete() end)
  end
end

-- ============================================================ мост движка

local bridgeCached = nil

local function props()
  if System == nil then return nil end
  local ok, p = pcall(function() return System:getProperties() end)
  return ok and p or nil
end

local function getBridge()
  if bridgeCached ~= nil then return bridgeCached end
  local p = props()
  if p ~= nil then
    local cached = nil
    pcall(function() cached = p:get(CACHE_KEY) end)
    if cached ~= nil then
      bridgeCached = cached
      return cached
    end
  end
  local ok, err = pcall(function()
    local DexCL = J('dalvik.system.DexClassLoader')
    local svc = context()
    if DexCL == nil or svc == nil then error('нет DexClassLoader или контекста') end
    local own = DIR .. '/libtinyasr2_' .. tostring(nowMs()) .. '.so'
    local copied = false
    pcall(function() copied = copyFile(LIB, own) end)
    if not copied then own = LIB end
    local loader = DexCL(JAR, DEXDIR, DIR, svc:getClassLoader())
    local b = loader:loadClass(BRIDGE_CLASS):newInstance()
    b:configure(own)
    bridgeCached = b
    local pp = props()
    if pp ~= nil then pcall(function() pp:put(CACHE_KEY, b) end) end
    pcall(tidyCopies)
  end)
  if not ok then
    log('загрузка моста не удалась: ' .. tostring(err))
    return nil, tostring(err)
  end
  return bridgeCached
end

-- Готовит всё, что нужно для записи: файлы, мост, пакет языка.
local function prepare()
  if java == nil or File == nil then return false, 'скрипту нужно разрешение Java' end
  if not hasFile(JAR) and DEX64 ~= nil then
    local ok, err = pcall(writeDex)
    if not ok then return false, err end
  end
  if not hasFile(LIB, 500000) or not hasFile(MODELS .. '/tinylid.bin.gz') then
    local ppk = findPackage()
    if ppk == nil then
      return false, 'нет пакета TinyASR: положи .ppk в Загрузки'
    end
    local ok, err = pcall(installFrom, ppk)
    if not ok then return false, err end
  end
  if not hasFile(JAR) then return false, 'не удалось уложить мост' end
  if not hasFile(LIB, 500000) then return false, 'не удалось достать библиотеку движка' end
  local p = pkg()
  if not pkgReady(p) then
    return false, 'пакет «' .. p.title .. '» не скачан: открой настройки и скачай его'
  end
  return true
end

-- ============================================================ поле и вставка

local function looksField(n)
  if n == nil then return false end
  if n.editable == true then return true end
  local c = lowerRu(n.className)
  return c:find('edittext', 1, true) ~= nil or c:find('textfield', 1, true) ~= nil or
    c:find('input', 1, true) ~= nil
end

local function fieldFromWindows()
  local ok, wins = pcall(sf.screen.windows)
  if not ok or type(wins) ~= 'table' then return nil end
  for i = 1, #wins do
    local w = wins[i]
    if w and w.root then
      local found = nil
      pcall(function() found = w.root:find({ editable = true }) end)
      if looksField(found) then return found end
    end
  end
  return nil
end

-- Пишем только туда, куда действительно печатает клавиатура, или на чём стоит
-- курсор читалки: поиск «любого редактируемого узла» ловит поле с чужого экрана.
local function findField()
  local n = nil
  pcall(function() n = sf.screen.inputFocused() end)
  if looksField(n) then return n, 'фокус ввода' end
  local a = nil
  pcall(function() a = sf.screen.focused() end)
  if looksField(a) then return a, 'фокус читалки' end
  return nil
end

local function focusCandidate()
  local found = nil
  pcall(function() found = sf.screen.find({ editable = true, visible = true }) end)
  if not looksField(found) then found = fieldFromWindows() end
  if found == nil then return nil end
  local b = found.bounds
  if b == nil or (b.right - b.left) < 60 or (b.bottom - b.top) < 20 then return nil end
  pcall(function() found:perform('focusInput') end)
  for _ = 1, 6 do
    local now = nil
    pcall(function() now = sf.screen.inputFocused() end)
    if looksField(now) then return now end
    pcall(sf.sleep, 80)
  end
  return nil
end

-- Разрезает строку по позиции курсора: позиции Android считает в символах.
local function splitAt(s, chars)
  if chars <= 0 then return '', s end
  local idx = nil
  pcall(function() idx = utf8.offset(s, chars + 1) end)
  if idx == nil then return s, '' end
  return s:sub(1, idx - 1), s:sub(idx)
end

local function hintSet()
  local raw = tostring(setting('hints', 'Сообщение|Комментарий') or '')
  local out = {}
  for part in raw:gmatch('[^|]+') do
    local v = trim(part)
    if v ~= '' then out[#out + 1] = v end
  end
  return out
end

local function decodeSymbols(s)
  s = tostring(s or '')
  s = s:gsub('\\n', '\n'):gsub('\\t', '\t'):gsub('\\r', '')
  return s
end

local function endSuffix()
  return decodeSymbols(setting('endSymbols', ' '))
end

local PUNCT = { '%.', ',', '!', '%?', ';', ':', '«', '»', '"', '–', '—', '…', '·' }

local function stripPunctuation(s)
  for i = 1, #PUNCT do
    s = s:gsub(PUNCT[i], ' ')
  end
  s = s:gsub('%s+', ' ')
  return trim(s)
end

-- Вставляет текст по курсору; поле с подписью считается пустым.
local function writeField(node, text)
  if node == nil then return false end
  local current = ''
  pcall(function() current = tostring(node.text or '') end)
  local hint = ''
  pcall(function() hint = tostring(node.hint or '') end)
  local empty = trim(current) == ''
  if not empty and setting('hintDetect', true) then
    if hint ~= '' and trim(current) == trim(hint) then empty = true end
    if not empty then
      local list = hintSet()
      for i = 1, #list do
        if trim(current) == list[i] then empty = true break end
      end
    end
  end
  local joined, caret
  if empty then
    joined = text
    caret = utf8.len(text) or #text
  else
    local start = -1
    pcall(function() start = tonumber(node.selectionStart) or -1 end)
    if start < 0 then start = utf8.len(current) or #current end
    local before, after = splitAt(current, start)
    joined = before .. text .. after
    caret = utf8.len(before) or 0
  end
  local ok = false
  pcall(function() ok = node:setText(joined) == true end)
  if not ok then
    local typed = false
    pcall(function() typed = sf.keys.type(text) == true end)
    return typed
  end
  pcall(function() node:setSelection(caret, caret) end)
  return true, joined
end

local SEND_WORDS = { 'Отправить', 'Send', 'Go', 'Enter', 'Send message', 'Отправить сообщение' }

local function autoSend()
  sf.setTimeout(function()
    for i = 1, #SEND_WORDS do
      local b = nil
      pcall(function() b = sf.screen.find({ text = SEND_WORDS[i], kind = 'clickable' }) end)
      if b == nil then
        pcall(function() b = sf.screen.find({ contains = SEND_WORDS[i], role = 'button' }) end)
      end
      if b ~= nil then
        local ok = false
        pcall(function() ok = b:click() == true end)
        if ok then return end
      end
    end
    pcall(function() sf.keys.press('enter') end)
  end, 500)
end

-- ============================================================ отзыв

local function click(on)
  if not setting('clicks', true) then return end
  local vol = tonumber(setting('clickVolume', 80)) or 80
  if vol <= 0 then return end
  pcall(sf.playTone, on and 1200 or 700, 60, { volume = vol / 100 })
end

local function realVibrate(ms)
  local svc = context()
  if svc == nil then return false end
  local done = false
  pcall(function()
    local vib = svc:getSystemService('vibrator')
    if vib == nil then return end
    local Build = J('android.os.Build')
    local sdk = 0
    pcall(function() sdk = tonumber(Build.VERSION.SDK_INT) or 0 end)
    if sdk >= 26 then
      local VE = J('android.os.VibrationEffect')
      vib:vibrate(VE:createOneShot(ms, VE.DEFAULT_AMPLITUDE))
    else
      vib:vibrate(ms)
    end
    done = true
  end)
  return done
end

local function buzz(kind)
  if not setting('vib', true) then return end
  local ms = tonumber(setting('vibMs', 80)) or 80
  if kind == 'error' then ms = ms * 3 end
  if realVibrate(ms) then return end
  pcall(sf.vibrate, ms)
end

-- ============================================================ ход записи

local st = {
  busy = false, rec = false, node = nil, timer = nil, events = {}, dl = false,
  dlUrl = 1, dlPkg = nil, retried = false, unloadToken = 0, form = nil,
}
local openSettings = nil
local refreshForm = nil
local retryStart = nil

local proxy = nil
local function callback()
  if proxy ~= nil then return proxy end
  if java == nil then return nil end
  local ok, p = pcall(java.proxy, 'java.util.function.Consumer', {
    accept = function(self, s)
      st.events[#st.events + 1] = tostring(s)
    end,
  })
  if not ok then return nil end
  proxy = p
  return p
end

local function stopPump()
  if st.timer ~= nil then
    pcall(sf.clearTimer, st.timer)
    st.timer = nil
  end
end

local function finish()
  st.busy = false
  st.rec = false
  stopPump()
end

local function scheduleUnload()
  st.unloadToken = st.unloadToken + 1
  local token = st.unloadToken
  local delay = tonumber(setting('unload', 1800000)) or 1800000
  if delay < 0 then return end
  sf.setTimeout(function()
    if st.unloadToken ~= token or st.busy then return end
    local b = bridgeCached
    if b ~= nil then pcall(function() b:releaseEngine() end) end
  end, delay == 0 and 200 or delay)
end

-- Голосовые команды вместо текста.
local function voiceCommand(text)
  local norm = lowerRu(trim(text))
  norm = norm:gsub('[%.%,%!%?…;:%s]+$', '')
  if norm == 'отмена' then return 'undo' end
  if norm == 'настройки' then return 'settings' end
  if norm == 'очистить' or norm == 'очисти' or norm == 'очистить поле' then return 'clear' end
  if norm == 'режим' then return 'mode' end
  return nil
end

local function readField(node)
  local s = ''
  pcall(function() s = tostring(node.text or '') end)
  return s
end

local function undoLast()
  local node = st.node or findField()
  if not looksField(node) then
    say('поле не найдено', true)
    return
  end
  local current = trim(readField(node))
  local stripped = current:gsub('[%.%!%?…]%s*$', '')
  local cutAt = nil
  for i = #stripped, 1, -1 do
    local c = stripped:sub(i, i)
    if c == '.' or c == '!' or c == '?' or c == '…' or c == '\n' then
      cutAt = i
      break
    end
  end
  local newText = cutAt and stripped:sub(1, cutAt) or ''
  local ok = false
  pcall(function() ok = node:setText(newText) == true end)
  if not ok then
    say('поле не послушалось', true)
    return
  end
  say(newText == '' and 'поле очищено' or newText, true)
end

local function clearField()
  local node = st.node or findField()
  if not looksField(node) then
    say('поле не найдено', true)
    return
  end
  local ok = false
  pcall(function() ok = node:setText('') == true end)
  say(ok and 'поле очищено' or 'поле не послушалось', true)
end

local function speakInserted(text)
  local mode = tonumber(setting('echo', 3)) or 3
  if mode == 1 then return end
  if mode == 3 then
    sf.setTimeout(function() say(text, true) end, 100)
    return
  end
  say(text, true)
end

local function handleResult(raw)
  local t = trim(raw)
  if t == '' then
    say('не расслышал', true)
    return
  end
  pcall(sf.storage.set, 'last', t)
  pcall(sf.storage.set, 'lastAt', os.date('%d.%m %H:%M'))
  local cmd = voiceCommand(t)
  if cmd == 'undo' then
    buzz('stop')
    undoLast()
    return
  elseif cmd == 'clear' then
    buzz('stop')
    clearField()
    return
  elseif cmd == 'settings' then
    buzz('stop')
    if openSettings ~= nil then openSettings() end
    return
  elseif cmd == 'mode' then
    local next = setting('mode', 1) == 1 and 2 or 1
    pcall(sf.settings.set, 'mode', next)
    buzz('stop')
    say(next == 1 and 'режим: пауза кончает запись' or 'режим: конец по повторному жесту', true)
    return
  end
  local text = t
  if setting('plain', false) then text = stripPunctuation(text) end
  text = text .. endSuffix()
  buzz('stop')
  if setting('sounds', false) then pcall(sf.playSound, 'end') end
  local node = st.node
  local fresh = nil
  if node ~= nil then pcall(function() fresh = node:refresh() end) end
  if not looksField(fresh) then fresh = findField() end
  local put = false
  if fresh ~= nil then
    pcall(sf.feedback.mute, { speech = true, sounds = true }, 500)
    put = (writeField(fresh, text))
    pcall(sf.feedback.unmute)
  end
  if not put then
    pcall(sf.clipboard.set, t)
    say('поле недоступно, текст в буфере', true)
    say(t, true)
    return
  end
  if setting('autoSend', false) then autoSend() end
  speakInserted(t)
end

local function optsJson()
  local p = pkg()
  local lang = tostring(setting('language', 'auto'))
  if lang == 'auto' then lang = '' end
  return json.encode({
    model = pkgTzf(p),
    runtime = WORK,
    resources = MODELS,
    cache = CACHE,
    languages = table.concat(p.langs, ','),
    language = lang,
    pause = tonumber(setting('pause', 1500)) or 1500,
    noise = tonumber(setting('noise', 5)) or 5,
    mode = tonumber(setting('mode', 1)) or 1,
    maxSec = 180,
    segSec = 25,
  })
end

local function pump()
  if #st.events == 0 then return end
  local events = st.events
  st.events = {}
  for i = 1, #events do
    local obj = nil
    pcall(function() obj = json.decode(events[i]) end)
    local what = obj and tostring(obj.event or '') or ''
    local text = obj and tostring(obj.text or '') or ''
    if what == 'loading' then
      if not setting('clicks', true) then say('готовлю движок') end
    elseif what == 'recording' then
      st.rec = true
      click(true)
      buzz('start')
    elseif what == 'stopped' then
      st.rec = false
      click(false)
    elseif what == 'notice' then
      say(text, true)
    elseif what == 'partial' then
      log('кусок: ' .. trim(text):sub(1, 160))
    elseif what == 'log' then
      log(text)
    elseif what == 'progress' then
      local p = st.dlPkg
      local total = p and math.floor((p.bytes or 0) / 1048576) or 0
      if text == 'распаковка' then
        say('распаковываю')
      else
        say('скачано ' .. text .. ' из ' .. total .. ' мегабайт')
      end
    elseif what == 'installed' then
      st.dl = false
      st.dlPkg = nil
      st.dlPending = nil
      applyPackageOptions()
      applyLanguageOptions(pkg())
      if refreshForm ~= nil then pcall(refreshForm) end
      say('пакет установлен, можно диктовать', true)
      log('пакет установлен: ' .. text)
    elseif what == 'error' then
      if st.dl then
        -- Второй сервер, как в исходном плагине.
        if st.dlUrl < 2 and st.dlPending then
          st.dlUrl = st.dlUrl + 1
          log('загрузка с первого сервера не вышла, пробую второй: ' .. trim(text))
          st.dlPending()
          return
        end
        st.dl = false
        st.dlPkg = nil
        st.dlPending = nil
        say('загрузка не вышла: ' .. trim(text), true)
        return
      end
      log('ошибка диктовки: ' .. trim(text))
      local pinned = text:find('already opened by ClassLoader', 1, true) ~= nil
        or text:find('перезапусти', 1, true) ~= nil
      finish()
      buzz('error')
      if pinned then
        bridgeCached = nil
        local pp = props()
        if pp ~= nil then pcall(function() pp:remove(CACHE_KEY) end) end
        if setting('reboot', true) and (not st.retried) and retryStart ~= nil then
          st.retried = true
          log('повтор с новой копией библиотеки')
          retryStart()
          return
        end
        say('движок занят, перезапусти SandFly', true)
      else
        say('ошибка: ' .. trim(text), true)
      end
    elseif what == 'result' then
      log('распознано: ' .. trim(text):sub(1, 200))
      finish()
      scheduleUnload()
      handleResult(text)
    elseif what == 'empty' then
      finish()
      scheduleUnload()
      say('пусто, слово не дошло', true)
    end
  end
end

local function startDictation()
  st.retried = st.retry and st.retried or false
  st.retry = false
  local ok, why = prepare()
  if not ok then
    log('не готово: ' .. tostring(why))
    say(tostring(why), true)
    buzz('error')
    if openSettings ~= nil then openSettings() end
    return
  end
  local b, err = getBridge()
  if b == nil then
    say('движок не загрузился: ' .. shortErr(err), true)
    return
  end
  local node, how = findField()
  if node == nil then
    node = focusCandidate()
    if node ~= nil then how = 'сели в поле сами' end
  end
  if node == nil then
    say('поля для письма нет, открываю настройки')
    if openSettings ~= nil then openSettings() end
    return
  end
  local cb = callback()
  if cb == nil then
    say('не удалось подготовить приём результата', true)
    return
  end
  st.node = node
  st.events = {}
  st.busy = true
  st.rec = false
  st.unloadToken = st.unloadToken + 1
  local started = false
  local called = pcall(function()
    started = b:start(context(), optsJson(), cb) == true
  end)
  if not called or not started then
    finish()
    if not called then log('старт не удался') end
    say(started and 'запись не началась' or 'запись не началась', true)
    return
  end
  stopPump()
  st.timer = sf.setInterval(pump, 100)
  if not setting('clicks', true) then say('говорите') end
  log('диктовка началась: поле ' .. tostring(how) .. ', пакет ' .. pkg().id ..
    ', режим ' .. tostring(setting('mode', 1)) .. ', пауза ' .. tostring(setting('pause', 1500)))
end

retryStart = function()
  st.retry = true
  startDictation()
end

local function stopDictation()
  local b = bridgeCached
  if b == nil then return end
  pcall(function() b:stop() end)
  log('досрочная остановка записи')
end

-- ============================================================ загрузка пакета

local function downloadUrl(p, which)
  local first = setting('server', 'hf')
  if first ~= 'mirror' then first = 'hf' end
  local other = first == 'hf' and 'mirror' or 'hf'
  local order = { first, other }
  local pick = order[which or st.dlUrl or 1]
  return (HOSTS[pick] or HOSTS.hf) .. '/TelegramMessenger/TinyASR/resolve/' .. REVISION ..
    '/models/' .. p.id .. '.tzf.gz'
end

local function startDownload(p)
  if st.busy then
    say('сейчас идёт диктовка, подожди', true)
    return
  end
  if st.dl then
    local b = bridgeCached
    if b ~= nil then pcall(function() b:cancelDownload() end) end
    st.dl = false
    st.dlPkg = nil
    st.dlPending = nil
    say('загрузка отменена', true)
    return
  end
  local ok = prepare()
  if not ok then return end
  local b = getBridge()
  if b == nil then
    say('движок не загрузился', true)
    return
  end
  if pkgReady(p) then
    setPackage(p)
    applyLanguageOptions(p)
    say('этот пакет уже скачан', true)
    return
  end
  st.dl = true
  st.dlPkg = p
  st.dlUrl = 1
  local function go()
    local started = false
    pcall(function()
      started = b:download(downloadUrl(p), pkgGz(p), pkgTzf(p), p.bytes, p.sha256, callback()) == true
    end)
    if not started then
      st.dl = false
      st.dlPkg = nil
      say('загрузка не началась', true)
      return
    end
    stopPump()
    st.timer = sf.setInterval(pump, 200)
    say('качаю пакет ' .. p.title .. ', около ' .. mb(p.bytes))
  end
  st.dlPending = go
  go()
end

local function deletePackage(p)
  if st.busy or st.dl then
    say('сейчас нельзя: идёт запись или загрузка', true)
    return
  end
  local b = bridgeCached
  if b ~= nil then pcall(function() b:releaseEngine() end) end
  local removed = false
  local f = path(pkgTzf(p))
  if f ~= nil then pcall(function() removed = f:delete() end) end
  local g = path(pkgGz(p))
  if g ~= nil then pcall(function() g:delete() end) end
  applyPackageOptions()
  say(removed and 'пакет удалён' or 'этого пакета тут нет', true)
end

-- ============================================================ проверка

local function checkInstall(quiet)
  if java == nil then
    say('скрипту нужно разрешение Java', true)
    return
  end
  local f = path(DIR)
  local free = 0
  pcall(function() free = f:getUsableSpace() end)
  local ok, why = prepare()
  if not ok then
    if not quiet then say(why, true) end
    log('проверка: ' .. tostring(why))
    return
  end
  local b, err = getBridge()
  if b == nil then
    say('мост не загрузился: ' .. shortErr(err), true)
    return
  end
  local problem = nil
  pcall(function() problem = tostring(b:check(pkgTzf(pkg()), MODELS, WORK)) end)
  if problem ~= nil and problem ~= '' then
    say(problem, true)
    return
  end
  if not quiet then
    say('диктовка готова: пакет ' .. pkg().title .. ', свободно ' .. mb(free), true)
  end
end

-- ============================================================ окно настроек

local HELP = {
  'Офлайн-диктовка TinyASR для SandFly.',
  'Жест или команда «Диктовать» начинает запись. Говори; в автоматическом режиме пауза кончает запись, и фраза встаёт в поле по курсору.',
  'Повторный жест во время записи кончает её сразу, без ожидания паузы.',
  'Жест вне поля ввода открывает эти настройки.',
  'Пакет языков — около 30-40 МБ, качается один раз. Дальше диктовка работает без интернета.',
  'Голосовые команды: «отмена» убирает последнее предложение, «очистить» чистит поле, «настройки» открывает настройки, «режим» переключает способ заканчивать запись.',
  'Символы после фразы подставляются в конец каждой фразы: пробел разделяет фразы, \\n переносит строку, что в многих чатах означает отправку.',
  'Подписи пустого поля нужны, чтобы фраза заменяла «Сообщение», а не ставилась после неё.',
  'Если модель долго не нужна, она выгружается из памяти; когда нужна скорость, поставь «не выгружать».',
  'Мост к движку и библиотека лежат в служебной папке SandFly. Если их удалить, скрипт снова достанет их из пакета .ppk.',
}

local function showLast()
  local text = nil
  pcall(function() text = sf.storage.get('last', '') end)
  if text == nil or trim(text) == '' then
    say('распознанного текста ещё не было', true)
    return
  end
  local ok = pcall(sf.ui.text, 'Последний распознанный текст', trim(text))
  if not ok then say(trim(text), true) end
end

local function showHelp()
  local opened = false
  pcall(function()
    sf.ui.window({
      title = 'Справка',
      items = {
        { type = 'items', id = 'lines', items = HELP,
          onSelect = function(line) say(tostring(line), true) end },
      },
    })
    opened = true
  end)
  if not opened then say(table.concat(HELP, ' '), true) end
end

local function choosePackage()
  local items = {}
  for i = 1, #CATALOG do
    items[#items + 1] = { value = CATALOG[i].id, label = pkgLabel(CATALOG[i]) }
  end
  local chosen = nil
  pcall(function() chosen = sf.ui.choose('Пакет языков', items, { selected = pkg().id }) end)
  if chosen == nil then return end
  local p = pkgById(chosen)
  if p == nil then return end
  if pkgReady(p) then
    setPackage(p)
    applyLanguageOptions(p)
    say('пакет: ' .. p.title, true)
  else
    startDownload(p)
  end
end

-- Длинные списки вынесены в отдельные окна выбора: у списка больше десяти пунктов
-- есть поле поиска, а главное окно остаётся коротким и проходится за несколько
-- нажатий.
local function settingDef(key)
  for i = 1, #manifest.settings do
    if manifest.settings[i].key == key then return manifest.settings[i] end
  end
  return nil
end

local function optionLabel(def, value)
  for i = 1, #(def.options or {}) do
    local o = def.options[i]
    if type(o) == 'table' then
      if o.value == value then return tostring(o.label) end
    elseif o == value then
      return tostring(o)
    end
  end
  return tostring(value)
end

local function languageLabel()
  local v = tostring(setting('language', 'auto'))
  if v == 'auto' then return 'определять автоматически' end
  local p = pkg()
  for i = 1, #p.langs do
    if p.langs[i] == v then return p.names[i] end
  end
  return v
end

local function rowLabel(key)
  if key == 'package' then
    local p = pkg()
    return 'Пакет языков: ' .. p.title .. (pkgReady(p) and ' — скачан' or ' — не скачан')
  end
  if key == 'language' then
    return 'Язык распознавания: ' .. languageLabel()
  end
  local def = settingDef(key)
  if def == nil then return key end
  return def.title .. ': ' .. optionLabel(def, setting(key, def.default))
end

local function currentValue(key)
  if key == 'package' then return pkg().id end
  local def = settingDef(key)
  if def ~= nil then return setting(key, def.default) end
  return setting(key, 'auto')
end

local function optionsOf(key)
  if key == 'package' then
    local out = {}
    for i = 1, #CATALOG do
      out[#out + 1] = { value = CATALOG[i].id, label = pkgLabel(CATALOG[i]) }
    end
    return out
  end
  if key == 'language' then return languageItems(pkg()) end
  local def = settingDef(key)
  return (def and def.options) or {}
end

-- Открывает окно выбора по образцу настройки и пишет выбранный ответ.
local function pickRow(form, id, key)
  local def = settingDef(key)
  local title = (def and def.title) or (key == 'language' and 'Язык распознавания') or key
  local chosen = nil
  pcall(function()
    chosen = sf.ui.choose(title, optionsOf(key), { selected = currentValue(key) })
  end)
  if chosen == nil then return nil end
  if key == 'package' then
    local p = pkgById(tostring(chosen))
    if p == nil then return nil end
    setPackage(p)
    applyLanguageOptions(p)
    if not pkgReady(p) then startDownload(p) end
    if refreshForm ~= nil then pcall(refreshForm) end
    return p
  end
  pcall(sf.settings.set, key, chosen)
  if form ~= nil and id ~= nil then
    pcall(function() form:set(id, { label = rowLabel(key) }) end)
  end
  return chosen
end

local function confirmDeletePackage()
  local p = pkg()
  if not pkgReady(p) then
    say('этого пакета тут нет', true)
    return
  end
  local yes = nil
  pcall(function()
    yes = sf.ui.confirm('Удалить пакет ' .. p.title .. '? Придётся качать заново, около ' ..
      mb(p.bytes), { ok = 'Удалить', cancel = 'Оставить' })
  end)
  if yes == true then deletePackage(p) end
end

local function openPackages()
  pcall(function()
    sf.ui.window({
      title = 'Пакеты языков',
      items = {
        { type = 'label', id = 'now', label = rowLabel('package'), selectable = true },
        { type = 'button', id = 'choose', label = 'Выбрать пакет из ' .. #CATALOG,
          onClick = function(form) pickRow(form, 'now', 'package') end },
        { type = 'button', id = 'language', label = rowLabel('language'),
          onClick = function(form) pickRow(form, 'language', 'language') end },
        { type = 'button', id = 'download', label = 'Скачать выбранный пакет',
          onClick = function() startDownload(pkg()) end },
        { type = 'button', id = 'delete', label = 'Удалить выбранный пакет',
          onClick = function() confirmDeletePackage() end },
      },
    })
  end)
end

local ROW_KEYS = {
  'package', 'language', 'mode', 'pause', 'echo', 'vibMs', 'noise', 'unload', 'server',
}

openSettings = function()
  local items = {}
  local function heading(text)
    items[#items + 1] = { type = 'heading', label = text }
  end
  local function button(id, label, fn)
    items[#items + 1] = { type = 'button', id = id, label = label, onClick = fn }
  end
  local function toggle(key)
    local def = settingDef(key)
    items[#items + 1] = {
      type = 'switch', id = key, label = def.title, value = setting(key, def.default),
      onChange = function(v) pcall(sf.settings.set, key, v) end,
    }
  end
  local function field(key, hint)
    local def = settingDef(key)
    items[#items + 1] = {
      type = 'edit', id = key, label = def.title, hint = hint,
      value = tostring(setting(key, def.default)),
      onChange = function(v) pcall(sf.settings.set, key, v) end,
    }
  end

  heading('Язык и пакеты')
  button('package', rowLabel('package'), function(form) pickRow(form, 'package', 'package') end)
  button('language', rowLabel('language'), function(form) pickRow(form, 'language', 'language') end)
  button('packages', 'Все ' .. #CATALOG .. ' пакетов: скачать или удалить',
    function() openPackages() end)
  heading('Как кончать запись')
  button('mode', rowLabel('mode'), function(form) pickRow(form, 'mode', 'mode') end)
  button('pause', rowLabel('pause'), function(form) pickRow(form, 'pause', 'pause') end)
  toggle('plain')
  heading('Вставка в поле')
  field('endSymbols', 'пробел, точка, \\n для переноса строки')
  toggle('autoSend')
  toggle('hintDetect')
  field('hints', 'подписи через |')
  heading('Звук и вибрация')
  toggle('clicks')
  toggle('sounds')
  button('echo', rowLabel('echo'), function(form) pickRow(form, 'echo', 'echo') end)
  toggle('vib')
  button('vibMs', rowLabel('vibMs'), function(form) pickRow(form, 'vibMs', 'vibMs') end)
  heading('Шум, память и сеть')
  button('noise', rowLabel('noise'), function(form) pickRow(form, 'noise', 'noise') end)
  button('unload', rowLabel('unload'), function(form) pickRow(form, 'unload', 'unload') end)
  toggle('reboot')
  button('server', rowLabel('server'), function(form) pickRow(form, 'server', 'server') end)
  heading('Проверка')
  button('checkwin', 'Проверить установку', function() checkInstall() end)
  button('last', 'Последний распознанный текст', function() showLast() end)
  button('help', 'Справка', function() showHelp() end)

  local form = nil
  pcall(function() form = sf.ui.window({ title = 'Настройки диктовки', items = items }) end)
  if form == nil then
    say('окно не открылось, настройки есть на странице скрипта', true)
    return
  end
  st.form = form
end

-- Обновляет подписи строк, если окно настроек открыто.
refreshForm = function()
  local form = st.form
  if form == nil or form.closed then return end
  for i = 1, #ROW_KEYS do
    local key = ROW_KEYS[i]
    pcall(function() form:set(key, { label = rowLabel(key) }) end)
  end
end

-- ============================================================ команды и хуки

sf.onCommand('voice', function()
  local ok, err = pcall(function()
    if st.dl then
      say('идёт загрузка пакета, повторяю жест, чтобы отменить', true)
      startDownload(st.dlPkg or pkg())
      return
    end
    if st.busy then
      if st.rec then
        stopDictation()
      else
        say('предыдущая фраза ещё разбирается')
      end
      return
    end
    startDictation()
  end)
  if not ok then
    finish()
    log('сбой диктовки: ' .. tostring(err))
    say('сбой диктовки', true)
  end
end)

sf.onCommand('settings', function()
  if openSettings ~= nil then openSettings() end
end)

sf.onCommand('package', function()
  choosePackage()
end)

sf.onCommand('last', function()
  local text = nil
  pcall(function() text = sf.storage.get('last', '') end)
  if text == nil or trim(text) == '' then
    say('распознанного текста ещё не было', true)
    return
  end
  say(trim(text), true)
end)

sf.onButton(function(key)
  local k = tostring(key)
  if k == 'check' then
    checkInstall()
  elseif k == 'wipe' then
    for i = 1, #manifest.settings do
      local s = manifest.settings[i]
      if s.type ~= 'button' then pcall(sf.settings.set, s.key, s.default) end
    end
    pcall(sf.storage.set, 'package', 'en-ru-uk')
    applyPackageOptions()
    applyLanguageOptions(pkg())
    say('настройки сброшены', true)
  end
end)

-- Смена пакета на странице скрипта: подстраиваем список языков.
sf.onSettingChange(function(key, value)
  if key == 'package' then
    local p = pkgById(tostring(value))
    if p ~= nil then applyLanguageOptions(p) end
  end
end)

-- Пункт «Диктовать» в меню действий поля: жест можно не назначать.
sf.onActions(function(item)
  if not looksField(item) then return nil end
  return {
    { title = 'Диктовать', first = true, run = function()
        st.node = item
        if st.busy then stopDictation() else startDictation() end
      end },
  }
end)

-- При смене приложения запись не должна оставаться открытой.
sf.onAppLeave(function()
  if st.rec then pcall(stopDictation) end
  if not st.busy then finish() end
end)

applyPackageOptions()
applyLanguageOptions(pkg())
log('Диктовка TinyASR 2 загружена')

-- Для офлайн-проверок на компьютере (test-tinyasr.lua задаёт SF_TEST).
if SF_TEST then
  EXPORT = {
    manifest = manifest, CATALOG = CATALOG, DEX64 = DEX64, trim = trim, lowerRu = lowerRu,
    looksField = looksField, splitAt = splitAt, hintSet = hintSet,
    decodeSymbols = decodeSymbols, stripPunctuation = stripPunctuation,
    writeField = writeField, handleResult = handleResult, pump = pump, st = st,
    voiceCommand = voiceCommand, optsJson = optsJson, pkg = pkg, pkgLabel = pkgLabel,
    pkgReady = pkgReady, engineReady = engineReady, HELP = HELP,
    languageItems = languageItems, prepare = prepare, startDownload = startDownload,
    checkInstall = checkInstall, DIR = DIR, MODELS = MODELS, WORK = WORK,
    JAR = JAR, LIB = LIB,
    openSettings = function() if openSettings then return openSettings() end end,
  }
end
