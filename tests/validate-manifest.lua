-- Проверка манифестов скриптов правилам парсера SandFly (ManifestParser, NodeQuery).
-- Запуск: lua55 validate-manifest.lua   (из папки drafts)
-- Ловит то, на чём телефон отвечает «Не удалось импортировать»: неизвестные поля,
-- path внутри from, field без matches, регулярки, которые парсер не принимает.

local RULE_KEYS = {
  id = true, match = true, window = true, activity = true, label = true, speak = true,
  hide = true, silence = true, role = true, state = true, hint = true, heading = true,
  group = true, readBefore = true, readAfter = true, actions = true, activate = true,
  liftToActivate = true, longPressAfter = true, touchToActivate = true, buttonActions = true,
  skipButtons = true, read = true,
}
local QUERY_KEYS = {
  checkable = true, checked = true, longClickable = true, focusable = true, focused = true,
  selected = true, enabled = true, editable = true, scrollable = true, visible = true,
  heading = true, password = true, id = true, text = true, textContains = true,
  contentDescription = true, hint = true, stateDescription = true, contains = true,
  matches = true, field = true, kind = true, className = true, role = true, clickable = true,
  parentId = true, inside = true, has = true, hasDepth = true,
}
local FIELDS = {
  text = true, contentDescription = true, description = true, hint = true,
  stateDescription = true, state = true, tooltip = true, id = true,
}
local READ_KEYS = { from = true, path = true, before = true, fromAbove = true }
local MANIFEST_KEYS = {
  id = true, name = true, author = true, version = true, description = true, icon = true,
  minApiVersion = true, testedApiVersion = true, apps = true, activity = true, windows = true,
  permissions = true, commands = true, rules = true, navigation = true, settings = true,
  speech = true, actions = true, screens = true, keepRunning = true, onDemand = true,
  keepLoaded = true,
  translations = true, docs = true, changes = true, hidden = true, order = true,
}
local COMMAND_KEYS = {
  id = true, title = true, gesture = true, keys = true, menu = true, control = true,
  settings = true, category = true, icon = true, summary = true,
}

-- имена ролей, которые принимает парсер (ScriptRoles): неверное имя = «Unknown role …»
-- на телефоне, и проверить это можно только здесь
local ROLE_NAMES = {
  action_bar_tab = true, alert_dialog = true, audio_caption = true, button = true,
  check_box = true, checked_text_view = true, date_picker = true, date_picker_dialog = true,
  dialog = true, drawer_layout = true, drop_down_list = true, edit_text = true,
  floating_action_button = true, grid = true, horizontal_scroll_view = true, icon_menu = true,
  image = true, image_button = true, keyboard_key = true, list = true, navigation = true,
  non_modal_alert = true, none = true, number_picker = true, pager = true, progress_bar = true,
  radio_button = true, scroll_view = true, search = true, seek_control = true,
  sliding_drawer = true, snackbar = true, staggered_grid = true, switch = true, tab_bar = true,
  talkback_edit_text_overlay = true, text_entry_key = true, time_picker = true,
  time_picker_dialog = true, toast = true, toggle_button = true, view_group = true,
  voice_dictation_button = true, web_view = true,
}

local errors = {}
local function bad(where, msg) errors[#errors + 1] = where .. ': ' .. msg end

local function checkKeys(t, allowed, where)
  for k in pairs(t) do
    if type(k) == 'string' and not allowed[k] then bad(where, 'неизвестное поле ' .. k) end
  end
end

-- Аналог Macros.repeatsComplexGroup (SandFly, Macros.kt:933): шаблон, где повторяется
-- группа с повторением или альтернативой, парсер отвергает — она может перебираться
-- экспоненциально, а матч не прервать. Повторением считаются * , + и {n,} с n>1;
-- одиночный ? таковым не считается.
local function classEnd(s, i)
  local n = #s
  local j = i + 1
  if s:sub(j, j) == '^' then j = j + 1 end
  if s:sub(j, j) == ']' then j = j + 1 end
  while j <= n do
    local c = s:sub(j, j)
    if c == '\\' then
      j = j + 2
    elseif c == ']' then
      return j + 1
    else
      j = j + 1
    end
  end
  return n + 1
end

local function repeatEnd(s, i)
  local n = #s
  if i > n then return i end
  local c = s:sub(i, i)
  if c == '*' or c == '+' then return i + 1 end
  if c ~= '{' then return i end
  local close = s:find('}', i + 1, true)
  if not close then return i end
  local body = s:sub(i + 1, close - 1)
  local a, b = body:match('^%s*(%d*)%s*,?%s*(%d*)%s*$')
  local lo = tonumber(a or '') or 0
  local hi = (b ~= nil and b ~= '') and (tonumber(b) or 0) or nil
  if hi and hi > 1 then return close + 1 end
  if (not hi or hi == lo) and lo > 1 then return close + 1 end
  return i
end

local function repeatsComplex(p)
  local groups = {}
  local i, n = 1, #p
  local function markComplex()
    if #groups > 0 then groups[#groups] = true end
  end
  while i <= n do
    local c = p:sub(i, i)
    if c == '\\' then
      if p:sub(i + 1, i + 1) == 'Q' then
        local e = p:find('\\E', i + 2, true)
        i = (not e) and (n + 1) or (e + 2)
      else
        i = i + 2
      end
    elseif c == '[' then
      i = classEnd(p, i)
    elseif c == '(' then
      groups[#groups + 1] = false
      i = i + 1
      if p:sub(i, i) == '?' then i = i + 1 end
    elseif c == ')' then
      local complex = table.remove(groups) or false
      i = i + 1
      local repeated = repeatEnd(p, i) > i
      if repeated and complex then return true end
      if complex or repeated then markComplex() end
      i = repeatEnd(p, i)
    elseif c == '|' then
      markComplex()
      i = i + 1
    else
      local e = repeatEnd(p, i)
      if e > i then
        markComplex()
        i = e
      else
        i = i + 1
      end
    end
  end
  return false
end

local function checkQuery(q, where)
  if type(q) ~= 'table' then bad(where, 'запрос должен быть таблицей') return end
  checkKeys(q, QUERY_KEYS, where)
  if q.field and not FIELDS[q.field] then bad(where, 'неизвестное поле field=' .. tostring(q.field)) end
  if q.field and not (q.matches or q.contains) then bad(where, 'field без matches или contains') end
  if q.matches and type(q.matches) ~= 'string' then bad(where, 'matches не строка')
  elseif q.matches and repeatsComplex(q.matches) then
    bad(where, 'matches повторяет группу с повторением или | — парсер такое отвергает: ' .. q.matches)
  end
  if q.role and not ROLE_NAMES[q.role] then bad(where, 'неизвестная роль ' .. tostring(q.role)) end
  if q.inside then checkQuery(q.inside, where .. '/inside') end
  if q.has then checkQuery(q.has, where .. '/has') end
end

local function checkRead(parts, where)
  if type(parts) ~= 'table' then bad(where, 'read не таблица') return end
  for i, part in ipairs(parts) do
    checkKeys(part, READ_KEYS, where .. '/часть ' .. i)
    if part.from then checkQuery(part.from, where .. '/часть ' .. i .. '/from') end
    if part.path and type(part.path) ~= 'table' then bad(where .. '/часть ' .. i, 'path не список номеров') end
    if not (part.from or part.path) then bad(where .. '/часть ' .. i, 'нужен from или path') end
  end
end

local function checkManifest(m, file)
  checkKeys(m, MANIFEST_KEYS, file)
  if not m.id then bad(file, 'нет id') end
  if not m.version then bad(file, 'нет version') end
  -- apps может отсутствовать: скрипт без apps работает во всех приложениях
  -- (docs/scripting.md, «Where a script runs»). Не ошибка, просто помечаем.
  if not m.apps then print('  (нет apps: скрипт для всех приложений — ' .. file .. ')') end
  -- ManifestParser.checkKeepLoaded: keepLoaded разрешён только глобальному скрипту
  -- без onDemand, иначе парсер отвергает манифест на телефоне
  if m.keepLoaded then
    if m.apps or m.onDemand then bad(file, 'keepLoaded нельзя вместе с apps или onDemand') end
    if m.keepLoaded ~= true then bad(file, 'keepLoaded должен быть true или false') end
  end
  for i, r in ipairs(m.rules or {}) do
    local where = file .. '/правило ' .. i .. ' (' .. tostring(r.id or (r.match and r.match.contentDescription) or (r.match and r.match.matches) or '?') .. ')'
    checkKeys(r, RULE_KEYS, where)
    if r.role and not ROLE_NAMES[r.role] then bad(where, 'неизвестная роль ' .. tostring(r.role)) end
    if not (r.id or r.match) then bad(where, 'нужен id или match') end
    if r.match then checkQuery(r.match, where .. '/match') end
    if r.activate then checkQuery(r.activate, where .. '/activate') end
    if r.read then checkRead(r.read, where .. '/read') end
  end
  for i, c in ipairs(m.commands or {}) do
    local where = file .. '/команда ' .. i .. ' (' .. tostring(c.id) .. ')'
    checkKeys(c, COMMAND_KEYS, where)
    if not c.id then bad(where, 'нет id') end
    if not c.title then bad(where, 'нет title') end
  end
  for i, n in ipairs(m.navigation or {}) do
    local where = file .. '/перемотка ' .. i
    checkKeys(n, { title = true, id = true, match = true }, where)
    if n.match then checkQuery(n.match, where .. '/match') end
  end
end

-- мягкий молдинг: всё, что трогает sf, игнорируется
local function stub()
  local t = setmetatable({}, {
    __index = function(_, k) return function() return stub() end end,
    __call = function() return stub() end,
  })
  return t
end
local captured = {}
sf = {
  onFocus = function(fn) captured.focus = fn end,
  onCommand = function() end,
  onClick = function() end,
  onContentChange = function() end,
  onScroll = function() end,
  onSpeech = function() end,
  onAnnouncement = function() end,
  onActions = function() end,
  onCommand = function() end,
  onLongClick = function() end,
  onWindowChange = function() end,
  onAppEnter = function() end,
  onAppLeave = function() end,
  onTextChange = function() end,
  onSelectionChange = function() end,
  onEvent = function() end,
  onButton = function() end,
  onSettingChange = function() end,
  onInputFocus = function() end,
  onNotification = function() end,
  settings = {
    get = function() return nil end, all = function() return {} end,
    set = function() end, setOptions = function() end,
    setTitle = function() end, setSummary = function() end,
  },
  feedback = { mute = function() return { release = function() end } end, unmute = function() end },
  playTone = function() end, playSound = function() end, vibrate = function() end,
  message = function() end, clipboard = { get = function() end, set = function() end },
  manifest = function() return {} end, fetch = function() end, clearTimer = function() end,
  rules = { add = function() end },
  commands = { list = function() return {} end, run = function() end },
  storage = { get = function() end, set = function() end, remove = function() end },
  screen = { find = function() end, findAll = function() return {} end, focused = function() end },
  speak = function() end, setTimeout = function() end, setInterval = function() end,
  sleep = function() end, run = function() end, clock = function() return 0 end,
  log = { debug = function() end, info = function() end, warn = function() end, error = function() end },
  text = { replace = function(t) return t end },
  device = { get = function() end, set = function() end },
  ui = stub(), keys = stub(), system = stub(), speech = stub(), translate = function() end,
}
_G.SF_TEST = true

-- Проверка текста манифеста так, как его читает сам SandFly. ManifestReader.kt берёт
-- первую таблицу после «manifest = {», найденную по токенам, и допускает в ней только
-- строки, числа, true, false и таблицы; код после таблицы он вырезает и исполняет.
-- Реальный Lua такую таблицу собирает без ошибки, а телефон отвечает «Не удалось
-- импортировать», поэтому смотрим исходник, а не результат исполнения.
local function tokens(src)
  local out, n, i = {}, #src, 1
  while i <= n do
    local c = src:sub(i, i)
    if c:find('%s') then
      i = i + 1
    elseif c == '-' and src:sub(i + 1, i + 1) == '-' then
      if src:sub(i + 2, i + 2) == '[' and src:sub(i + 3, i + 3) == '[' then
        local e = src:find(']]', i + 4, true)
        i = (e or (n + 1)) + 2
      else
        local e = src:find('\n', i, true)
        i = e or (n + 1)
      end
    elseif c == '"' or c == "'" then
      local j = i + 1
      while j <= n do
        local d = src:sub(j, j)
        if d == '\\' then
          j = j + 2
        elseif d == c then
          break
        else
          j = j + 1
        end
      end
      out[#out + 1] = { kind = 'str', text = '' }
      i = j + 1
    elseif c == '[' and src:sub(i + 1, i + 1) == '[' then
      local e = src:find(']]', i + 2, true)
      out[#out + 1] = { kind = 'str', text = '' }
      i = (e or (n + 1)) + 2
    elseif c:find('[%a_]') then
      local j = i
      while j <= n and src:sub(j, j):find('[%w_]') do j = j + 1 end
      out[#out + 1] = { kind = 'name', text = src:sub(i, j - 1) }
      i = j
    elseif c:find('%d') then
      local j = i
      while j <= n and src:sub(j, j):find('[%w%.]') do j = j + 1 end
      out[#out + 1] = { kind = 'num', text = src:sub(i, j - 1) }
      i = j
    else
      out[#out + 1] = { kind = 'sym', text = c }
      i = i + 1
    end
  end
  return out
end

local CODE_WORDS = {
  ['function'] = true, ['end'] = true, ['then'] = true, ['else'] = true, ['elseif'] = true,
  ['local'] = true, ['return'] = true, ['if'] = true, ['for'] = true, ['while'] = true,
  ['do'] = true, ['and'] = true, ['or'] = true, ['not'] = true, ['in'] = true,
  ['repeat'] = true, ['until'] = true, ['goto'] = true,
}

local function checkManifestSource(src, file)
  local t = tokens(src)
  local at
  for k = 3, #t do
    if t[k].kind == 'sym' and t[k].text == '{'
      and t[k - 1].kind == 'sym' and t[k - 1].text == '='
      and t[k - 2].kind == 'name' and t[k - 2].text == 'manifest'
      and not (t[k - 3].kind == 'sym' and (t[k - 3].text == '.' or t[k - 3].text == ':')) then
      at = k
      break
    end
  end
  if not at then
    bad(file, 'манифест не найден: SandFly ищет в тексте «manifest = {», нужен отдельный оператор local manifest = { ... } до кода')
    return
  end
  local p = t[at - 3]
  if not (p.kind == 'name' and p.text == 'local') then
    bad(file, 'манифест не на уровне оператора (перед ним «' .. p.text .. '»): вырезая код, SandFly оставит лишнюю }')
  end
  local depth, i = 0, at
  while i <= #t do
    local tk = t[i]
    local nx = t[i + 1]
    if tk.kind == 'sym' and tk.text == '{' then
      depth = depth + 1
    elseif tk.kind == 'sym' and tk.text == '}' then
      depth = depth - 1
      if depth == 0 then break end
    elseif tk.kind == 'sym' and tk.text == '.' and nx and nx.kind == 'sym' and nx.text == '.' then
      bad(file, 'конкатенация «..» внутри манифеста: телефон читает его без Lua и отвергнет, пиши одну строку')
      i = i + 1
    elseif tk.kind == 'name' and tk.text ~= 'true' and tk.text ~= 'false' and tk.text ~= 'nil' then
      if not (nx and nx.kind == 'sym' and nx.text == '=') then
        if CODE_WORDS[tk.text] then
          bad(file, 'служебное слово «' .. tk.text .. '» в манифесте: парсер телефона его не примет')
        else
          bad(file, 'имя «' .. tk.text .. '» в манифесте вместо простого значения')
        end
      end
    end
    i = i + 1
  end
end

local files = { ... }
if #files == 0 then
  files = { 'ru.cuber.ozon.lua', 'ru.cuber.wildberries.lua', 'edostavka-quicknav.lua',
    'rename/ru.cuber.onliner.lua', 'rename/ru.cuber.viber.lua', 'rename/ru.cuber.nekogram.lua',
    'darkscreen.lua' }
end

for _, f in ipairs(files) do
  local fh = io.open(f, 'r')
  if not fh then print('пропущен (нет файла): ' .. f) goto continue end
  local src = fh:read('a')
  fh:close()
  checkManifestSource(src, f)
  EXPORT = nil
  local chunk, err = loadfile(f)
  if not chunk then
    bad(f, 'не читается: ' .. tostring(err))
  else
    local ok, e = pcall(chunk)
    if not ok then bad(f, 'ошибка загрузки: ' .. tostring(e)) end
    if EXPORT and EXPORT.manifest then
      checkManifest(EXPORT.manifest, f)
    else
      print('  (нет EXPORT.manifest в ' .. f .. ', правила не проверены)')
    end
  end
  ::continue::
end

if #errors == 0 then
  print('МАНИФЕСТЫ ЧИСТЫЕ')
else
  print('ОШИБКИ МАНИФЕСТОВ: ' .. #errors)
  for _, e in ipairs(errors) do print('  ' .. e) end
end
os.exit(#errors == 0 and 0 or 1)
