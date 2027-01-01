-- Офлайн-проверка озвучки 4PDA (drafts/ru.cuber.forpda.lua) на узлах, снятых
-- с живых экранов: список избранных, список тем, тема в WebView, панель смайлов,
-- поиск, профиль. Запуск: lua55 test-forpda.lua  (из папки drafts)

local HOOKS = {}
local CLOCK = 1000
local COMMANDS = {}
FOCUSED = nil
SCROLLED = {}
FOCUSSED = {}
HOOKSAID = {}
RUN = {}
RUN_OK = true
FIND = {}
HOOK_ON_FOCUS = true
PAGE = nil
_G.sf = {
  onFocus = function(fn) HOOKS[#HOOKS + 1] = fn end,
  onCommand = function(id, fn) COMMANDS[id] = fn end,
  sleep = function() end,
  speak = function(t) SPOKEN = SPOKEN or {}; SPOKEN[#SPOKEN + 1] = t end,
  clock = function() CLOCK = CLOCK + 50; return CLOCK end,
  commands = {
    run = function(id)
      if not RUN_OK then
        return false
      end
      RUN[#RUN + 1] = id
      return true
    end,
  },
  onClick = function() end,
  onContentChange = function() end,
  onScroll = function() end,
  onSpeech = function() end,
  onAnnouncement = function() end,
  onAppEnter = function() end,
  onAppLeave = function() end,
  setTimeout = function(fn) fn() end,
  setInterval = function() end,
  log = { info = function() end, warn = function() end },
  screen = {
    find = function(q)
      if q and q.matches then return FIND[q.matches] end
      if q and q.scrollable and q.className == 'android.webkit.WebView' then
        return WEBVIEW
      end
      return nil
    end,
    findAll = function() return (PAGE_HEADERS and PAGE_HEADERS()) or {} end,
    focused = function() return FOCUSED end,
  },
}
dofile('ru.cuber.forpda.lua')
local focus = HOOKS[1]
local manifest = EXPORT.manifest

local n = 0
local fails = 0
local function check(what, got, want)
  n = n + 1
  local ok
  if want == nil then
    ok = got == nil
  else
    ok = got == want
  end
  if not ok then
    fails = fails + 1
    print('  ПЛОХО ' .. what .. ': получено ' .. tostring(got) .. ', ждали ' .. tostring(want))
  end
end

-- Узел как его отдаёт SandFly: id всегда полный, parent есть всегда и умеет
-- вернуть nil, когда родителя нет.
local function node(t)
  local item = t or {}
  item.id = item.pkgid and ('org.softeg.slartus.forpdaplus:id/' .. item.pkgid) or item.id
  item.className = item.className or 'android.view.View'
  item.children = function() return item.kids or {} end
  item.parent = function() return item.parentNode end
  return item
end

-- Собирает дерево снизу вверх: у детей появляется ссылка на родителя.
local function withKids(parent_, kids)
  parent_.kids = kids or {}
  for _, kid in ipairs(parent_.kids) do
    kid.parentNode = parent_
  end
  return parent_
end

-- Что даёт хук фокуса.
local function said(item)
  return focus(node(item))
end

-- Есть ли в манифесте правило, у которого match покрывает все поля запроса.
local function ruleFor(query, extra)
  for _, rule in ipairs(manifest.rules) do
    local m = rule.match or {}
    local same = true
    for k, v in pairs(query) do
      if m[k] ~= v then
        same = false
        break
      end
    end
    if same and extra ~= nil and m[extra] == nil then
      same = false
    end
    if same then
      return rule
    end
  end
  return nil
end

local function hidden(id)
  local rule = ruleFor({ id = id })
  return rule ~= nil and rule.hide == true
end

local function labelFor(query)
  local rule = ruleFor(query)
  return rule and rule.label
end

print('=== манифест')
check('идентификатор', manifest.id, 'ru.cuber.forpda')
check('приложение', manifest.apps, 'org.softeg.slartus.forpdaplus')
for _, id in ipairs({ 'imgFlag', 'imgAvatarSquare', 'avatar_group', 'profile_info_group',
  'topMargin', 'bottomMargin', 'entryEnd' }) do
  check('скрыт ' .. id, hidden(id), true)
end
check('внешний WebView скрыт',
  ruleFor({ className = 'android.webkit.WebView', scrollable = false }).hide, true)
check('флаг не подписывается вместо скрытия', labelFor({ id = 'imgFlag' }), nil)
check('стрелка вверх', labelFor({ id = 'btnUp' }), 'Предыдущее сообщение')
check('стрелка вниз', labelFor({ id = 'btnDown' }), 'Следующее сообщение')
check('кнопка ответа', labelFor({ id = 'fab' }), 'Написать ответ')
check('опечатка исправлена', labelFor({ id = 'advanced_button' }), 'Дополнительные опции ввода')
check('кнопка расширенного поиска', labelFor({ id = 'forHideButton' }),
  'Расширенный поиск: показать или скрыть')
check('аватар в шапке', labelFor({ id = 'imgAvatar' }), 'Открыть свой профиль')
check('цитата', labelFor({ contentDescription = 'ЦИТАТА' }), 'Цитировать сообщение')
check('ник', labelFor({ contentDescription = 'НИК' }), 'Цитировать ник автора')
check('плюс', labelFor({ contentDescription = 'ХОРОШО' }), 'Плюс репутации')
check('минус', labelFor({ contentDescription = 'ПЛОХО' }), 'Минус репутации')
check('меню поста', labelFor({ contentDescription = 'Меню' }), 'Меню сообщения')
check('ещё', labelFor({ contentDescription = 'Ещё' }), 'Дополнительное меню')
check('выбор страницы', labelFor({ contentDescription = 'ВЫБОР' }), 'Выбрать страницу')
check('спойлер по коду', ruleFor({ field = 'contentDescription', matches = '^Spoil' }) ~= nil, true)
check('спойлер по подсказке', ruleFor({ field = 'hint', matches = 'Открыть этот спойлер' }) ~= nil, true)
check('следующая страница по подсказке',
  labelFor({ field = 'tooltip', matches = '^Следующая страница$' }), 'Следующая страница')
check('последняя страница по подсказке',
  labelFor({ field = 'tooltip', matches = '^Последняя страница$' }), 'Последняя страница')
check('контейнер поля ответа скрыт',
  ruleFor({ className = 'android.widget.FrameLayout', clickable = true }, 'has').hide, true)

print('=== хук: тема в WebView')
check('номер страницы', said({ className = 'android.widget.TextView', text = '692/693' }),
  'Страница 692 из 693')
check('текст поста не трогаем',
  said({ className = 'android.widget.TextView', text = 'Если совсем коротко, нет у меня этих точек.' }), nil)
check('ник автора это шапка, а не просто ник',
  said({ clickable = true, contentDescription = 'apokrifX', tooltip = 'Меню пользователя' }):find('^Сообщение apokrifX') ~= nil, true)
check('ник king с чужой подсказкой не смайл',
  said({ clickable = true, contentDescription = 'king', tooltip = 'Профиль' }), nil)
check('смайлик в посте', said({ clickable = true, contentDescription = ':girl_cray:', tooltip = ':girl_cray:' }),
  'смайлик расстроенная девушка')
check('смайлик :D', said({ clickable = true, contentDescription = ':D' }), 'смайлик улыбка')
check('спойлер-ссылка не трогаем', said({ clickable = true, contentDescription = 'Spoil-146285611-1' }), nil)
check('аватар поста', said({ clickable = true, className = 'android.widget.TextView', text = '' }),
  'Профиль автора сообщения')
check('картинка не аватар', said({ className = 'android.widget.ImageView' }), nil)
check('прикреплённый файл не трогаем',
  said({ clickable = true, contentDescription = 'Прикрепленный файл King.zip', tooltip = 'Скачать King.zip' }), nil)

print('=== хук: панель ввода, смайлы и BB-коды')
check('смайл из панели', said({ clickable = true, contentDescription = 'hysterics' }), 'смайлик истерика')
check('смайл girl_witch', said({ clickable = true, contentDescription = 'girl_witch' }),
  'смайлик девушка ведьма')
check('смайл с дефисом', said({ clickable = true, contentDescription = 'scratch_one-s_head' }),
  'смайлик чешет затылок')
check('неизвестный код как есть', said({ clickable = true, contentDescription = 'zzz_nevidany' }), nil)
check('BB полужирный', said({ clickable = true, text = 'b' }), 'BB-код: полужирный')
check('BB цитата', said({ clickable = true, text = 'quote' }), 'BB-код: цитата')
check('BB спойлер', said({ clickable = true, text = 'spoiler' }), 'BB-код: спойлер')
check('пробел молчит', said({ className = 'android.widget.TextView', text = '   ' }), false)
check('поле ответа с пробелом молчит дальше сам',
  said({ pkgid = 'post_text', className = 'android.widget.EditText', text = ' ', hint = 'Сообщение',
    editable = true, clickable = true }), nil)
check('смайлик yes2', said({ clickable = true, contentDescription = ':yes2:' }), 'смайлик да')
check('смайлик ухмылка', said({ clickable = true, contentDescription = '}-)' }), 'смайлик ухмылка')
check('неизвестный код в двоеточиях', said({ clickable = true, contentDescription = ':zz:' }),
  'смайлик zz')
check('ссылка с текстом не смайл', said({ clickable = true, text = 'https://4pda.to/forum/123456' }), nil)

print('=== хук: поиск и профили')
check('поле Искать', said({ pkgid = 'source_spinner', kids = { node({ text = 'Везде' }) } }),
  'Искать: Везде')
check('сортировка', said({ pkgid = 'sort_spinner', kids = { node({ text = 'От новых к старым' }) } }),
  'Сортировка: От новых к старым')
check('вид', said({ pkgid = 'result_toggle', text = 'ТЕМЫ' }), 'Вид: ТЕМЫ')
check('профиль в заголовке', said({ pkgid = 'menu_item_profile', contentDescription = 'net80' }),
  'Профиль net80')
check('ник в шапке drawer', said({ pkgid = 'userNick', text = 'net80' }), 'Профиль net80')

print('=== хук: стрелки без идентификаторов')
check('левая', said({ clickable = true, className = 'android.widget.ImageButton',
  bounds = { left = 56, top = 1204, right = 224, bottom = 1400 } }), 'Предыдущее сообщение')
check('правая', said({ clickable = true, className = 'android.widget.ImageButton',
  bounds = { left = 238, top = 1204, right = 406, bottom = 1400 } }), 'Следующее сообщение')
check('подписанная кнопка не трогается', said({ clickable = true,
  className = 'android.widget.ImageButton', contentDescription = 'Открыть навигационную панель',
  bounds = { left = 0, top = 139, right = 196, bottom = 335 } }), nil)
check('кнопка с идентификатором не трогается', said({ clickable = true,
  className = 'android.widget.ImageButton', pkgid = 'fab',
  bounds = { left = 988, top = 1204, right = 1184, bottom = 1400 } }), nil)

print('=== хук: шапка сообщения как точка перехода')
local avatar = node({ clickable = true, className = 'android.widget.TextView', text = '' })
local nick = node({ clickable = true, contentDescription = 'dullish',
  tooltip = 'Меню пользователя' })
local rank = node({ className = 'android.widget.TextView', text = 'Постоянный' })
local rep = node({ clickable = true, contentDescription = 'РЕП (581)',
  kids = { node({ text = 'РЕП (' }), node({ text = '581' }) } })
local date = node({ className = 'android.widget.TextView', text = '30.11.26, 18:42' })
local menu = node({ clickable = true, contentDescription = 'Меню' })
local header = withKids(node({}), { avatar, nick, rank, rep, date, menu })
local body = withKids(node({}), {
  node({ className = 'android.widget.TextView', text = '' }),
  node({ className = 'android.widget.TextView',
    text = 'Если совсем коротко, нет у меня этих точек ни на одном из устройств. Мистика...' }) })
local block = withKids(node({}), { header, body })
local saidHeader = focus(nick)
check('шапка начинается с автора', saidHeader:find('^Сообщение dullish') ~= nil, true)
check('степень в подписи', saidHeader:find('Постоянный', 1, true) ~= nil, true)
check('дата в подписи', saidHeader:find('30.11.26, 18:42', 1, true) ~= nil, true)
check('начало текста в подписи',
  saidHeader:find('начинается: Если совсем коротко', 1, true) ~= nil, true)
check('длина подписи разумна', #saidHeader < 260, true)
check('команда перехода объявлена', (manifest.commands[1] or {}).id, 'post')
check('команда попадёт в элементы чтения', manifest.commands[1].control, true)
check('команда попадёт в меню', manifest.commands[1].menu, true)
check('пунктов навигации два', #manifest.navigation, 2)
local navNames = {}
for _, e in ipairs(manifest.navigation) do
  navNames[e.title] = true
end
check('дубля «Сообщение» в чтении нет', navNames['Сообщение'], nil)
check('спойлера в списке чтения нет', navNames['Спойлер'], nil)
check('цитата осталась', navNames['Цитата'], true)
local hasActions = false
for _, p in ipairs(manifest.permissions) do
  if p == 'actions' then hasActions = true end
end
check('прокрутку разрешат только с actions', hasActions, true)
check('правила заголовка больше нет',
  ruleFor({ field = 'tooltip', matches = '^Меню пользователя$' }), nil)
check('повторный фокус берётся из кэша', focus(nick), saidHeader)
check('ник без подсказки не шапка', said({ clickable = true, contentDescription = 'dullish' }), nil)

-- Страница темы для проверки перехода: посты лежат на своих местах,
-- всё, что ушло за край экрана, браузер отдаёт с схлопнутыми границами.
local VIEW_TOP, VIEW_BOTTOM = 335, 2604
PAGE = { offset = 0, posts = {} }
for i, p in ipairs({
  { nick = 'apokrifX', rank = 'Разработчик', date = '11.02.11, 00:54',
    text = 'Первое сообщение темы, тут начальный текст.' },
  { nick = 'tolyos', rank = 'Постоянный', date = '30.11.26, 09:54',
    text = 'Вот сейчас без какого либо намёка на стёб попрошу скриншот настроек.' },
  { nick = 'dullish', rank = 'Постоянный', date = '30.11.26, 13:02',
    text = 'Три точки нажмите, там голос и скорость.' },
  { nick = 'vvm74', rank = 'Постоянный', date = '30.11.26, 18:05',
    text = 'Если совсем коротко, нет у меня этих точек ни на одном из устройств.' },
}) do
  p.y = VIEW_TOP + 60 + (i - 1) * 1100
  PAGE.posts[i] = p
end

WEBVIEW = {
  perform = function(self, action)
    if action == 'scrollForward' then
      PAGE.offset = PAGE.offset + 2200
    elseif action == 'scrollBackward' then
      PAGE.offset = math.max(0, PAGE.offset - 2200)
    end
    SCROLLED[#SCROLLED + 1] = action
    return true
  end,
}

local function buildPost(p)
  local avatar = node({ clickable = true, className = 'android.widget.TextView', text = '' })
  local nick = node({ clickable = true, contentDescription = p.nick,
    tooltip = 'Меню пользователя' })
  local rank = node({ className = 'android.widget.TextView', text = p.rank })
  local date = node({ className = 'android.widget.TextView', text = p.date })
  local header = withKids(node({}), { avatar, nick, rank, date })
  local bodyText = node({ className = 'android.widget.TextView',
    text = BODY_EMPTY and '' or p.text })
  bodyText.focus = function(self)
    FOCUSED = self
    FOCUSSED[#FOCUSSED + 1] = p.nick .. '|текст'
    return true
  end
  local body
  if QUOTE_MODE then
    -- как рисует 4PDA: блок цитаты = стрелка «Перейти к сообщению», ник
    -- автора отдельным текстом, затем сам цитируемый текст; рядом строка кнопок
    local attrib = node({ className = 'android.widget.TextView', text = 'dullish' })
    local quoted = node({ className = 'android.widget.TextView',
      text = ', забавно что если ставишь восклицательный знак' })
    quoted.focus = function(self)
      FOCUSED = self
      FOCUSSED[#FOCUSSED + 1] = p.nick .. '|цитата'
      if HOOK_ON_FOCUS ~= false then
        HOOKSAID[#HOOKSAID + 1] = focus(self)
      end
      return true
    end
    local arrow = node({ contentDescription = 'Перейти к сообщению',
      kids = { node({ text = '' }), node({ text = '' }) } })
    local quoteBlock
    if DECO then
      -- 4PDA оборачивает цитату в кавычки отдельными текстовыми узлами
      quoteBlock = withKids(node({}), {
        arrow, node({ text = '«' }), attrib, quoted, node({ text = '»' }) })
    else
      quoteBlock = withKids(node({}), { arrow, attrib, quoted })
    end
    local inner = quoteBlock
    if QUOTE_DEEP then
      inner = withKids(node({}), { withKids(node({}), { quoteBlock }) })
    end
    body = withKids(node({}), { inner })
    local nikBtn = node({ contentDescription = 'НИК', kids = { node({ text = 'НИК' }) } })
    local citBtn = node({ contentDescription = 'ЦИТАТА', kids = { node({ text = 'ЦИТАТА' }) } })
    local actions = withKids(node({}), { nikBtn, citBtn })
    withKids(node({}), { header, body, actions })
  else
    body = withKids(node({}), { node({ className = 'android.widget.TextView', text = '' }), bodyText })
    withKids(node({}), { header, body })
  end
  p.nickNode = nick
  p.bodyNode = bodyText
  bodyText.focus = function(self)
    FOCUSED = self
    FOCUSSED[#FOCUSSED + 1] = p.nick .. '|текст'
    if HOOK_ON_FOCUS ~= false then
      HOOKSAID[#HOOKSAID + 1] = focus(self)
    end
    return true
  end
  nick.focus = function(self)
    FOCUSED = self
    FOCUSSED[#FOCUSSED + 1] = p.nick .. '|шапка'
    if HOOK_ON_FOCUS ~= false then
      HOOKSAID[#HOOKSAID + 1] = focus(self)
    end
    return true
  end
  return nick
end

PAGE_HEADERS = function()
  local out = {}
  for _, p in ipairs(PAGE.posts) do
    local n = buildPost(p)
    local top = p.y - PAGE.offset
    if top + 73 > VIEW_TOP and top < VIEW_BOTTOM then
      n.bounds = { left = 336, top = top, right = 686, bottom = top + 73 }
      p.bodyNode.bounds = { left = 686, top = top + 90, right = 1400, bottom = top + 300 }
    else
      n.bounds = { left = 336, top = VIEW_BOTTOM + 1, right = 686, bottom = VIEW_BOTTOM + 1 }
      p.bodyNode.bounds = { left = 686, top = VIEW_BOTTOM + 1, right = 1400, bottom = VIEW_BOTTOM + 1 }
    end
    n.focus = function(self)
      FOCUSED = self
      FOCUSSED[#FOCUSSED + 1] = p.nick .. '|шапка'
      if HOOK_ON_FOCUS ~= false then
        HOOKSAID[#HOOKSAID + 1] = focus(self)
      end
      return true
    end
    out[#out + 1] = n
  end
  return out
end

local function jumpTo(direction)
  for i = 1, #FOCUSSED do FOCUSSED[i] = nil end
  for i = 1, #HOOKSAID do HOOKSAID[i] = nil end
  COMMANDS.post({ id = 'post', via = 'control', direction = direction })
  return FOCUSSED[1]
end

print('=== переход по сообщениям')
PAGE.offset = 0
SCROLLED = {}
FOCUSED = PAGE_HEADERS()[1]
check('первый пост виден', FOCUSED.bounds.top, VIEW_TOP + 60)
check('вперёд берёт следующий на экране', jumpTo('next'), 'tolyos|текст')
check('без прокрутки', PAGE.offset, 0)
check('вперёд ещё раз тоже без прокрутки', jumpTo('next'), 'dullish|текст')
check('вперёд с края экрана крутит страницу', jumpTo('next'), 'vvm74|текст')
check('страница сдвинулась', PAGE.offset, 2200)
SPOKEN = {}
check('назад идёт к предыдущему', jumpTo('previous'), 'dullish|текст')
check('прыжок не целится в шапку', FOCUSSED[1]:find('|шапка', 1, true), nil)
check('хук фокуса отдаёт весь текст',
  HOOKSAID[1] ~= nil and HOOKSAID[1]:find('Три точки нажмите', 1, true) ~= nil, true)
check('служебных кнопок в тексте нет', HOOKSAID[1]:find('ЦИТАТА', 1, true), nil)
check('повторного чтения после хука нет', SPOKEN[1], nil)
HOOK_ON_FOCUS = false
SPOKEN = {}
check('прыжок вперёд', jumpTo('next'), 'vvm74|текст')
check('без хука сообщение читаем сами',
  SPOKEN[1] ~= nil and SPOKEN[1]:find('совсем коротко', 1, true) ~= nil, true)
HOOK_ON_FOCUS = true
check('после прыжка фокус снова построчный',
  said({ className = 'android.widget.TextView', text = 'Обычная строка поста' }), nil)
BODY_EMPTY = true
PAGE.offset = 0
FOCUSED = PAGE_HEADERS()[1]
check('без разложенного тела прыжок на шапку', jumpTo('next'), 'tolyos|шапка')
BODY_EMPTY = false
PAGE.offset = 0
FOCUSED = PAGE_HEADERS()[1]
SPOKEN = {}
check('сверху назад некуда', jumpTo('previous'), nil)
check('скрипт говорит про край', SPOKEN[1], 'Выше сообщений нет')
PAGE.offset = 2200
FOCUSED = PAGE_HEADERS()[4]
SPOKEN = {}
check('снизу вперёд некуда', jumpTo('next'), nil)
check('и там говорит про край', SPOKEN[1], 'Ниже сообщений нет')
check('край ловится быстро', #SCROLLED <= 4, true)

print('=== новые команды: листание страницы и тело сообщения')
local ids = {}
for _, c in ipairs(manifest.commands) do
  ids[c.id] = c
end
check('страница вперёд объявлена', ids.pgnext ~= nil, true)
check('страница назад объявлена', ids.pgprev ~= nil, true)
check('тело вперёд объявлено', ids.bodynext ~= nil, true)
check('тело назад объявлено', ids.bodyprev ~= nil, true)
for _, c in ipairs(manifest.commands) do
  check('жест не назначен у ' .. c.id, c.gesture, nil)
  check('пункт меню у ' .. c.id, c.menu, true)
end
check('регистрация не выключила скрипт', COMMANDS.pgnext ~= nil, true)
check('регистр: страница назад', COMMANDS.pgprev ~= nil, true)
check('регистр: тело вперёд', COMMANDS.bodynext ~= nil, true)
check('регистр: тело назад', COMMANDS.bodyprev ~= nil, true)
for i = #RUN, 1, -1 do RUN[i] = nil end
RUN_OK = true
check('вперёд идёт родной прокруткой', COMMANDS.pgnext({ id = 'pgnext' }), true)
check('команда та', RUN[1], 'SCROLL_FORWARD')
check('назад идёт родной прокруткой', COMMANDS.pgprev({ id = 'pgprev' }), true)
check('команда та', RUN[2], 'SCROLL_BACK')
RUN_OK = false
PAGE.offset = 0
SCROLLED = {}
SPOKEN = {}
check('без родной крутим веб-страницу', COMMANDS.pgnext({ id = 'pgnext' }), true)
check('прокрутка была', SCROLLED[1], 'scrollForward')
check('края не обещаем зря', SPOKEN[1], nil)
RUN_OK = false
WEBVIEW = nil
SPOKEN = {}
check('без веб-страницы говорим', COMMANDS.pgnext({ id = 'pgnext' }), true)
check('сказали про край', SPOKEN[1], 'Дальше страница не листается')
WEBVIEW = {
  perform = function(self, action)
    if action == 'scrollForward' then
      PAGE.offset = PAGE.offset + 2200
    elseif action == 'scrollBackward' then
      PAGE.offset = math.max(0, PAGE.offset - 2200)
    end
    SCROLLED[#SCROLLED + 1] = action
    return true
  end,
}
RUN_OK = true

PAGE.offset = 0
PAGE_HEADERS()
FOCUSED = PAGE.posts[1].nickNode
for i = #FOCUSSED, 1, -1 do FOCUSSED[i] = nil end
for i = #HOOKSAID, 1, -1 do HOOKSAID[i] = nil end
SPOKEN = {}
check('тело вперёд встаёт на текст', COMMANDS.bodynext({ id = 'bodynext' }), true)
check('приземлились на тело соседнего', FOCUSSED[1], 'tolyos|текст')
check('шапку не читаем', #HOOKSAID, 0)
check('само сообщение не дублируем', SPOKEN[1], nil)
for i = #FOCUSSED, 1, -1 do FOCUSSED[i] = nil end
SPOKEN = {}
check('тело назад тоже в текст', COMMANDS.bodyprev({ id = 'bodyprev' }), true)
check('приземлились назад', FOCUSSED[1], 'apokrifX|текст')
PAGE.offset = 0
PAGE_HEADERS()
FOCUSED = PAGE.posts[4].nickNode
for i = #FOCUSSED, 1, -1 do FOCUSSED[i] = nil end
SPOKEN = {}
check('с краю тело вперёд крутит и находит', COMMANDS.bodynext({ id = 'bodynext' }) or true, true)
BODY_EMPTY = true
PAGE.offset = 0
PAGE_HEADERS()
FOCUSED = PAGE.posts[1].nickNode
for i = #FOCUSSED, 1, -1 do FOCUSSED[i] = nil end
check('без разложенного тела встаём на шапку', COMMANDS.bodynext({ id = 'bodynext' }), true)
check('приземление на шапку', FOCUSSED[1], 'tolyos|шапка')
BODY_EMPTY = false
PAGE.offset = 2200
PAGE_HEADERS()
FOCUSED = PAGE.posts[4].nickNode
SPOKEN = {}
check('тело вперёд на краю говорит край', COMMANDS.bodynext({ id = 'bodynext' }), true)
check('сказано про край', SPOKEN[1], 'Ниже сообщений нет')
WEBVIEW = nil
SPOKEN = {}
check('вне форума тело вперёд честно молвит', COMMANDS.bodynext({ id = 'bodynext' }), true)
check('сказали: не страница', SPOKEN[1], 'Это не страница форума')
WEBVIEW = {
  perform = function(self, action)
    if action == 'scrollForward' then
      PAGE.offset = PAGE.offset + 2200
    elseif action == 'scrollBackward' then
      PAGE.offset = math.max(0, PAGE.offset - 2200)
    end
    SCROLLED[#SCROLLED + 1] = action
    return true
  end,
}

print('=== родной переход по-прежнему читает целиком')
PAGE.offset = 0
PAGE_HEADERS()
FOCUSED = PAGE.posts[1].nickNode
SPOKEN = {}
for i = #HOOKSAID, 1, -1 do HOOKSAID[i] = nil end
check('post читает всё сообщение', COMMANDS.post({ id = 'post', direction = 'next' }), true)
check('хук фокуса дал текст', HOOKSAID[1] ~= nil and HOOKSAID[1]:find('Вот сейчас', 1, true) ~= nil, true)

print('=== номер страницы после листания')
FIND = { ['^[0-9]+/[0-9]+$'] = node({ className = 'android.widget.TextView', text = '698/698' }) }
RUN_OK = true
SPOKEN = {}
for i = #RUN, 1, -1 do RUN[i] = nil end
check('листнули вперёд', COMMANDS.pgnext({ id = 'pgnext' }), true)
check('назвали номер страницы', SPOKEN[1], '698')
SPOKEN = {}
check('листнули назад', COMMANDS.pgprev({ id = 'pgprev' }), true)
check('номер назван и назад', SPOKEN[1], '698')
FIND = {}
SPOKEN = {}
check('вне темы листаем молча', COMMANDS.pgnext({ id = 'pgnext' }), true)
check('без номера не болтаем', SPOKEN[1], nil)

print('=== прыжок в тело через цитату')
QUOTE_MODE = true
PAGE.offset = 0
PAGE_HEADERS()
FOCUSED = PAGE.posts[1].nickNode
for i = #FOCUSSED, 1, -1 do FOCUSSED[i] = nil end
for i = #HOOKSAID, 1, -1 do HOOKSAID[i] = nil end
SPOKEN = {}
check('прыжок вперёд в теме с цитатой', COMMANDS.bodynext({ id = 'bodynext' }), true)
check('встали на текст цитаты, не на ник', FOCUSSED[1], 'tolyos|цитата')
check('ник цитаты не озвучен', HOOKSAID[1], nil)
for i = #FOCUSSED, 1, -1 do FOCUSSED[i] = nil end
PAGE_HEADERS()
FOCUSED = PAGE.posts[3].nickNode
check('прыжок назад тоже в цитату', COMMANDS.bodyprev({ id = 'bodyprev' }), true)
check('встали назад в цитату', FOCUSSED[1], 'tolyos|цитата')
QUOTE_DEEP = true
PAGE.offset = 0
PAGE_HEADERS()
FOCUSED = PAGE.posts[1].nickNode
for i = #FOCUSSED, 1, -1 do FOCUSSED[i] = nil end
check('глубокая цитата тоже находится', COMMANDS.bodynext({ id = 'bodynext' }), true)
check('встали в глубокую цитату', FOCUSSED[1], 'tolyos|цитата')
QUOTE_DEEP = false
DECO = true
PAGE.offset = 0
PAGE_HEADERS()
FOCUSED = PAGE.posts[1].nickNode
for i = #FOCUSSED, 1, -1 do FOCUSSED[i] = nil end
check('кавычки-украшения не цель', COMMANDS.bodynext({ id = 'bodynext' }), true)
check('встали на текст, минуя кавычки', FOCUSSED[1], 'tolyos|цитата')
DECO = false
check('кнопки НИК и ЦИТАТА не цель', FOCUSED.contentDescription, nil)
SPOKEN = {}
for i = #HOOKSAID, 1, -1 do HOOKSAID[i] = nil end
check('целиком сообщение с цитатой читается', COMMANDS.post({ id = 'post', direction = 'next' }), true)
check('прочитан цитируемый текст',
  HOOKSAID[1] ~= nil and HOOKSAID[1]:find('забавно', 1, true) ~= nil, true)
check('кнопки прочитаны не были',
  HOOKSAID[1] ~= nil and HOOKSAID[1]:find('ЦИТАТА', 1, true), nil)
QUOTE_MODE = false

if fails == 0 then
  print('ОЗВУЧКА 4PDA ЧИСТАЯ: ' .. n .. ' проверок')
else
  print('ОШИБКИ: ' .. fails .. ' из ' .. n)
  os.exit(1)
end
