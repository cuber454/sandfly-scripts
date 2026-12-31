-- Проверка скрипта ru.cuber.chrome-landmark.lua (25.12.2026, с 26.12 версия 1.9).
-- Запуск: lua55 test-chromelandmark.lua   (из папки drafts)
-- Молдинг: подменяем sf.onFocus, sf.onSpeech и sf.rules.add, зовём сохранённые
-- хуки на узлах-областях и сверяем, что возвращается для разных фраз.

local SCRIPT = './ru.cuber.chrome-landmark.lua'
local hook, speech
local added = {}
sf = {
  onFocus = function(fn) hook = fn end,
  onSpeech = function(fn) speech = fn end,
  log = { info = function() end, warn = function() end, error = function() end },
  rules = { add = function(r) added[#added + 1] = r return 1 end },
}
EXPORT = nil
local chunk, err = loadfile(SCRIPT)
assert(chunk, err)
assert(pcall(chunk))
assert(hook, 'скрипт не повесил onFocus')
assert(EXPORT and EXPORT.manifest and EXPORT.manifest.id, 'нет манифеста')

-- { роль от приложения, фраза читалки, ожидаемое: false, строка или nil, поля узла }
local cases = {
  -- одно служебное имя на всю фразу: молчим
  { 'main', 'Main', false },
  { 'main', 'main', false },
  { 'main', ' Main. ', false },
  { 'main', 'MAIN!', false },
  { 'навигация', 'Навигация', false },
  { 'навигация', 'навигация, навигация', false },
  { 'область', 'Область', false },
  -- сборка 5225: SandFly называет роль по-русски, а roleDescription узла
  -- остаётся английским токеном, молчание должно быть тем же самым
  { 'main', 'Основная область', false },
  { 'banner', 'Шапка страницы', false },
  { 'contentinfo', 'Сведения о содержимом', false },
  { 'content information', 'Сведения о содержимом', false },
  { 'complementary', 'Дополнительная область', false },
  { 'main', 'Основная область, Джарвис', 'Джарвис' },
  { 'main', 'Основная область, Быстрый доступ', 'Быстрый доступ' },
  -- служебное имя плюс название: название остаётся
  { 'main', 'Main, Панель', 'Панель' },
  { 'main', 'main, главная', 'главная' },
  { 'навигация', 'Быстрый доступ, Навигация', 'Быстрый доступ' },
  { 'навигация', 'Навигация. Быстрый доступ', 'Быстрый доступ' },
  -- фраза без служебного имени не трогается
  { 'main', 'Main menu', nil },
  { 'main', 'Domain', nil },
  { 'main', 'Обычный текст', nil },
  { 'навигация', 'Плеер', nil },
  -- узел без роли и битые аргументы
  { nil, 'Main', nil },
  { '', 'Main', nil },
  -- роль не из областей, но фраза — только служебное имя области: всё равно молчим
  { 'link', 'Main', false },
  -- нажимаемый предмет молчать не должен: там роль без имени = предмет без подписи
  { 'main', 'Main', nil, { clickable = true } },
  -- свои текст или подпись: не глушим
  { 'main', 'Main', nil, { text = 'что-то' } },
  { 'main', 'Основная область', nil, { contentDescription = 'Панель' } },
}

-- ожидания зависят от переключателя глушения в самом скрипте: при false хуки только пишут журнал
local mute = EXPORT.MUTE_ON ~= false
local function exp(v) if v == false and not mute then return nil end return v end

local fails = 0
for i, c in ipairs(cases) do
  local item = c[4] or {}
  item.roleDescription = c[1]
  local got = hook(item, c[2])
  if got ~= exp(c[3]) then
    fails = fails + 1
    print(('кейс %d: %q/%q -> %q, ожидалось %q'):format(i, tostring(c[1]), c[2], tostring(got), tostring(c[3])))
  end
end

-- пустые и битые аргументы не должны ронять хук
hook(nil, 'Main')
hook({}, nil)
hook({ roleDescription = 'main' }, 'Main')
hook({ roleDescription = 'main' }, nil)
hook({ roleDescription = 'main', clickable = true }, 'main')

-- хук речи: одно служебное имя на всю фразу глушится, остальное не трогается
assert(speech, 'код не повесил onSpeech')
local speechCases = {
  { 'Навигация', false },
  { 'навигация', false },
  { 'Навигация.', false },
  { 'NAVIGATION', false },
  { 'Main', false },
  { 'Область', false },
  { 'Основная область', false },
  { 'Шапка страницы', false },
  { 'Сведения о содержимом', false },
  { 'Дополнительная область', false },
  { 'Быстрый доступ, Навигация', nil },
  { 'Навигация, кнопка', nil },
  { 'Основная область, Джарвис', nil },
  { 'Плеер', nil },
  { nil, nil },
}
local sfails = 0
for i, c in ipairs(speechCases) do
  local got = speech(c[1])
  if got ~= exp(c[2]) then
    sfails = sfails + 1
    print(('речь %d: %q -> %q, ожидалось %q'):format(i, tostring(c[1]), tostring(got), tostring(exp(c[2]))))
  end
end
fails = fails + sfails

-- правила из кода: контейнер страницы и панель переходов (снято с дерева 25.12)
-- div#app > main#view без подписи; NavigationView без id, текста и подписи
local function findRule(k)
  for _, r in ipairs(added) do
    if r.match and r.match[k] then return r end
  end
end
local view = findRule('id')
assert(view, 'код не добавил правило для #view')
assert(view.hide == true, 'правило не прячет контейнер страницы')
assert(view.window == 'Джарвис', 'правило контейнера не привязано к окну страницы')
assert(view.match.parentId == 'app', 'правило не требует #app родителем')
assert(view.match.role == nil, 'роль веб-области в запросе недоступна')
local nav = findRule('className')
assert(nav, 'код не добавил правило для NavigationView')
assert(nav.className == nil and nav.match.className == 'NavigationView', 'правило ищет не NavigationView')
assert(nav.hide == true, 'правило не прячет панель переходов')
assert(nav.window == 'Джарвис', 'правило панели переходов не привязано к окну')
assert(EXPORT.manifest.apps[1] == 'com.android.chrome', 'скрипт не для Хрома')
assert(EXPORT.manifest.rules == nil, 'правила в манифесте требуют окна импорта, здесь их быть не должно')

if fails == 0 then
  print('TEST OK: ' .. #cases .. ' кейсов')
else
  print('ОШИБКИ: ' .. fails)
  os.exit(1)
end
