-- 4PDA (org.softeg.slartus.forpdaplus) под SandFly.
-- Подписывает безымянные кнопки и ссылки, убирает шум аватаров и служебной
-- разметки, переводит коды смайлов и BB-кодов, называет страницы и спойлеры.

local manifest = {
  id = 'ru.cuber.forpda',
  name = '4PDA',
  version = '0.17',
  author = 'Cuber',
  description =
    'Подгонка под клиент 4PDA 3.6: стрелки сообщений и кнопка ответа подписаны, флаг непрочитанного и пустые контейнеры скрыты, аватары названы, ЦИТАТА, НИК, ХОРОШО и ПЛОХО говорят по-русски, спойлеры и вложения названы, коды смайлов и BB-кодов переведены, номер страницы читается словами, поля поиска получают свои названия. Команды: страница вперёд и назад (после листания называется номер страницы), переход к тексту следующего и предыдущего сообщения без шапки, цитируемый ник при этом пропускается; жесты назначает пользователь.',
  minApiVersion = 6,
  testedApiVersion = 6,
  apps = 'org.softeg.slartus.forpdaplus',
  permissions = { 'screen', 'speech', 'input', 'actions' },
  commands = {
    { id = 'post', title = 'Сообщение', control = true, menu = true },
    { id = 'pgnext', title = 'Страница вперёд', menu = true },
    { id = 'pgprev', title = 'Страница назад', menu = true },
    { id = 'bodynext', title = 'Текст сообщения вперёд', menu = true },
    { id = 'bodyprev', title = 'Текст сообщения назад', menu = true },
  },
  navigation = {
    -- Пункт «Сообщение» даёт команда post ниже, здесь его больше нет: два одинаковых
    -- контрола читали бы один и тот же список по-разному.
    { title = 'Цитата', match = { contentDescription = 'Перейти к сообщению' } },
    { title = 'Тема', match = { className = 'android.widget.RelativeLayout', clickable = true,
        has = { id = 'txtMain' } } },
  },
  rules = {
    -- Шум: скрыть совсем.
    { match = { id = 'imgFlag' }, hide = true },
    { match = { id = 'imgAvatarSquare' }, hide = true },
    { match = { id = 'avatar_group' }, hide = true },
    { match = { id = 'profile_info_group' }, hide = true },
    { match = { id = 'topMargin' }, hide = true },
    { match = { id = 'bottomMargin' }, hide = true },
    { match = { id = 'entryEnd' }, hide = true },
    { match = { field = 'id', matches = '^entry[0-9]+$' }, hide = true },
    { match = { className = 'android.webkit.WebView', scrollable = false }, hide = true },
    { match = { contentDescription = 'Прикрепленный файл' }, hide = true },

    -- Подписать то, что приложение молчит или печатает капсом.
    { match = { id = 'imgAvatar' }, label = 'Открыть свой профиль' },
    { match = { id = 'btnUp' }, label = 'Предыдущее сообщение' },
    { match = { id = 'btnDown' }, label = 'Следующее сообщение' },
    { match = { id = 'fab' }, label = 'Написать ответ' },
    { match = { id = 'advanced_button' }, label = 'Дополнительные опции ввода' },
    { match = { id = 'forHideButton' }, label = 'Расширенный поиск: показать или скрыть' },
    { match = { contentDescription = 'Ещё' }, label = 'Дополнительное меню' },
    { match = { contentDescription = 'ЦИТАТА' }, label = 'Цитировать сообщение' },
    { match = { contentDescription = 'НИК' }, label = 'Цитировать ник автора' },
    { match = { contentDescription = 'ХОРОШО' }, label = 'Плюс репутации' },
    { match = { contentDescription = 'ПЛОХО' }, label = 'Минус репутации' },
    { match = { contentDescription = 'Меню' }, label = 'Меню сообщения' },
    { match = { contentDescription = 'ВЫБОР' }, label = 'Выбрать страницу' },
    { match = { text = 'ПОКАЗАТЬ ОПРОС' }, label = 'Показать опрос' },
    { match = { text = 'ПОКАЗАТЬ ШАПКУ' }, label = 'Показать шапку темы' },
    { match = { text = 'ФОРУМЫ' }, label = 'Выбрать форумы' },
    { match = { text = 'ТЕМЫ' }, label = 'Вид: темы' },
    { match = { text = 'СООБЩЕНИЯ' }, label = 'Вид: сообщения' },
    { match = { text = 'НАЙТИ' }, label = 'Найти' },
    { match = { text = 'РАСШИРЕННАЯ ФОРМА' }, label = 'Расширенная форма' },

    -- Спойлеры: ссылка вида Spoil-146285611-1 и заголовок блока.
    { match = { field = 'contentDescription', matches = '^Spoil' }, label = 'Спойлер: открыть или закрыть' },
    { match = { field = 'hint', matches = 'Открыть этот спойлер' }, label = 'Спойлер' },

    -- Стрелки постраничной навигации в шапке темы: у них только подсказка.
    { match = { field = 'tooltip', matches = '^Следующая страница$' }, label = 'Следующая страница' },
    { match = { field = 'tooltip', matches = '^Последняя страница$' }, label = 'Последняя страница' },

    -- Поле ответа: контейнер вокруг него повторяет саму кнопку отправки.
    { match = { className = 'android.widget.FrameLayout', clickable = true,
        has = { id = 'post_text' } }, hide = true },

    -- Коробка страницы: вместо «Веб-представление».
    { match = { className = 'android.webkit.WebView', scrollable = true }, label = 'Страница форума' },
  },
}

-- Служебные коды смайлов 4PDA по-русски.
local SMILES = {
  acute = 'кислая мина', aggressive = 'агрессия', air_kiss = 'воздушный поцелуй',
  angry = 'злой', antifeminism = 'антифеминизм', banned = 'запрещён', beee = 'пчела',
  beta = 'бета', biggrin = 'широкая улыбка', blink = 'мигание', blush = 'смущение',
  boy_girl = 'парень и девушка', bubble = 'пузырь', butcher = 'мясник', censored = 'цензура',
  clap = 'аплодисменты', clapping = 'аплодисменты', close_tema = 'тема закрыта',
  coldly = 'холодно', comando = 'командо', confusion = 'растерянность',
  congratulate = 'поздравление', cool = 'круто', cry = 'плачет', daisy = 'ромашка',
  dance = 'танец', dancer = 'танцует', derisive = 'насмешка', devil = 'чёрт',
  dinamo = 'динамо', dirol = 'шоколад', diver = 'водолаз', download = 'скачивание',
  drag = 'перетаскивание', drinks = 'напитки', dry = 'сухо', feminist = 'феминизм',
  first_move = 'первый ход', flood = 'флуд', fool = 'дурак', foto = 'фото',
  friends = 'друзья', good = 'хорошо', good_luck = 'удача', grabli = 'грабли',
  guess = 'догадка', hang = 'повешен', happy = 'счастлив', heart = 'сердце',
  help = 'помощь', helpsmilie = 'помощь', hemp = 'конопля',
  heppy_dancing = 'весёлый танец', huh = 'а', hysterics = 'истерика',
  indeec = 'в самом деле', kindness = 'доброта', king = 'король', kiss = 'поцелуй',
  kitten = 'котёнок', laugh = 'смех', laugh_wild = 'дикий смех', mad = 'в бешенстве',
  mellow = 'расслаблен', moil = 'моил', nea = 'неа', no = 'нет', nono = 'ну ну',
  offtopic = 'оффтоп', ohmy = 'о боже', ok = 'ок', papuas = 'папуасы',
  party = 'вечеринка', ph34r = 'страх', pioneer_smoke = 'пионерский костёр',
  pipiska = 'пискля', popcorm = 'попкорн', protest = 'протест', rabbi = 'раввин',
  resent = 'обида', rofl = 'ржёт', roll = 'катается от смеха',
  rolleyes = 'закатывает глаза', rtfm = 'читай мануал', russian = 'русский',
  russian_garmoshka = 'гармошка', russian_ru = 'русский', sad = 'грусть',
  scare = 'испуг', search = 'поиск', secret = 'тайна', shok = 'шок', skull = 'череп',
  sleep = 'спит', smile = 'улыбка', smoke = 'курит', sorry = 'извинение',
  spiteful = 'злой', stop_flood = 'стоп флуд', stop_holywar = 'стоп холивар',
  suicide = 'капут', superman = 'супермен', superstition = 'суеверие', sveta = 'Света',
  tablet_protiv = 'планшет против', tablet_za = 'планшет за', thank_you = 'спасибо',
  this = 'это', to_clue = 'к теме', tomato = 'помидоры', tommy = 'томми',
  tongue = 'показывает язык', tongue3 = 'показывает язык', umnik = 'умник',
  unsure = 'неуверенность', victory = 'победа', vinsent = 'Винсент', wacko = 'чокнутый',
  wallbash = 'бьётся о стену', whistle = 'свист', wink = 'подмигивание',
  wink_kind = 'доброе подмигивание', wub = 'вуб', yahoo = 'йеху', yes = 'да',
  ['i-m_so_happy'] = 'я так счастлив', ['love_4PDA'] = 'любовь к 4PDA',
  ['scratch_one-s_head'] = 'чешет затылок', ['smile_good'] = 'добрая улыбка',
  ['girl_angry'] = 'злая девушка', ['girl_blum'] = 'цветущая девушка',
  ['girl_chmok'] = 'девушка чмок', ['girl_cray'] = 'расстроенная девушка',
  ['girl_crazy'] = 'сумасшедшая девушка', ['girl_curtsey'] = 'девушка делает реверанс',
  ['girl_dance'] = 'девушка танцует', ['girl_devil'] = 'девушка чёрт',
  ['girl_flirt'] = 'девушка кокетничает', ['girl_haha'] = 'девушка хаха',
  ['girl_hide'] = 'девушка прячется', ['girl_hospital'] = 'девушка в больнице',
  ['girl_hysterics'] = 'девушка в истерике', ['girl_in_love'] = 'влюблённая девушка',
  ['girl_kiss'] = 'девушка целует', ['girl_mad'] = 'девушка в бешенстве',
  ['girl_parting'] = 'девушка прощается', ['girl_pinkglassesf'] = 'девушка в розовых очках',
  ['girl_prepare_fish'] = 'девушка готовит рыбу', ['girl_sad'] = 'грустная девушка',
  ['girl_smile'] = 'улыбающаяся девушка', ['girl_spruce_up'] = 'девушка прихорашивается',
  ['girl_tear'] = 'девушка со слезой', ['girl_teddy'] = 'девушка мишка',
  ['girl_tender'] = 'нежная девушка', ['girl_to_babruysk'] = 'девушка в Бобруйск',
  ['girl_to_take_umbrage'] = 'девушка обиделась', ['girl_tongue'] = 'девушка показывает язык',
  ['girl_triniti'] = 'девушка тринити', ['girl_wacko'] = 'девушка чокнутая',
  ['girl_werewolf'] = 'девушка оборотень', ['girl_wink'] = 'девушка подмигивает',
  ['girl_witch'] = 'девушка ведьма', ['give_rose'] = 'дарит розу',
  ['D'] = 'улыбка', ['d'] = 'улыбка', ['lol'] = 'смех', ['huh'] = 'а',
  [':)'] = 'улыбка', [':('] = 'грусть', [':d'] = 'улыбка', [':p'] = 'язык',
  [';)'] = 'подмигивание', [':lol:'] = 'смех', [':huh:'] = 'а', [':wacko:'] = 'чокнутый',
  [':ph34r:'] = 'страх', [':rofl:'] = 'ржёт', [':cry:'] = 'плачет', [':kiss:'] = 'поцелуй',
  [':heart:'] = 'сердце', [':angry:'] = 'злой', [':mad:'] = 'в бешенстве', [':blink:'] = 'мигание',
  [':blush:'] = 'смущение', [':cool:'] = 'круто', [':confused:'] = 'растерянность',
  [':happy:'] = 'счастлив', [':love:'] = 'любовь', [':no:'] = 'нет', [':ok:'] = 'ок',
  [':rolleyes:'] = 'закатывает глаза', [':sleep:'] = 'спит', [':smile:'] = 'улыбка',
  [':sneer:'] = 'насмешка', [':surprise:'] = 'удивление', [':tongue:'] = 'показывает язык',
  [':wink:'] = 'подмигивание', [':unsure:'] = 'неуверенность', [':shout:'] = 'кричит',
  ['}-)'] = 'ухмылка', ['8-)'] = 'очки', [':yes2:'] = 'да', [':yes:'] = 'да',
  [':no2:'] = 'нет', [':hi:'] = 'привет', [':bye:'] = 'пока', [':respect:'] = 'уважение',
  [':curious:'] = 'любопытство', [':laughing:'] = 'хохочет', [':ninja:'] = 'ниндзя',
  [':mad2:'] = 'в бешенстве', [':beer:'] = 'пиво', [':offtop:'] = 'оффтоп',
  -- вторые варианты тех же рожиц, они лежат в приложении отдельными картинками.
  confusion2 = 'растерянность', cry2 = 'плачет', girl_cray2 = 'расстроенная девушка',
  girl_wink2 = 'девушка подмигивает', kiss2 = 'поцелуй', laugh2 = 'смех',
  rolleyes2 = 'закатывает глаза', smile_good2 = 'добрая улыбка',
}

-- Кнопки BB-кодов на странице вставки.
local BB = {
  b = 'полужирный', i = 'курсив', u = 'подчёркнутый', s = 'зачёркнутый',
  url = 'ссылка', email = 'почта', img = 'картинка', quote = 'цитата', code = 'код',
  spoiler = 'спойлер', hide = 'скрытый текст', cut = 'кат', offtop = 'оффтоп',
  list = 'список', color = 'цвет', size = 'размер', font = 'шрифт',
  align = 'выравнивание', center = 'по центру', table = 'таблица', tr = 'строка таблицы',
  td = 'ячейка таблицы', attach = 'вложение', media = 'видео', sign = 'подпись',
  google = 'поиск гугл', youtube = 'ютуб', tg = 'телеграм', map = 'карта',
}

local SPINNERS = {
  source_spinner = 'Искать',
  sort_spinner = 'Сортировка',
  forums_spinner = 'Форум',
  result_toggle = 'Вид',
}

local function idOf(item)
  local i = item.id
  if type(i) ~= 'string' then
    return nil
  end
  return i:match(':id/([^/]+)$') or i
end

local function trim(s)
  return (s:gsub('^%s+', ''):gsub('%s+$', ''))
end

local function blank(s)
  return s == nil or trim(s) == ''
end

-- Русское имя смайла или BB-кода по его служебному коду; nil, если код не нашёл.
-- Код в двоеточиях (":D:") берём всегда, голое слово только без подписи-подсказки,
-- иначе ник автора вроде king или yes превратился бы в смайл.
local function codeName(code, tooltip)
  if type(code) ~= 'string' then
    return nil
  end
  local raw = trim(code)
  if raw == '' or #raw > 24 then
    return nil
  end
  local key = raw:lower()
  -- Знаковые рожицы вроде «:)», «;-)», «}-)» и коды в двоеточиях «:yes2:».
  if raw:match('[^%w_%-%.%+]') and SMILES[key] then
    return 'смайлик ' .. SMILES[key]
  end
  local bare = raw:match('^:(.*):$') or raw:match('^:(.*)$')
  if bare then
    if bare == '' or #bare > 24 or not bare:match('^[%w_%-%.%+]+$') then
      return nil
    end
    local bk = bare:lower()
    if SMILES[bk] then
      return 'смайлик ' .. SMILES[bk]
    end
    if BB[bk] then
      return 'BB-код: ' .. BB[bk]
    end
    return 'смайлик ' .. bare
  end
  if not raw:match('^[%w_%-%.%+]+$') then
    return nil
  end
  if not blank(tooltip) then
    return nil
  end
  if SMILES[key] then
    return 'смайлик ' .. SMILES[key]
  end
  if BB[key] then
    return 'BB-код: ' .. BB[key]
  end
  return nil
end

-- Первый текст внутри узла: свой или у ближайших детей, не глубже двух уровней.
local function firstTextNode(node, depth)
  if node == nil then
    return nil
  end
  local t = node.text
  if type(t) == 'string' and not blank(t) then
    return node
  end
  if depth ~= nil and depth > 1 then
    return nil
  end
  for _, child in ipairs(node:children() or {}) do
    local found = firstTextNode(child, (depth or 0) + 1)
    if found then
      return found
    end
  end
  return nil
end

local function firstText(node, depth)
  local found = firstTextNode(node, depth)
  if found == nil then
    return nil
  end
  return trim(found.text)
end

-- Начало сообщения для подписи шапки: первые слова текста, не больше 64 знаков.
local function opening(s)
  if s == nil then
    return nil
  end
  local flat = s:gsub('[\r\n]+', ' '):gsub('%s+', ' ')
  local words = {}
  local total = 0
  for w in flat:gmatch('%S+') do
    total = total + #w + 1
    words[#words + 1] = w
    if total > 64 then
      break
    end
  end
  if #words == 0 then
    return nil
  end
  return table.concat(words, ' ')
end

-- Шапка поста: ник, степень, дата и начало текста одним дыханием. Возвращает
-- подпись и ключ сообщения (ник и дата), по которому переход понимает, что
-- это уже было.
local headerCache = {}
local function headerInfo(item)
  local nick = trim(item.contentDescription or '')
  if nick == '' then
    return nil, nil
  end
  local header = item:parent()
  if header == nil then
    return 'Сообщение ' .. nick, nick .. '|'
  end
  local meta = {}
  local date = nil
  for _, sib in ipairs(header:children() or {}) do
    local t = sib.text
    if type(t) == 'string' and not blank(t) then
      local v = trim(t)
      meta[#meta + 1] = v
      if v:match('%d%d%.%d%d%.%d%d') then
        date = v
      end
    end
  end
  local key = nick .. '|' .. (date or '')
  local hit = headerCache[key]
  if hit and sf.clock() - hit.at < 15000 then
    return hit.text, key
  end
  local block = header:parent()
  local start = nil
  if block then
    for _, sib in ipairs(block:children() or {}) do
      if sib ~= header then
        start = opening(firstText(sib, 1))
        if start then
          break
        end
      end
    end
  end
  local parts = { 'Сообщение ' .. nick }
  for _, t in ipairs(meta) do
    parts[#parts + 1] = t
  end
  if start then
    parts[#parts + 1] = 'начинается: ' .. start
  end
  local text = table.concat(parts, ', ')
  headerCache = { [key] = { at = sf.clock(), text = text } }
  return text, key
end

-- Метка прыжка: один следующий фокус озвучивается текстом всего сообщения.
-- Объявлена до хуков, чтобы onFocus видел её, а не одноимённую глобальную.
local readWhole = nil

sf.onFocus(function(item)
  if item == nil then
    return nil
  end
  local id = idOf(item)
  local text = item.text
  local desc = item.contentDescription

  -- Сразу после прыжка: вместо одной строки читаем всё сообщение.
  if readWhole ~= nil then
    local whole = readWhole
    readWhole = nil
    if sf.clock() - whole.at < 800 then
      return whole.text
    end
  end

  -- Шапка сообщения: ник, степень, дата и начало текста. По ней же и прыгаем.
  if type(item.tooltip) == 'string' and item.tooltip:find('Меню пользователя', 1, true)
      and desc and not blank(desc) then
    local text = headerInfo(item)
    return text
  end

  -- Поля поиска: назвать, о чём поле, и добавить его значение.
  local prefix = id and SPINNERS[id]
  if prefix then
    local value = desc or text
    if value == nil or blank(value) then
      local kids = item:children()
      local first = kids and kids[1]
      value = first and (first.text or first.contentDescription)
    end
    if value and not blank(value) then
      return prefix .. ': ' .. trim(value)
    end
    return prefix
  end

  -- Номер страницы «692/693» в заголовке темы.
  if type(text) == 'string' then
    local a, b = trim(text):match('^(%d+)/(%d+)$')
    if a then
      return 'Страница ' .. a .. ' из ' .. b
    end
  end

  -- Профиль в заголовке подписан только ником: добавим слово «профиль».
  if id == 'menu_item_profile' or id == 'userNick' then
    local nick = desc or text
    if nick and not blank(nick) then
      return 'Профиль ' .. trim(nick)
    end
  end

  -- Смайлы и BB-коды, названные служебными кодами.
  if item.clickable then
    local name = codeName(desc, item.tooltip) or codeName(text, item.tooltip)
    if name then
      return name
    end

    -- Аватар автора в шапке поста: кликабельная TextView без текста и подписи.
    if id == nil and item.className == 'android.widget.TextView'
        and blank(text) and blank(desc) then
      return 'Профиль автора сообщения'
    end

    -- Стрелки сообщений без идентификаторов: подписать по положению.
    if item.className == 'android.widget.ImageButton' and id == nil
        and blank(desc) and blank(text) then
      local b = item.bounds
      if b and b.right > b.left and (b.right - b.left) < 400 then
        if b.left < 230 then
          return 'Предыдущее сообщение'
        elseif b.left < 500 then
          return 'Следующее сообщение'
        end
      end
    end
  end

  -- Узлы-пробелы между смайлами: молчать. Поле ввода с пробелом не трогаем.
  if type(text) == 'string' and text ~= '' and blank(text) and blank(desc)
      and blank(item.hint) and blank(item.tooltip)
      and not item.clickable and not item.editable then
    return false
  end

  return nil
end)

-- Переход по сообщениям темы. Внутри WebView SandFly сам прокручивает страницу
-- только к элементам самой страницы, ссылки и заголовки h1-h6, а шапка поста
-- таким элементом не является, поэтому прокручиваем сами: сначала ищем следующее
-- сообщение на экране, если его нет крутим страницу и ищем снова.
local POST_QUERY = { field = 'tooltip', matches = '^Меню пользователя$' }

local function webview()
  return sf.screen.find({ className = 'android.webkit.WebView', scrollable = true })
end

-- Шапки, у которых настоящие границы: остальные ещё не разложены браузером.
local function headers()
  local out = {}
  for _, n in ipairs(sf.screen.findAll(POST_QUERY, 80) or {}) do
    local b = n.bounds
    if b and b.bottom > b.top then
      local _, key = headerInfo(n)
      out[#out + 1] = { node = n, top = b.top, key = key }
    end
  end
  table.sort(out, function(a, b) return a.top < b.top end)
  return out
end

local function pick(list, top, key, forward)
  if forward then
    for _, h in ipairs(list) do
      if h.top > top + 40 and h.key ~= key then
        return h
      end
    end
  else
    for i = #list, 1, -1 do
      local h = list[i]
      if h.top < top - 40 and h.key ~= key then
        return h
      end
    end
  end
  return nil
end

local function firstOther(list, key, forward)
  if forward then
    for _, h in ipairs(list) do
      if h.key ~= key then
        return h
      end
    end
    return nil
  end
  for i = #list, 1, -1 do
    local h = list[i]
    if h.key ~= key then
      return h
    end
  end
  return nil
end

-- Какое сообщение сейчас под фокусом: его ключ, чтобы не прыгнуть на него же.
local function currentKey(focused, top)
  if focused == nil then
    return ''
  end
  if type(focused.tooltip) == 'string'
      and focused.tooltip:find('Меню пользователя', 1, true) then
    local _, key = headerInfo(focused)
    return key or ''
  end
  local last = ''
  for _, h in ipairs(headers()) do
    if h.top <= top + 40 then
      last = h.key or ''
    end
  end
  return last
end

local function samePage(a, b)
  if #a ~= #b then
    return false
  end
  for i, h in ipairs(a) do
    if b[i].top ~= h.top or b[i].key ~= h.key then
      return false
    end
  end
  return true
end

-- Текст сообщения целиком собирается здесь, а метку readWhole читает onFocus выше.
local NOISE_TEXT = {
  ['НИК'] = true, ['ЦИТАТА'] = true, ['ПЛОХО'] = true, ['ХОРОШО'] = true,
  ['ОТВЕТИТЬ'] = true, ['ВЫБОР'] = true, ['МЕНЮ'] = true, ['SPOILER'] = true,
  ['Цитата'] = true, ['Меню'] = true, ['Перейти к сообщению'] = true,
  ['Открыть свой профиль'] = true, ['Написать ответ'] = true,
}
local NOISE_TIP = {
  ['Цитата'] = true, ['Хорошо'] = true, ['Плохо'] = true, ['Меню'] = true,
  ['Репутация'] = true, ['Выбрать страницу'] = true, ['Меню пользователя'] = true,
  ['Спойлер'] = true, ['Прикрепленный файл'] = true,
}

local function noise(item)
  if type(item.tooltip) == 'string' and NOISE_TIP[trim(item.tooltip)] then
    return true
  end
  if type(item.contentDescription) == 'string' and NOISE_TEXT[trim(item.contentDescription):upper()] then
    return true
  end
  if type(item.text) == 'string' and NOISE_TEXT[trim(item.text):upper()] then
    return true
  end
  return false
end

-- Первый текстовый блок тела сообщения: идём к соседям строки шапки, сама
-- шапка (ник, степень, дата) для прыжка не цель. Кавычка 4PDA рисует отдельным
-- текстом строку автора («dullish», «X @ 5.12.26, 22:34») — её пропускаем:
-- приземляемся на первую строку самого текста, а не на цитируемый ник.
-- Строку кнопок (НИК, ЦИТАТА, ПЛОХО, ХОРОШО) тоже пропускаем: она не текст.

local function isNoiseText(s)
  if s == nil then
    return false
  end
  local t = trim(s)
  if t == '' or t == '↵' or NOISE_TEXT[t:upper()] then
    return true
  end
  -- строки только из знаков препинания (4PDA рисует кавычки цитат отдельными
  -- узлами) сообщением не считаются: в них садиться нельзя
  if not t:match('%w') and not t:match('[\208-\211]') then
    return true
  end
  return false
end

local function quoteArrow(node, depth)
  if node == nil or depth > 5 then
    return false
  end
  local d = node.contentDescription
  if type(d) == 'string' and trim(d) == 'Перейти к сообщению' then
    return true
  end
  for _, k in ipairs(node:children() or {}) do
    if quoteArrow(k, depth + 1) then
      return true
    end
  end
  return false
end

local function actionRow(node)
  for _, k in ipairs(node:children() or {}) do
    local d = k.contentDescription
    if type(d) == 'string' and NOISE_TEXT[trim(d):upper()] then
      return true
    end
  end
  return false
end

-- Первый осмысленный текст в блоке; в цитате первый текст — строка автора,
-- её пропускаем и берём следующий.
local function collectFirst(node, depth, inQuote, st)
  if node == nil or depth > 5 then
    return nil
  end
  local t = node.text
  if type(t) == 'string' and not isNoiseText(t) then
    if inQuote and not st.skipped then
      st.skipped = true
    else
      return node
    end
  end
  for _, k in ipairs(node:children() or {}) do
    local f = collectFirst(k, depth + 1, inQuote, st)
    if f then
      return f
    end
  end
  return nil
end

local function firstBodyText(node, depth)
  if node == nil or depth > 4 then
    return nil
  end
  if quoteArrow(node, 0) then
    return collectFirst(node, 0, true, { skipped = false })
  end
  local t = node.text
  if type(t) == 'string' and not isNoiseText(t) and not noise(node) then
    return node
  end
  for _, k in ipairs(node:children() or {}) do
    local f = firstBodyText(k, depth + 1)
    if f then
      return f
    end
  end
  return nil
end

local function bodyNode(headerNode)
  local row = headerNode and headerNode:parent()
  local post = row and row:parent()
  if post == nil then
    return nil
  end
  for _, sib in ipairs(post:children() or {}) do
    if sib ~= row and not actionRow(sib) then
      local found = firstBodyText(sib, 0)
      if found then
        return found
      end
    end
  end
  return nil
end

local function collectText(item, out, depth)
  if item == nil or depth > 4 or #out >= 40 then
    return
  end
  if not noise(item) then
    local t = item.text
    local d = item.contentDescription
    if type(t) == 'string' and not blank(t) then
      out[#out + 1] = trim(t)
    elseif type(d) == 'string' and not blank(d) then
      out[#out + 1] = trim(d)
    end
  end
  for _, kid in ipairs(item:children() or {}) do
    collectText(kid, out, depth + 1)
  end
end

-- Весь текст сообщения: всё, что лежит в контейнере поста, кроме строки шапки.
local function postText(post, row)
  if post == nil then
    return nil
  end
  local out = {}
  for _, kid in ipairs(post:children() or {}) do
    if kid ~= row then
      collectText(kid, out, 0)
    end
  end
  if #out == 0 then
    return nil
  end
  local text = table.concat(out, ' '):gsub('[\r\n]+', ' '):gsub('%s+', ' ')
  text = trim(text)
  if #text == 0 then
    return nil
  end
  if #text > 3000 then
    local cut = text:sub(1, 3000):match('^(.-)%s+%S*$') or text:sub(1, 3000)
    text = trim(cut) .. '. Дальше листай свайпом.'
  end
  return text
end

local function focusPost(target)
  local header = target.node
  local row = header and header:parent()
  local post = row and row:parent()
  local body = bodyNode(header)
  if body == nil then
    header:focus()
    return
  end
  local text = postText(post, row)
  if text == nil then
    body:focus()
    return
  end
  readWhole = { text = text, at = sf.clock() }
  body:focus()
  -- Если хук фокуса не успел сработать (речь идёт без скрипта), читаем сами.
  if readWhole ~= nil then
    readWhole = nil
    sf.speak(text, { interrupt = true })
  end
end

-- Листание страницы на экран. Родная команда читалки сама выбирает, что крутить
-- (WebView в теме, список тем, список форумов), и сама говорит на краю. Если
-- её запустить не удалось, крутим страницу форума напрямую; если и так не
-- выходит, говорим куда упёрлись.
-- Номер страницы в заголовке темы («698/698»). После листания называем одним
-- числом: по нему видно, что переход точно случился и на какой странице ты.
local function speakPageNum()
  local n = sf.screen.find({ field = 'text', matches = '^[0-9]+/[0-9]+$' })
  local t = n and n.text
  if type(t) ~= 'string' then
    return
  end
  local a = trim(t):match('^(%d+)/')
  if a then
    sf.speak(a, { interrupt = true })
  end
end

local function pageScroll(forward)
  local id = forward and 'SCROLL_FORWARD' or 'SCROLL_BACK'
  local ok, ran = pcall(sf.commands.run, id)
  if ok and ran then
    sf.log.info('страница ' .. (forward and 'вперёд' or 'назад') .. ': читалкой')
    speakPageNum()
    return true
  end
  local view = webview()
  if view then
    local moved = false
    pcall(function()
      moved = view:perform(forward and 'scrollForward' or 'scrollBackward')
    end)
    if moved then
      sf.log.info('страница ' .. (forward and 'вперёд' or 'назад') .. ': страницей форума')
      speakPageNum()
      return true
    end
  end
  sf.log.info('страница ' .. (forward and 'вперёд' or 'назад') .. ': упёрлись')
  sf.speak(forward and 'Дальше страница не листается' or 'Назад страница не листается',
    { interrupt = false })
  return true
end

-- Приземление в начало тела сообщения: первая текстовая строка после шапки.
-- Шапку (ник, степень, дату) не читаем: фокус ставим сразу на текст, остальное
-- пользователь досмотрит стрелками.
local function focusBody(target)
  local header = target.node
  local body = bodyNode(header)
  if body == nil then
    -- тело ещё не разложено браузером: встаём на шапку, молчать хуже
    header:focus()
    return
  end
  local b = body.bounds
  if b and b.top >= b.bottom then
    pcall(function() body:perform('showOnScreen') end)
  end
  body:focus()
  local t = trim(body.text or '')
  if #t > 40 then
    t = t:sub(1, 40)
  end
  sf.log.info('прыжок: встал на «' .. t .. '»')
end

-- Общий поиск следующего сообщения: mode='whole' читает сообщение целиком,
-- mode='body' ставит фокус на первую строку тела. Ждать между прокрутками
-- нельзя: сон внутри команды на устройстве не спит, поэтому прокрутка идёт
-- шагами по одному экрану с проверкой в таймере, как в других скриптах.
local function jumpTo(forward, mode)
  local view = webview()
  if view == nil then
    sf.speak('Это не страница форума', { interrupt = false })
    return true
  end
  local focused = sf.screen.focused()
  local bounds = focused and focused.bounds
  local top = (bounds and bounds.top) or (forward and -100000 or 1000000)
  local key = currentKey(focused, top)
  local land = mode == 'body' and focusBody or focusPost
  local cur = headers()
  local tries = 0
  local edge = forward and 'Ниже сообщений нет' or 'Выше сообщений нет'
  local attempt
  attempt = function()
    local target = pick(cur, top, key, forward)
    if target == nil and tries > 0 then
      target = firstOther(cur, key, forward)
    end
    if target then
      land(target)
      sf.log.info('прыжок ' .. (forward and 'вперёд' or 'назад') .. ' по ' .. mode)
      return
    end
    if tries >= 8 then
      sf.speak(edge, { interrupt = false })
      return
    end
    tries = tries + 1
    view:perform(forward and 'scrollForward' or 'scrollBackward')
    sf.setTimeout(function()
      local again = headers()
      -- страница не двинулась: упёрлись в край
      if samePage(cur, again) then
        sf.speak(edge, { interrupt = false })
        return
      end
      cur = again
      attempt()
    end, 300)
  end
  attempt()
  return true
end

-- Регистрация через pcall: пока манифест в списке не обновлён, новых команд в
-- нём нет, и незащищённая регистрация выключила бы весь скрипт.
local function onCmd(id, fn)
  local ok, err = pcall(sf.onCommand, id, fn)
  if not ok then
    sf.log.warn('команда ' .. id .. ' не зарегистрирована: ' .. tostring(err))
  end
end

onCmd('post', function(event)
  return jumpTo(event.direction ~= 'previous', 'whole')
end)
onCmd('pgnext', function()
  return pageScroll(true)
end)
onCmd('pgprev', function()
  return pageScroll(false)
end)
onCmd('bodynext', function()
  return jumpTo(true, 'body')
end)
onCmd('bodyprev', function()
  return jumpTo(false, 'body')
end)

EXPORT = { manifest = manifest, codeName = codeName, idOf = idOf, blank = blank }
