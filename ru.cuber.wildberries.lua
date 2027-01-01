-- Wildberries: чистый каталог и карточка для SandFly
-- 0.3: добавлена карточка товара (элементы и фото остаются, мусор заглушается).
local manifest = {
  id = 'ru.cuber.wildberries',
  name = 'Wildberries',
  author = 'Cuber',
  version = '0.46',
  description = 'Подгонка под WB 7.9: карточка товара одним элементом, порядок выдачи: обычная цена → название → всё остальное. Ход по товарам в 0.40 сделан заново и быстро: свайп вниз и вверх привязаны к командам «Товар вперёд» и «Товар назад» прямо в манифесте, а не через управление чтения, поэтому их больше не перехватывает ни «Запоминать управление чтения в каждом приложении», ни ручной выбор другого управления. Шаг смотрит только номер в имени карточки (WB называет их productCardGrid_0, productCardGrid_1 и дальше по порядку) и переставляет фокус на соседний номер — три обращения к дереву вместо обхода всего экрана. Если следующей карточки на экране нет или она обрезана, жест отдаётся читалке, и список прокручивает само приложение. Через меню WB можно выключить ход («Ход по товарам») и включить обратно. В 0.45–0.46 карточка товара: когда тапаешь кружок варианта (цвета или размера), читалка сама произносит сначала цену этого варианта, потом его наименование (заголовок товара — у WB каждый вариант это отдельный артикул). Выбор ловится по переклейке кольца _selected через смену экрана (Compose событие клика не присылает); цену ищём в itemPriceText и в подписи «Цена товара», а на распродаже — в wbWalletPriceText, игнорируя зачёркнутую «без скидки». Пауза сведена к минимуму, какой позволяют SandFly и загрузка WB. Кружки цветов и размеров названы, корзина подписана, валюта byn.',
  minApiVersion = 6,
  testedApiVersion = 6,
  apps = 'com.wildberries.ru',
  permissions = { 'screen', 'speech', 'input', 'actions', 'java' },

  commands = {
    -- В 0.43 привязку жестов из манифеста убрано (06.12 00:28): свайпы
    -- назначает сам пользователь. Команды при этом видны в SandFly → Команды → Скрипты как
    -- «Wildberries: Товар вперёд» и «Wildberries: Товар назад», там и назначаются;
    -- назначение хранится в настройках и переживает обновление скрипта.
    -- Направления для справки (замер журнала 05.12 20:30): свайп вниз = следующий
    -- элемент, свайп вверх = предыдущий.
    { id = 'next', title = 'Товар вперёд' },
    { id = 'prev', title = 'Товар назад' },
    -- Пункт «Ход по товарам» в списке управлений чтения убран в 0.42 по пожеланию
    -- (05.12 23:21): выбор управления для хода ничего не решает, а лишняя
    -- строчка только путала.
    { id = 'walk', title = 'Ход по товарам: вкл/выкл', menu = true },
    { id = 'autoswitch', title = 'Вернуть автосмену режима', menu = true },
  },

  rules = {
    -- ===== Мусор в карточках списков: скрываем совсем =====
    { id = 'pagerIndicatorTag', hide = 'all' },      -- точки-кружки карусели фото
    { id = 'priceIconImage', hide = true },          -- иконка валюты
    { id = 'ratingAndFeedbackIconTag', hide = true },-- звёздочка рейтинга
    { id = 'ratingAndFeedbackCount', hide = true },  -- повтор "4,9 • 11 041 оценка"
    { id = 'addToPostponedImage', silence = true },  -- иконка отложенных не болтает отдельно
    { id = 'wbWalletPriceIcon', hide = true },       -- кошелёк-иконка в карточке
    { id = 'supplierRatingIcon', hide = true },      -- звёздочка рейтинга продавца

    -- ===== Карточка товара в списке = один элемент =====
    -- WB 7.9 (замер 05.12 20:30): карточка называется productCardGrid_N на выдаче
    -- поиска, productCardGridRedesign_N на главной и productCard_N в старой
    -- разметке; номер — место товара в списке. Обёртки списка —
    -- productCardRootContent и productCardContentList — номера не имеют, и в
    -- правило они больше не попадают: прежнее '^productCar' с условием
    -- «кликабельно» на одних экранах брал обёртку (целый список становился одним
    -- элементом, и читалка сваливалась на него вместо товара), а на других не
    -- брала саму карточку, потому что WB помечает её кликабельной не всегда.
    {
      match = { matches = '^productCard(Grid|GridRedesign)?_?[0-9]+$', field = 'id' },
      group = true,
      read = {
        -- Порядок выдачи по пожеланию (21.11.2026): сначала обычная цена, сразу
        -- за ней название, и только потом всё остальное.
        { from = { id = 'currentPriceText' } },
        { from = { id = 'productNameText' } },
        { before = 'вместо', from = { id = 'previousPriceText' } },
        { from = { id = 'productBrandText' } },
        { from = { id = 'ratingAndFeedbackRawTag' } },
        { before = 'скидка', from = { matches = '^[-–]?\\d+\\s?%$', field = 'text' } },
      },
      buttonActions = true,
      skipButtons = { 'Изображение товара' },
      activate = { matches = '^productCard(Grid|GridRedesign)?_?[0-9]+$', field = 'id' },
    },
    {
      match = { clickable = true, inside = { id = 'toCartWithDeliveryButton' } },
      label = 'Добавить в корзину',
      role = 'button',
    },

    -- ===== Страница карточки товара: ничего интерактивного не прячем =====
    -- Декоративные значки без смысла:
    { match = { contentDescription = 'Badge icon' }, hide = true },
    { match = { contentDescription = 'ПОДРОБНЕЕ', inside = { id = 'wbClubDiscountTag' } }, hide = true },

    -- Цену кошелька подписываем, чтобы было ясно, что это за число:
    { id = 'wbWalletPriceTag', label = 'Цена с кошелька WB' },

    -- Рейтинг и вопросы на карточке: из двух кусков в один, порядок нормальный:
    {
      id = 'rating',
      group = true,
      read = {
        { before = 'рейтинг', from = { matches = '^[\\d.,]+$' } },
        { from = { id = 'ratingValuationCount' } },
      },
    },
    {
      id = 'questions',
      group = true,
      read = {
        { from = { id = 'questionsIconWithText' } },
        { from = { id = 'questionsText' } },
      },
    },

    -- Продавец одной строкой: имя, слово «Продавец», рейтинг.
    {
      id = 'supplierInfo',
      group = true,
    },

    -- ===== Корзина: всё остаётся, но получает внятные имена =====
    { id = 'productQuantityDecrement', label = 'Уменьшить количество', role = 'button' },
    { id = 'productQuantityIncrement', label = 'Увеличить количество', role = 'button' },
    { id = 'productMenu', label = 'Меню позиции', role = 'button' },
    { id = 'selectCheckBox', label = 'Выбрать позицию' },
    { id = 'productWalletIcon', hide = true },      -- иконка кошелька в цене
    { id = 'productOriginalGoodIcon', silence = true },

    -- ===== Профиль =====
    -- Баннер акции: внешний блок уже назван, внутренний безымянный дубль прячем.
    { match = { clickable = true, inside = { matches = '^bannerImage', field = 'id' } }, hide = true },

    -- ===== Отзывы и вопросы =====
    -- Фото в карточке отзыва названо по-английски служебным именем.
    { match = { contentDescription = 'Product to Rate image' }, label = 'Фото товара' },
    -- Счётчик ответов на вопрос: "Comments number" по-английски.
    { match = { contentDescription = 'Comments number' }, label = 'Ответы' },

    -- ===== Заказы и возвраты =====
    { match = { contentDescription = 'Banner icon' }, hide = true },   -- значок баннера «Частые вопросы»
  },

  navigation = {
    -- Перемотку «товар» убрал (0.30): она искала цель обходом дерева и ждала
    -- остановки прокрутки, поэтому ход был медленный. Вместо неё — управление
    -- чтения «Ход по товарам» в commands ниже (быстрый, как в Э-доставке).
    -- Кружки вариантов на карточке (цвета, а у товаров без цвета — комплектация
    -- или вкус; как метки colorItem у другого диктора):
    { title = 'вариант', match = { matches = '^colorItem', field = 'id', kind = 'clickable' } },
    -- Позиции корзины:
    { title = 'позиция', match = { matches = '^productItem', field = 'id' } },
  },
}

-- WB 7.9 (дерево 25.11): кружки цветов colorItem_N и плитки размеров
-- sizeItem_N теперь пустые кликабельные узлы с двумя безымянными детьми, и
-- фильтр фокуса SandFly пропускает узел, которому нечего сказать
-- (AccessibilityNodeInfoUtils.shouldFocusNode). Правило group=true делает узел
-- группой — такие фильтрует по видимости, а не по содержимому, — и фокус на
-- них снова встаёт. Имя даёт хук onFocus ниже. Правила из sf.rules.add
-- применяются сразу при загрузке скрипта и не требуют переустановки манифеста.
sf.rules.add({ match = { matches = '^colorItem_[0-9]+', field = 'id' }, group = true })
sf.rules.add({ match = { matches = '^sizeItem_[0-9]+', field = 'id' }, group = true })
-- Оформление заказа (дерево 25.11): переключатель «Частями» и плитки способов
-- оплаты — безымянные чекбоксы, и фокус на них не вставал, как на кружках
-- (нечего сказать). group=true ставит их в обход; имена даёт onFocus: у
-- «Частями» подсказка в соседних строках того же блока, у плиток — родитель
-- скроллируется. Внутри `inside` ловит только предков, поэтому имя не
-- правилом, а кодом.
sf.rules.add({ match = { className = 'View', checkable = true }, group = true })
-- То же правило, что в манифесте выше, добавленное кодом — и это не копия, а
-- главная его замена. По документации API v8 (docs/scripting.md, раздел Rules):
-- «In a script, rules from sf.rules.add come before the rules of the manifest»,
-- а при совпадении нескольких правил первое, задавшее поле, выигрывает. Значит
-- правилом, добавленным кодом, можно ПЕРЕПИСАТЬ и read, и group у манифестного
-- правила 0.31, не открывая окно импорта. Старое правило требует, чтобы WB сама
-- пометила карточку кликабельной; в 7.9 на одних блоках она это делает, на других
-- нет, и карточка тогда читается кусками — «Изображение товара, 422,69, –28%,
-- Умная колонка Станция Мини 3 Про, 5,0» вместо нормальной одной фразы.
local wbCardRule = {
  match = { matches = '^productCard(Grid|GridRedesign)?_?[0-9]+$', field = 'id' },
  group = true,
  read = {
    { from = { id = 'currentPriceText' } },
    { from = { id = 'productNameText' } },
    { before = 'вместо', from = { id = 'previousPriceText' } },
    { from = { id = 'productBrandText' } },
    { from = { id = 'ratingAndFeedbackRawTag' } },
    { before = 'скидка', from = { matches = '^[-–]?\\d+\\s?%$', field = 'text' } },
  },
  buttonActions = true,
  skipButtons = { 'Изображение товара' },
}
-- Ошибку загрузки правила переживаем тихо: без неё остаётся хотя бы склейка карточки.
if not pcall(sf.rules.add, wbCardRule) then
  wbCardRule.buttonActions, wbCardRule.skipButtons, wbCardRule.read = nil, nil, nil
  pcall(sf.rules.add, wbCardRule)
end

-- 1) Цены WB рисуют значок валюты спецсимволом — меняем на внятное "byn".
--    Замер журнала 05.12 21:45: WB 7.9 на главной печатает НОВЫЙ значок U+20C5
--    (⃅) вместо прежнего ƃ (U+0183): из 25 фраз со ценой 19 идут с новым.
--    Замена шла только по старому, поэтому цена звучала без валюты.
-- 2) Длинные описания рейтинга сокращаем до "4,9, отзывов 1561".
-- 3) В корзине три числа подряд неразличимы — подписываем по позиции.
-- 4) В названиях попадается битый эмодзи "" (U+FFFD) — убираем.
-- 5) Порядок выдачи: обычная цена, название, всё остальное (пожелание,
--    21.11.2026) — и в поиске, и в корзине.

-- Кусок-цена после замены валюты: цифры, разделители и «byn». Буквы «b», «y»,
-- «n» в класс не входят, поэтому жадный шаблон не склеивает две цены в одну.
local PRICE = '%d[%d%s.,\194\160]*byn'

-- Вырезает цены, которые идут подряд в начале фразы, и ставит их по-новому:
-- обычная цена, потом название со всем хвостом, потом остальные цены.
-- cart=true подписывает цены словами «с кошелька», «цена», «раньше» — в
-- корзине порядок чисел в строке всегда кошелёк → обычная → зачёркнутая.
-- Возвращает nil, если переставлять нечего (цен нет или нет названия).
local function reorder(text, cart)
  local prices, rest = {}, text
  while true do
    local m = rest:match('^' .. PRICE)
    if not m then
      break
    end
    prices[#prices + 1] = m
    rest = rest:sub(#m + 1):gsub('^%s*,%s*', '')
  end
  if #prices == 0 or rest == '' then
    return nil
  end

  local labels
  if not cart then
    labels = {}
  elseif #prices >= 3 then
    labels = { 'с кошелька ', 'цена ', 'раньше ' }
  else
    labels = { 'цена ', 'раньше ' }
  end
  for i = 1, #prices do
    labels[i] = (labels[i] or '') .. prices[i]
  end

  -- Обычная цена: вторая из трёх (первая — кошелёк), иначе первая.
  local regular = (#prices >= 3 and cart) and 2 or 1
  local parts = { labels[regular], rest }
  for i = 1, #prices do
    if i ~= regular then
      parts[#parts + 1] = labels[i]
    end
  end
  return table.concat(parts, ', ')
end

-- Плитки «Сразу»/«При получении»: WB не отдаёт в дереву, какая выбрана, —
-- рамка только нарисована. Снимок экрана умеет делать сам SandFly (java),
-- у выбранной плитки ищем фиолетовую рамку. Хук onFocus ждать не умеет,
-- поэтому снимок делает отдельная задача, а хук берёт готовое из кэша.
local paySel, payDirty = {}, false
local function takeShotSync(timeoutMs)
  local done = nil
  local ok = pcall(function()
    local AccessibilityService = java.import('android.accessibilityservice.AccessibilityService')
    local Bitmap = java.import('android.graphics.Bitmap')
    local svc = AccessibilityService.getInstance()
    if not svc then
      return
    end
    local callback = java.proxy(AccessibilityService.TakeScreenshotCallback, {
      onSuccess = function(self, result)
        local buffer = result:getHardwareBuffer()
        if buffer then
          local bitmap = Bitmap.wrapHardwareBuffer(buffer, result:getColorSpace())
          if bitmap then
            done = bitmap:copy(Bitmap.Config.ARGB_8888, false)
            bitmap:recycle()
          end
          buffer:close()
        end
      end,
      onFailure = function(self, code)
      end,
    })
    svc:takeScreenshot(0, svc:getMainExecutor(), callback)
  end)
  if not ok then
    return nil
  end
  local waited = 0
  while not done and waited < (timeoutMs or 1600) do
    sf.sleep(50)
    waited = waited + 50
  end
  return done
end
-- Есть ли вдоль верхнего края плитки фиолетовые пиксели (цвет выделения WB).
local function frameSelected(bitmap, b)
  if not bitmap or not b then
    return nil
  end
  local hits = 0
  for dy = 2, 8, 2 do
    for x = b.left + 12, b.right - 12, 12 do
      local ok, c = pcall(function() return bitmap:getPixel(x, b.top + dy) end)
      if ok and c then
        local r = (c >> 16) & 255
        local g = (c >> 8) & 255
        local bl = c & 255
        if r > 80 and bl > 120 and g + 30 < r and g + 40 < bl then
          hits = hits + 1
        end
      end
    end
  end
  return hits >= 3
end
-- Один проход: найти обе плитки по надписям, померить рамки, запомнить выбор.
-- Снимаем дважды: WB дорисовывает рамку с задержкой после тапа.
local function refreshPayment()
  local bitmap = takeShotSync(1600)
  if not bitmap then
    return
  end
  local sel = {}
  for _, name in ipairs({ 'Сразу', 'При получении' }) do
    local label = sf.screen.find({ text = name })
    local holder = label and label:parent()
    sel[name] = frameSelected(bitmap, holder and holder.bounds)
  end
  bitmap:recycle()
  paySel = sel
  if sel['Сразу'] == sel['При получении'] then
    -- обе или ни одной — скорее всего рамка ещё не дорисовалась
    sf.sleep(500)
    local again = takeShotSync(1200)
    if again then
      for _, name in ipairs({ 'Сразу', 'При получении' }) do
        local label = sf.screen.find({ text = name })
        local holder = label and label:parent()
        sel[name] = frameSelected(again, holder and holder.bounds)
      end
      again:recycle()
      paySel = sel
    end
  end
end
-- Пересъёмка по задаче, но не чаще раза в секунду: листание экрана не должно
-- гонять снимки подряд.
local lastShot = 0
local function rescheduleShot()
  local now = sf.clock()
  if not payDirty or now - lastShot < 1000 then
    return
  end
  lastShot = now
  payDirty = false
  sf.setTimeout(function()
    pcall(refreshPayment)
  end, 350)
end
-- Ключ выбранного варианта и планировщик проверки — определены ниже, после
-- helper'ов варианта (variantName, priceNow). Здесь только forward-объявления,
-- чтобы этот же onContentChange мог их дёргать: хук на изменение экрана и есть
-- тот сигнал, который WB (Compose) реально присылает после тапа по кружку,
-- тогда как событие клика в читалку от Compose не приходит вовсе.
local selKey            -- 'colorItem_2|sizeItem_5' — что выбрано сейчас
local scheduleSelCheck  -- функция-планировщик, присваивается ниже
sf.onContentChange(function(data)
  if data and data.package == 'com.wildberries.ru' then
    rescheduleShot()
    if scheduleSelCheck then scheduleSelCheck() end
  end
end)

-- ===== Имена вариантов: временно выключено (25.11) =====
-- Попытка тянуть card.json с CDN WB в отдельной нити уронила процесс SandFly:
-- нить трогала закрытую скриптовую VM при выгрузке скрипта — гонка, для
-- скринридера недопустимая. Функция имён вернётся только через безопасный
-- путь (sf.fetch с разрешением network или снятие имён из окна «Все
-- варианты»). varNames остаётся пустым — хук тогда просто не добавляет имя.
local varNames = {}
local varPending = false
local function schedulePrefetch()
end
local function nmOfNode(it)
  local kids = nil
  pcall(function() kids = it:children() end)
  if kids then
    for j = 1, #kids do
      local kid = kids[j]
      local nm = kid.id and kid.id:match('BASKET/(%d+)') or nil
      if nm then return nm end
    end
  end
  return nil
end

-- Хук onFocus живёт 30 мс на всю цепочку (иначе SandFly пишет
-- «onFocus exceeded the speech-hook deadline» и проходит озвучку без очистки;
-- в журнале 05.12 20:31:52 такая строка есть). Поэтому всё, что требует поиска
-- по экрану, считается отдельной задачей и хранится здесь короткое время:
-- хук отдаёт то, что уже посчитано, и никогда не ждет.
local wbFast = {}
local function wbCached(key, ttl, fetch)
  local now = sf.clock()
  local hit = wbFast[key]
  if hit and now - hit.at < ttl then
    return hit.v
  end
  if not hit or not hit.busy then
    wbFast[key] = hit or { at = -100000, v = nil }
    local box = wbFast[key]
    box.busy = true
    sf.setTimeout(function()
      local ok, v = pcall(fetch)
      box.busy = false
      if ok then
        box.v = v
        box.at = sf.clock()
      end
    end, 5)
  end
  return hit and hit.v or nil
end

sf.onFocus(function(item, text)
  local out = text or ''
  local id = item and item.id or ''
  -- Чекбоксы оформления заказа: имена из соседних строк (правилом такое не
  -- выразить, inside смотрит только предков). Состояние дописываем сами:
  -- у узела класс View, SandFly по нему роль и галочку не говорит.
  if item and item.checkable then
    local row = item:parent()
    if row and row:find({ text = 'Частями' }) then
      return 'Частями, ' .. (item.checked and 'включено' or 'выключено')
    end
    if row and row.scrollable then
      return 'способ оплаты, ' .. (item.checked and 'выбрано' or 'не выбрано')
    end
    -- Табы «Пункт выдачи»/«Курьер»: подпись лежит текстом внутри самого
    -- переключателя.
    local kids = item:children()
    for i = 1, #kids do
      local t = kids[i].text
      if t and t ~= '' then
        return t .. (item.checked and ', выбрано' or '')
      end
    end
  end
  -- Плитки «Сразу»/«При получении»: кликабельный узел с чекбоксом внутри,
  -- SandFly сам лепит к их фразе слово «Флажок». Меняем на имя и выбор.
  -- Сама WB состояние этих плиток в дереву не отдаёт (галочка — только
  -- картинка), поэтому у выбранной ищем фиолетовую рамку на снимке экрана:
  -- снимок делает сам SandFly через java, как в скрипте Be My Eyes.
  -- Перебирать детей узла можно только здесь, на плитке оплаты: раньше этот
  -- цикл шёл на КАЖДОМ кликабельном узле, а карточка товара кликабельна и
  -- детей у неё десятки — отсюда и просрочка хука в 30 мс.
  local pay = nil
  if out:find('Сразу', 1, true) then
    pay = 'Сразу'
  elseif out:find('При получении', 1, true) then
    pay = 'При получении'
  end
  if pay and item and item.clickable then
    payDirty = true
    local sel = paySel[pay]
    if sel == nil then
      return pay
    end
    return pay .. (sel and ', выбрано' or ', не выбрано')
  end
  -- WB 7.9 (дерево 25.11): кружки colorItem_N — безымянные картинки, WB сняла
  -- с них подписи и на карточке не отдаёт названия (у выбранного название
  -- лежит текстом под рядом). Китайский TalkMan на безымянных узлах читает
  -- служебный id (colorItem_3), это помогает различать кружки.
  -- Делаем то же по-человечески: номер варианта по id (нумерация с единицы,
  -- она сквозная по всем вариантам, не только видимым на экране).
  if id:match('^colorItem_%d+') then
    local n = tonumber(id:match('^colorItem_(%d+)')) + 1
    schedulePrefetch()
    local nm = nmOfNode(item)
    local vname = nm and varNames[nm] or nil
    if id:find('_selected') then
      -- WB пишет название выбранного варианта текстом под рядом кружков
      -- (у кофе «арабика/робуста», у сумок «1 шт.»). Тянем его оттуда:
      -- это первый TextView внутри блока цветов, идущий до кнопки
      -- «Все варианты». Поиск по экрану в хук не влезает, поэтому хук берёт
      -- строку из кэша, а считает её отдельная задача. Если строки нет —
      -- подставляем имя с сервера.
      local t = wbCached('variant', 1500, function()
        local n = sf.screen.find({ className = 'TextView', inside = { id = 'colorsAndSizesBlock' } })
        local s = n and n.text or ''
        if s == '' or s == 'Все варианты' then
          return nil
        end
        return s
      end) or ''
      if t ~= '' then
        return 'вариант ' .. n .. ', выбрано, ' .. t
      end
      if vname then
        return 'вариант ' .. n .. ', выбрано, ' .. vname
      end
      return 'вариант ' .. n .. ', выбрано'
    end
    if vname then
      return 'вариант ' .. n .. ', ' .. vname
    end
    return 'вариант ' .. n
  end
  if id:match('^sizeItem_%d+') then
    local n = tonumber(id:match('^sizeItem_(%d+)')) + 1
    if id:find('_selected') then
      return 'размер ' .. n .. ', выбрано'
    end
    return 'размер ' .. n
  end
  -- Фото карточки: сразу дописываем наименование товара, как это делает
  -- TalkMan одной остановкой. Название берём из заголовка productTitle —
  -- он есть в дереве при любом скролле. (сделано 25.11)
  if out:find('^Фото товара') then
    local t = wbCached('title', 2500, function()
      local ti = sf.screen.find({ id = 'productTitle' })
      return ti and ti.text or ''
    end) or ''
    if t ~= '' then
      return out .. ', ' .. t
    end
  end
  -- Профиль: безымянная кнопка справа от колокольчика открывает меню профиля.
  if out == '' and id == '' then
    local b = item and item.bounds
    if b and b.left >= 1050 and b.top >= 150 and b.bottom <= 360 and (b.right - b.left) >= 150 then
      return 'Меню профиля'
    end
    return
  end
  -- Значок валюты: старый ƃ (байты C6 83) и новый ⃅ (байты E2 83 85).
  if out:find('ƃ', 1, true) then
    out = sf.text.replace(out, 'ƃ', 'byn')
  end
  if out:find('\226\131\133', 1, true) then
    out = out:gsub('\226\131\133', 'byn')
  end
  if id == 'productPriceWithWallet' then
    out = 'с кошелька ' .. out
  elseif id == 'productStrikeThroughPrice' then
    out = 'раньше ' .. out
  elseif id == 'productPrice' then
    out = 'цена ' .. out
  end
  -- WB 7.9: строка корзины — один фокусный узел (productItem_N →
  -- cartFirstProductSnippetBackground), цены внутри с прежними id, но хук про
  -- них уже не спрашивают. Разбираем склеенную фразу: подписываем цены по
  -- позиции и ставим обычную цену с названием вперёд.
  if id == 'cartFirstProductSnippetBackground' then
    local fixed = reorder(out, true)
    if fixed then
      out = fixed
    end
  end
  -- Профиль: кнопка уведомлений читает служебный шаблон "У вас %1$d оповещение".
  if out:find('оповещ', 1, true) or out:find('оповест', 1, true) then
    out = sf.text.replace(out, 'у\\s+вас\\s+%1\\$d\\s+оповещени[еяй]', 'уведомления')
    out = sf.text.replace(out, '%1\\$d', '')
  end
  if out:find('основании', 1, true) then
    out = sf.text.replace(out,
      'оценка товара\\s+([\\d.,]+)\\s+на основании\\s+([\\d\\s]+)\\s+(отзывов|отзыва|оценок|оценки)',
      '$1, отзывов $2')
  end
  out = out:gsub('\239\191\189', '')
  -- Заказы/возвраты: контейнеры кнопок названы служебными словами PRIMARY и SECONDARY.
  if out:find('PRIMARY', 1, true) or out:find('SECONDARY', 1, true) then
    out = out:gsub('PRIMARY', ''):gsub('SECONDARY', '')
    out = out:gsub('^%s+', ''):gsub('%s+$', '')
  end
  -- WB 7.9: если карточку слило само приложение (экран, где правило group не
  -- сработало), чиним порядок по тексту — «Список.» и промо-значки долой,
  -- скидка в конец. Дёшево: только gsub по короткой строке.
  if out:find('Список.', 1, true) then
    local disc = out:match('–%d+%%') or out:match('%-%d+%%')
    out = out:gsub('Список., ', '')
    out = out:gsub('–%d+%%,?%s*', ''):gsub('%-%d+%%,?%s*', '')
    out = out:gsub(', ЧЁРНАЯ ПЯТНИЦА', ''):gsub('ЧЁРНАЯ ПЯТНИЦА, ', '')
    out = out:gsub(', ХОРОШАЯ ЦЕНА', ''):gsub('ХОРОШАЯ ЦЕНА, ', '')
    out = out:gsub(', ТОВАРЫ%-ГЕРОИ', ''):gsub('ТОВАРЫ%-ГЕРОИ, ', '')
    -- И тот же порядок: обычная цена, название, остальное. Скидку вешаем
    -- после, чтобы она осталась в конце.
    local fixed = reorder(out, false)
    if fixed then
      out = fixed
    end
    if disc then out = out .. ', скидка ' .. disc end
    out = out:gsub('^, ', ''):gsub(', , ', ', ')
  end
  if out ~= text then return out end
end)

-- WB 7.9 (сделано 25.11, исправлено 22.12): после тапа по кружку WB молча
-- переклеивает _selected — SandFly пере-подписи не говорит. Ниже helper'ы,
-- которыми пользуется проверка выбора в onContentChange (блок «0.45»).
local function variantName()
  local n = sf.screen.find({ className = 'TextView', inside = { id = 'colorsAndSizesBlock' } })
  local t = n and n.text or ''
  if t == '' or t == 'Все варианты' then
    return nil
  end
  return t
end
-- Актуальная цена карточки: itemPriceText («Цена товара …»), без старой цены
-- и кошелька — сделано 25.11.
local function priceNow()
  local p = sf.screen.find({ id = 'itemPriceText' })
  local t = p and p.text or ''
  return (t:gsub('ƃ', 'byn'):gsub('\226\131\133', 'byn'))
end

-- ===== 0.45: озвучка выбранного варианта по смене выбора, а не по клику =====
-- Прежняя озвучка висела в sf.onClick и молчала: WB на Compose вообще не отдаёт
-- событие клика в читалку (то же, что и на Ozon — проверено), поэтому ветка не
-- запускалась ни разу. Теперь ловим сам итог тапа: WB переклеивает _selected на
-- тапнутый кружок, а за этой переклейкой идёт смена экрана (onContentChange, её
-- Compose присылает). Как только ключ выбранного варианта изменился — говорим
-- наименование варианта (строчка под рядом кружков) и его актуальную цену.
-- Первый замер после входа в карточку только запоминается, чтобы не озвучивать
-- дефолтный выбор; смена товара (по productTitle) тоже инициализирует молча,
-- иначе возврат к другому товару звучал бы как «только что выбранный». У WB id
-- узла в Lua короткий («colorItem_5_selected», дерево 25.11), но запрос field='id'
-- SandFly матчит и с пакетом, и без (docs scripting.md), поэтому якоря
-- '^colorItem_[0-9]+_selected$' безопасны и на полной форме.
local function sidShort(n)
  local s = n and tostring(n.id or '') or ''
  if s:find('/') then s = s:match('/(.*)$') end
  return s
end
-- Что сейчас выбрано в ряду цветов и в ряду размеров одним ключом; nil, если
-- ряда вариантов на экране нет (значит вышли из карточки). В matches — Java
-- регулярка (docs scripting.md), цифры через [0-9], не %d.
local function selectedVariant()
  local col = sf.screen.find({ matches = '^colorItem_[0-9]+_selected$', field = 'id' })
  local siz = sf.screen.find({ matches = '^sizeItem_[0-9]+_selected$', field = 'id' })
  if not col and not siz then
    return nil
  end
  return (col and sidShort(col) or '') .. '|' .. (siz and sidShort(siz) or '')
end
-- Заголовок товара: на WB у каждого варианта свой артикул и своё название, и
-- именно оно и есть «наименование варианта» (нижняя строка блока цветов даёт
-- фасовку вроде «400 мл», а не название). Нужен и для объявления после выбора.
local function titleNow()
  local t = sf.screen.find({ id = 'productTitle' })
  return t and t.text or ''
end
-- Цена варианта. На WB 22.12 основная цена товара переехала: на части карточек
-- её по-прежнему держит itemPriceText (текст или подпись «Цена товара NN,NN»),
-- а на распродажных узла itemPriceText нет вовсе и большая цена стоит в
-- wbWalletPriceText («19,78 ⃅»; рядом itemPriceWithoutDiscountText — зачёркнутая
-- старая, её брать не надо). Порядок поиска: сначала настоящая цена
-- (itemPriceText / подпись «Цена товара» без «без скидки» и «кошелька»), и лишь
-- если её нет — цена кошелька как большая текущая. Значок валюты везде byn.
local function byn(s)
  return (s:gsub('ƃ', 'byn'):gsub('\226\131\133', 'byn'))
end
-- Вытаскивает цену вида «49,90 byn» из строки, где значок валюты уже заменён.
local function grabNumber(s)
  if not s then return nil end
  local t = s:match('([%d][%d%s.,\194\160]*)%s*byn')
  if not t then return nil end
  t = t:gsub('^%s+', ''):gsub('%s+$', '')
  return t ~= '' and (t .. ' byn') or nil
end
local function findPrice()
  -- 1) itemPriceText — прежний основной узел (текст или подпись)
  local n = sf.screen.find({ id = 'itemPriceText' })
  if n then
    local p = grabNumber(byn(n.text or '')) or grabNumber(byn(n.contentDescription or ''))
    if p then return p end
  end
  -- 2) любая подпись «Цена товара NN» без «без скидки» и «кошелька»
  local ok, all = pcall(sf.screen.findAll,
    { matches = 'Цена товара', field = 'contentDescription' }, 12)
  if ok and all then
    for i = 1, #all do
      local d = all[i].contentDescription or ''
      if not d:find('скидк', 1, true) and not d:find('кошел', 1, true) then
        local p = grabNumber(byn(d))
        if p then return p end
      end
    end
  end
  -- 3) цена кошелька как большая текущая (на распродажных карточках без itemPriceText)
  local w = sf.screen.find({ id = 'wbWalletPriceText' })
  if w then
    local p = grabNumber(byn(w.text or '')) or grabNumber(byn(w.contentDescription or ''))
    if p then return p end
  end
  return ''
end
local function announceSelected()
  local name = titleNow()
  local price = findPrice()
  -- WB грузит вариант с сети, и сразу после переклейки кольца строка ещё
  -- старая. Опрашиваем (70 мс) и выходим, как только обе перестали меняться,
  -- но не дольше ~0,14 с: задержка SandFly (200 мс) + выдержка ниже (20 мс) уже
  -- покрывают перерисовку, а тянуть дольше — значит ловить устаревшую цену.
  -- doSelCheck живёт в задаче sf.setTimeout, поэтому sf.sleep здесь допустим
  -- (в хуке onFocus — нет).
  for _ = 1, 2 do
    sf.sleep(70)
    local n2, p2 = titleNow(), findPrice()
    if n2 == name and p2 == price then
      break
    end
    name, price = n2, p2
  end
  -- Порядок по желанию (22.12): сначала цена, потом наименование товара.
  local parts = {}
  if price and price ~= '' then
    parts[#parts + 1] = price
  end
  if name and name ~= '' then
    parts[#parts + 1] = name
  end
  if #parts > 0 then
    sf.speak(table.concat(parts, ', '))
  end
end
local selPending = false
local function doSelCheck()
  selPending = false
  local ok, err = pcall(function()
    local key = selectedVariant()
    if not key then
      -- ряда вариантов нет: вышли из карточки, следующий вход инициализируем молча
      selKey = nil
      return
    end
    if selKey == nil then
      -- первый замер в этой карточке: запоминаем дефолтный выбор молча
      selKey = key
      return
    end
    if key ~= selKey then
      selKey = key
      announceSelected()
    end
  end)
  if not ok then
    sf.log.warn('выбор варианта: ' .. tostring(err))
  end
end
scheduleSelCheck = function()
  if selPending then return end
  selPending = true
  -- SandFly отдаёт onContentChange сам не сразу (около 200 мс после перерисовки),
  -- поэтому большой буфер здесь только плодит задержку: короткий, чтобы успели
  -- доклеиться соседние изменения кадра.
  sf.setTimeout(doSelCheck, 60)
end

-- Кэш устарел (плитку тронули) — переснимаем отдельной задачей, хук сам
-- ждать не умеет. Ставим не чаще раза в секунду.
-- (Второй такой же блок был переписан ниже по тексту и регистрировал ещё один
-- onContentChange — на каждое изменение экрана снимок планировался дважды. Убран.)
sf.onClick(function(data)
  local node = data and data.node
  local id = node and node.id or ''
  -- Тап по плитке оплаты: после него тоже переснимаем (смена рамки).
  if node and node.clickable then
    local kids = node:children()
    for i = 1, #kids do
      local s = kids[i].text
      if s == 'Сразу' or s == 'При получении' then
        payDirty = true
        rescheduleShot()
        break
      end
    end
  end
  -- Флажок «Частями» на оформлении: WB не говорит, что он переключился.
  -- Ждём, пока состояние реально сменится, и называем его сами.
  if node and node.checkable and not node.password then
    local row = node:parent()
    if row and row:find({ text = 'Частями' }) then
      local was = node.checked
      sf.setTimeout(function()
        local ok, err = pcall(function()
          local cur = node:refresh()
          local waited = 0
          while cur and cur.checked == was and waited < 1200 do
            sf.sleep(100)
            waited = waited + 100
            cur = node:refresh()
          end
          if cur and cur.checked ~= was then
            sf.speak('Частями, ' .. (cur.checked and 'включено' or 'выключено'))
          end
        end)
        if not ok then
          sf.log.warn('installments announce: ' .. tostring(err))
        end
      end, 20)
      return
    end
  end
  -- Тап по кружку варианта: сам клик здесь не нужен (от Compose он не приходит,
  -- а прежняя ветка ещё и сверяла «^colorItem» с полным id — ложь). Итог тапа
  -- ловит проверка выбора в onContentChange; здесь лишь пинаем её на случай,
  -- если клик всё же дошёл, чтобы не ждать лишнего изменения экрана.
  if id:find('colorItem', 1, true) or id:find('sizeItem', 1, true) then
    scheduleSelCheck()
  end
end)

-- ======================= 0.40: быстрый ход по товарам =======================
-- Ход по товарам устроен так: скрипт узнаёт, какой товар сейчас под фокусом, и
-- ставит фокус на соседний. Озвучку делает читалка по событию фокуса — это самый
-- быстрый путь, он же тот, которым WB сам ходит по списку.
--
-- Что именно изменилось против 0.31 и почему ход тормозил:
-- 1. Шаг больше не обходит экран. У карточек WB имя содержит их порядок
--    (productCardGrid_56), поэтому соседний товар ищется одним точным запросом, а
--    не полным снимком списка с подъёмом к предкам у каждой карточки. В 0.31 на
--    каждый свайп уходило 200-1300 обращений к дереву и 1-3 секунды; журнал
--    05.12 14:44:02→14:44:05 на три шага — это и было «еле-еле пережёвывает».
--    Команда скрипта живёт 2000 мс: сверх этого SandFly считает вызов прерванным.
-- 2. Список не прокручивается руками скрипта. Если следующего товара на экране нет
--    или он обрезан, жест возвращается читалке, и прокрутку делает приложение —
--    быстро и так, как оно само умеет.
-- 3. Ход привязан к жестам, а не к управлению чтения, поэтому его больше не может
--    отобрать «Запоминать управление чтения в каждом приложении».
-- 4. Карточка товара ищется по номеру в имени, а не по кликабельности или по
--    прокручиваемому предку: обёртки списка productCardRootContent и
--    productCardContentList номера не имеют и в ход не попадают.

-- Диагностика хода: каждая строка шага идёт в журнал скрипта (Экран →
-- «Скрипты» → Wildberries → «Журнал») и в файл под приложением — его читает
-- агент с компьютера. Файл сам укорачивается каждые 200 строк.
local WLOG = '/sdcard/Android/data/io.github.aaron_gh.sandfly/files/wb-walk.log'
local wbIo, wbLines = nil, 0

local function wbLog(...)
  local parts = {}
  for i = 1, select('#', ...) do
    parts[i] = tostring(select(i, ...))
  end
  local line = table.concat(parts, ' ')
  pcall(sf.log.info, 'ход: ' .. line)
  if not java then return end
  if not wbIo then
    local ok, io = pcall(function()
      return { file = java.import('java.io.File'), writer = java.import('java.io.FileWriter') }
    end)
    if not ok then return end
    wbIo = io
  end
  wbLines = wbLines + 1
  local fresh = wbLines % 200 == 1
  pcall(function()
    -- каталог Android/data/<пакет>/files мог ещё не существовать: FileWriter
    -- каталогов не создаёт
    local f = wbIo.file(WLOG)
    local dir = f:getParentFile()
    if dir and not dir:exists() then dir:mkdirs() end
    local w = wbIo.writer(f, not fresh)
    w:write(os.date('%H:%M:%S') .. ' ' .. line .. '\n')
    w:close()
  end)
end

-- Имя узла без пакета: com.wildberries.ru:id/productCardGrid_56 -> productCardGrid_56
local function wbSid(n)
  local id = ''
  pcall(function() id = tostring(n.id or '') end)
  if id:find('/') then id = id:match('/(.*)$') end
  return id
end

-- цепочка предков: имена узлов вверх от карточки, со знаком [s] у прокручиваемых и
-- размером видимой области. Нужна только диагностикой, когда карточек не найдено.
local function wbChain(n)
  local parts = {}
  local cur = n
  for _ = 1, 10 do
    if not cur then break end
    local sc = false
    pcall(function() sc = cur.scrollable end)
    local b = nil
    pcall(function() b = cur.bounds end)
    local wh = '?'
    if b then wh = string.format('%dx%d', math.floor(b.right - b.left), math.floor(b.bottom - b.top)) end
    parts[#parts + 1] = wbSid(cur) .. (sc and '[s]' or '') .. ':' .. wh
    local ok, p = pcall(cur.parent, cur)
    if not ok then break end
    cur = p
  end
  return table.concat(parts, ' < ')
end

-- Что именно отдаёт SandFly на экране, где карточек не нашлось вовсе: одна строка
-- в журнал и в файл. Сырой поиск без кликабельности, границы первых узлов, фокус и
-- поиск по каждому окну: так видно, пропал ли id, стали ли узлы безразмерными или
-- активным оказалось не то окно.
local function wbDiag()
  local out = {}
  local function bs(n)
    local b = nil
    pcall(function() b = n.bounds end)
    if not b then return 'нет' end
    local ok, s = pcall(function()
      return string.format('%d,%d-%d,%d', math.floor(b.left + 0.5), math.floor(b.top + 0.5),
        math.floor(b.right + 0.5), math.floor(b.bottom + 0.5))
    end)
    return ok and s or '?'
  end
  local function sid(n)
    local id = ''
    pcall(function() id = tostring(n.id or '') end)
    if id:find('/') then id = id:match('/(.*)$') end
    return id
  end
  local ok, raw = pcall(sf.screen.findAll, { matches = '^productCard', field = 'id' }, 60)
  out[#out + 1] = 'сырых=' .. tostring(ok and raw and #raw or -1)
  if ok and raw then
    for i = 1, math.min(3, #raw) do
      out[#out + 1] = i .. ':' .. sid(raw[i]) .. '[' .. bs(raw[i]) .. ']'
    end
  end
  local ok2, clk = pcall(sf.screen.findAll,
    { matches = '^productCard', field = 'id', clickable = true }, 60)
  out[#out + 1] = 'клик=' .. tostring(ok2 and clk and #clk or -1)
  local ok3, any = pcall(sf.screen.findAll, { kind = 'clickable' }, 200)
  out[#out + 1] = 'всегоклик=' .. tostring(ok3 and any and #any or -1)
  local okf, fo = pcall(sf.screen.focused)
  if okf and fo then
    local pk = ''
    pcall(function() pk = tostring(fo.packageName or '') end)
    out[#out + 1] = 'фокус=' .. pk .. '#' .. sid(fo) .. '[' .. bs(fo) .. ']' .. ' цепь=' .. wbChain(fo)
  else
    out[#out + 1] = 'фокус=нет'
  end
  local okw, ws = pcall(sf.screen.windows)
  if okw and ws then
    out[#out + 1] = 'окон=' .. #ws
    for j = 1, math.min(4, #ws) do
      local w = ws[j]
      local r = w and w.root
      local pk = ''
      pcall(function() pk = tostring(r and r.packageName or '?') end)
      local c = -1
      if r then
        local o2, found = pcall(function() return r:findAll({ matches = '^productCard', field = 'id' }, 40) end)
        if o2 and found then c = #found end
      end
      out[#out + 1] = j .. '(' .. tostring(w and w.type) .. ',' .. pk .. ')=' .. c
    end
  end
  wbLog('диагностика ' .. table.concat(out, ' '))
end


-- Диагностика дорого стоит (несколько обходов экрана), поэтому не чаще раза в 10 с.
local wbDiagAt = -100000
local function wbDiagRate()
  local now = sf.clock()
  if now - wbDiagAt < 10000 then return end
  wbDiagAt = now
  wbDiag()
end

-- ===== 0.40: шаг по номеру карточки =====
-- Номер в имени карточки WB — это место товара в списке: productCardGrid_0,
-- productCardGrid_1 на выдаче поиска (замер журнала чтения 05.12 20:30:17: свайп
-- вниз сам поставил фокус на productCardGrid_1, свайп вверх — на
-- productCardGrid_0), productCardGridRedesign_3 на главной, productCard_12 в
-- старой разметке. Поэтому шаг = найти карточку с соседним номером. Дешёвых
-- обращений к дереву три: sf.screen.focused(), один точный sf.screen.find и
-- node:focus(). Прежний шаг на каждый свайп обходил экран целиком, поднимался от
-- каждой карточки к предкам и искал внутри название — сотни обращений, 1-3
-- секунды на свайп («еле-еле пережёвывает»). Команда скрипта вообще живёт 2000 мс,
-- и если не укладывается, SandFly считает вызов прерванным.
--
-- Второе правило: если следующей карточки нет на экране или она видна обрезанной,
-- скрипт НЕ крутит список сам, а отдаёт жест читалке (false). Команду жеста
-- SandFly смотрит до того, как искать действие жеста (GestureController.java:1968),
-- и при false выполняет обычное действие свайпа — переход к следующему элементу с
-- прокруткой. Так ход не молчит и не спорит с приложением.
--
-- Третье: жест привязан в манифесте, а не через управление чтения, поэтому его не
-- перехватывает «Запоминать управление чтения в каждом приложении» (в журнале
-- 05.12 20:28:55.927 видно «Reading control remembered in com.wildberries.ru:
-- GRANULARITY_DEFAULT» — через 0,9 с после входа WB получала своё сохранённое
-- управление, и свайпы переставали приходить скрипту вообще).

local wbCur = { stem = nil, num = nil, items = nil, boxTop = nil, boxBottom = nil,
                at = -100000, keep = 8000 }

-- productCardGrid_56 -> 'productCardGrid_', 56; productCardGrid56 -> 'productCardGrid', 56.
-- Обёртки списка (productCardRootContent, productCardContentList) номера в имени не
-- имеют, а значит в ход не попадают ни на одной разметке — раньше их отсекали по
-- прокручиваемому предку, и на WB 7.9 это ломало весь каталог.
local function wbCard(sid)
  if sid:sub(1, 11) ~= 'productCard' then return nil end
  local num = sid:match('(%d+)$')
  if not num then return nil end
  local stem = sid:sub(1, #sid - #num)
  if stem:find('RootContent', 1, true) or stem:find('ContentList', 1, true) then return nil end
  return stem, tonumber(num)
end

-- Снимок списка товаров: карточки с названием, сгруппированные по префиксу имени.
-- Списком считается блок, где карточки стоят хотя бы в двух рядах: одна полоса по
-- горизонтали — это карусель «Похожие» или «Модный дом», по ней не ходим. Нужен
-- редко: первый свайп, тап мимо карточки, переход на другой экран — поэтому здесь
-- можно позволить себе и has=название, и одну поездку вверх по предкам.
local function wbScan()
  -- Названия здесь НЕ фильтруем: WB рисует их с задержкой, и экран, где названий
  -- нет вовсе, — это тоже список товаров, а не пустота. Дешевле и надёжнее: снять
  -- карточки по именам, а дорисованность смотреть уже на цели шага.
  local ok, found = pcall(sf.screen.findAll, { matches = '^productCard', field = 'id' }, 90)
  if not ok or not found then return nil end
  local groups, order, all = {}, {}, {}
  for _, n in ipairs(found) do
    local stem, num = wbCard(wbSid(n))
    local b = n.bounds
    if stem and num and b and (b.bottom - b.top) >= 200 then
      local g = groups[stem]
      if not g then
        g = { items = {}, rows = {}, nrows = 0, count = 0 }
        groups[stem] = g
        order[#order + 1] = stem
      end
      if not g.items[num] then
        local item = {
          stem = stem, num = num, node = n,
          top = b.top, bottom = b.bottom, left = b.left,
        }
        g.items[num] = item
        all[#all + 1] = item
        g.count = g.count + 1
        local band = math.floor(b.top / 200)
        if not g.rows[band] then
          g.rows[band] = true
          g.nrows = g.nrows + 1
        end
      end
    end
  end
  local best, bs = nil, nil
  for _, stem in ipairs(order) do
    local g = groups[stem]
    if not bs or g.count > bs.count then best, bs = stem, g end
  end
  if not best then return nil end
  local first = nil
  for _, it in pairs(bs.items) do
    if not first or it.top < first.top then first = it end
  end
  wbCur.boxTop, wbCur.boxBottom, wbCur.boxH = nil, nil, nil
  local cur = first and first.node
  for _ = 1, 12 do
    if not cur then break end
    local okp, p = pcall(cur.parent, cur)
    if not okp then break end
    cur = p
    local sc = false
    pcall(function() sc = cur and cur.scrollable end)
    if sc then
      local b = cur and cur.bounds
      if b then
        wbCur.boxTop, wbCur.boxBottom, wbCur.boxH = b.top, b.bottom, b.bottom - b.top
        wbCur.boxNode = cur
        wbCur.boxId = wbSid(cur)
      end
      break
    end
  end
  -- Список товаров — это вертикальная область во весь экран. Замер 05.12 22:36:
  -- на выдаче поиска карточка высотой 1410, и целая строка влезает одна, так что
  -- прежнее условие «не меньше двух рядов» отвергало самый обычный каталог и ход
  -- вставал со строкой «нет списка товаров». Горизонтальная лента «Похожие» на
  -- экране товара при этом остаётся лентой: её прокручиваемый контейнер высотой
  -- 77 пикселей (дерево 25.11), а не 2408.
  if wbCur.boxH and wbCur.boxH < 1000 then return nil end
  wbCur.all = all
  wbCur.stem, wbCur.items, wbCur.at = best, bs.items, sf.clock()
  return bs
end

-- Есть ли у карточки название: один поиск внутри неё, двадцать узлов, доли
-- миллисекунды. Нужен, чтобы не садиться на карточку, которую WB ещё не нарисовала
-- (иначе вместо товара читается «Изображение товара, Добавить в отложенные»).
local function wbNamed(n)
  local ok, t = pcall(n.find, n, { id = 'productNameText', matches = '.+', field = 'text' })
  if ok then return t ~= nil end
  return true
end

-- Карточка с нужным номером: сначала из снимка — одно обращение refresh, — и только
-- если снимка нет или карточка в нём пересобралась, один точный запрос на экран.
local function wbTarget(stem, num)
  local want = stem .. num
  local hit = wbCur.items and wbCur.items[num]
  if hit then
    local okr, r = pcall(hit.node.refresh, hit.node)
    if okr and r and wbSid(r) == want then
      local b = r.bounds
      if b then
        hit.node, hit.top, hit.bottom, hit.left = r, b.top, b.bottom, b.left
        return hit, wbNamed(r)
      end
    end
    wbCur.items = nil
  end
  local okf, n = pcall(sf.screen.find, { id = want, visible = true })
  if okf and n and n.bounds then
    local b = n.bounds
    return { node = n, top = b.top, bottom = b.bottom, left = b.left }, wbNamed(n)
  end
  return nil
end

-- Целиком ли карточка в видимой области списка. Обрезанную меньше чем наполовину
-- отдаём читалке: у неё есть прокрутка к фокусу, а у скрипта её нет без ожидания,
-- а ждать нельзя.
local function wbShown(it)
  if not wbCur.boxBottom then return true end
  local h = it.bottom - it.top
  if h <= 0 then return false end
  local top = math.max(it.top, wbCur.boxTop or 0)
  local bot = math.min(it.bottom, wbCur.boxBottom)
  if bot <= top then return false end
  return (bot - top) / h >= 0.5
end

-- С какой карточки начинать, если фокус не на карточке: ближайшая по ходу от
-- фокуса, а фокуса нет — самая верхняя.
local function wbStart(g, focus, forward)
  local cy = nil
  if focus then
    local b = focus.bounds
    if b and b.bottom > b.top then cy = (b.top + b.bottom) / 2 end
  end
  local best, bd, first, ft = nil, nil, nil, nil
  for num, it in pairs(g.items) do
    local c = (it.top + it.bottom) / 2
    if not ft or c < ft then first, ft = num, c end
    if cy then
      local d = forward and (c - cy) or (cy - c)
      if d > 8 and (not bd or d < bd) then best, bd = num, d end
    end
  end
  return best or first
end

-- Следующий товар по экрану в порядке чтения, независимо от блока и номера. Нужно
-- это вот зачем: WB вставляет между карточками свои заголовки и разделы («Товары из
-- Беларуси», «Модный дом», «Хиты продаж») и баннеры, они лежат в том же списке и
-- съедают номера. Из-за этого соседний номер просто не существует, а прежний код на
-- это отвечал прокруткой, жест уходил обычной навигации, и она садилась на этот
-- заголовок или на картинку — то, что слышится как «перескок на Беларусь».
local function wbNextAfter(here, forward)
  local best, bb, named, nkey = nil, nil, nil, nil
  for _, it in ipairs(wbCur.all or {}) do
    if it.node and wbShown(it) then
      local same = math.abs(it.top - here.top) <= 40
      local after
      if forward then
        after = it.top > here.top + 40 or (same and it.left > here.left + 40)
      else
        after = it.top < here.top - 40 or (same and it.left < here.left - 40)
      end
      if after then
        local key = forward and (it.top * 4096 + it.left) or (-it.top * 4096 - it.left)
        if not bb or key < bb then best, bb = it, key end
        if wbNamed(it.node) and (not nkey or key < nkey) then named, nkey = it, key end
      end
    end
  end
  -- с названием впереди всегда: недорисованная карточка и есть тот случай, когда
  -- вместо товара звучит «Изображение товара, Добавить в отложенные»
  return named or best
end

-- Ход по товарам ВКЛЮЧЕН по умолчанию: в 0.43 привязку жестов из манифеста убрал,
-- поэтому команда хода доходит до скрипта только там, где жест назначен
-- (SandFly → Команды → Скрипты → «Wildberries: Товар вперёд»). Раз назначил — значит
-- хочет ходить. Освободить жест, не снимая назначения, можно пунктом меню «Ход по
-- товарам: вкл/выкл»: обработчик отвечает false, и SandFly делает обычное действие
-- свайпа. Шаг устроен так: курсор — номер в имени карточки (productCardGrid_56),
-- соседний номер ищется одним точным запросом; если очередной карточки на экране нет,
-- скрипт прокручивает список сам и сажает фокус таймером.
-- Обычная навигация по объектам руками скрипта. Нужна вот для чего: если на свайп
-- вниз назначена команда скрипта, то выключенный ход не должен превращать свайп в
-- пустоту — SandFly при отказе команды повторяет РОВНО ту же команду скрипта, а не
-- «следующий объект». Поэтому, когда ход выключен (или край списка найден пустым),
-- скрипт сам запускает NEXT/PREVIOUS. Флаг на 500 мс страхует от возврата в себя же.
local wbNativeAt = -100000
local function wbNative(forward)
  -- Прежняя защита «не чаще раза в 500 мс» сама делала мёртвые свайпы при быстрой
  -- пальбе: второй свайп в окне не запускал NEXT вообще. Вместо неё держим отметку
  -- времени и просто не зацикливаемся: обработчик после вызова возвращает nil, то
  -- есть жест считается выполненным, и повторного вызова команды не происходит.
  wbNativeAt = sf.clock()
  local ok = pcall(sf.commands.run, forward and 'NEXT' or 'PREVIOUS')
  wbLog('обычная навигация', forward and 'вперёд' or 'назад', ok and 'ок' or 'не вышла')
  return ok
end
local function wbWalkOff()
  return sf.storage.get('walk_off') == '1'
end

-- Снимок списка протухает не по времени, а по делу: hook onScroll (API v2) приходит
-- после прокрутки списка, и тогда номера карточек уже другие.
sf.onScroll(function(data)
  if data and data.package == 'com.wildberries.ru' then
    wbCur.items, wbCur.at = nil, -100000
  end
end)

-- ===== край списка: прокручиваем сами, сажаем таймером =====
-- Журнал 05.12 22:42:13—22:42:19: восемь свайпов подряд бились в карточку 4,
-- которая ещё не влезла в экран. Отказ шага отдавал жест читалке, а у выбранного
-- управления «Ход по товарам» запасного действия нет (ScriptManager.kt:398
-- вызывает команду скрипта без fallback), поэтому прокрутки не происходило вовсе:
-- «вперёд ходит, а дошёл до конца экрана — и стоит». Теперь на краю скрипт сам
-- даёт списку ACTION_SCROLL_FORWARD (или BACK), а через 300 мс, когда WB успевает
-- дорисовать строку, ставит фокус на нужную карточку. Ждём таймером, а не
-- sf.sleep: сон внутри команды на телефоне не сработал (журнал 22:42: t=5мс).
local wbPend = nil
local wbLand

local function wbScroll(stem, num, dir, tries)
  local box = wbCur.boxNode
  if not box and wbCur.boxId then
    local okb, found = pcall(sf.screen.find, { id = wbCur.boxId, scrollable = true })
    if okb then box = found end
    wbCur.boxNode = box
  end
  if not box then return false end
  wbPend = { stem = stem, num = num, dir = dir, t0 = sf.clock() }
  if dir > 0 then
    pcall(box.scrollForward, box)
  else
    pcall(box.scrollBackward, box)
  end
  sf.setTimeout(function()
    local p = wbPend
    wbPend = nil
    if p then wbLand(p.stem, p.num, p.dir, (tries or 0) + 1, p.t0) end
  end, 300)
  wbLog('прокрутка', dir > 0 and 'вперёд' or 'назад', 'c=' .. stem .. num, 'tries=' .. (tries or 0))
  return true
end

wbLand = function(stem, num, dir, tries, t0)
  local it = wbTarget(stem, num)
  if it and wbShown(it) and pcall(it.node.focus, it.node) then
    wbCur.stem, wbCur.num, wbCur.at = stem, num, sf.clock()
    wbLog('после прокрутки', dir > 0 and 'вперёд' or 'назад', 'c=' .. num,
      'tries=' .. tries, 't=' .. (sf.clock() - t0) .. 'мс')
    return
  end
  if tries < 2 then
    if not wbScroll(stem, num, dir, tries) then
      wbLog('край пуст', dir > 0 and 'вперёд' or 'назад', 'c=' .. stem .. num, 'tries=' .. tries)
      wbNative(dir > 0)
    end
    return
  end
  wbLog('край пуст', dir > 0 and 'вперёд' or 'назад', 'c=' .. stem .. num, 'tries=' .. tries)
  wbNative(dir > 0)
end

local function wbStep(forward)
  if wbWalkOff() then return nil end
  local t0 = sf.clock()
  local dir = forward and 1 or -1
  local okf, focus = pcall(sf.screen.focused)
  if not okf then focus = nil end
  local fstem, fnum
  if focus then
    fstem, fnum = wbCard(wbSid(focus))
  end
  -- Снимок списка нужен, если он просрочен, его ещё нет, или карточка под фокусом
  -- из другого блока (так выглядит заход в карусель «Похожие»).
  if (not wbCur.items) or (sf.clock() - wbCur.at > wbCur.keep)
    or (fstem ~= nil and fstem ~= wbCur.stem) then
    if not wbScan() then
      wbLog('нет списка товаров', forward and 'вперёд' or 'назад',
        't=' .. (sf.clock() - t0) .. 'мс')
      wbDiagRate()
      return false
    end
  end
  local stem = wbCur.stem
  if fstem ~= stem then
    fnum = nil
  end
  local num = fnum or wbCur.num
  if not num then
    -- курсора нет: садимся на ближайшую по ходу карточку списка
    num = wbStart({ items = wbCur.items }, focus, forward)
    local it = num and wbCur.items[num]
    if not it or not pcall(it.node.focus, it.node) then return false end
    wbCur.stem, wbCur.num, wbCur.at = stem, num, sf.clock()
    wbLog('вход', forward and 'вперёд' or 'назад', 'c=' .. stem .. num,
      't=' .. (sf.clock() - t0) .. 'мс')
    return true
  end
  local it, named = wbTarget(stem, num + dir)
  if it and not named then
    -- WB создаёт карточку раньше, чем рисует в ней текст: один короткий досмотр.
    pcall(it.node.showOnScreen, it.node)
    sf.sleep(120)
    local okr, fresh = pcall(it.node.refresh, it.node)
    if okr and fresh then
      local b = fresh.bounds
      if b then
        it.node, it.top, it.bottom, it.left = fresh, b.top, b.bottom, b.left
      end
      named = wbNamed(fresh)
    end
  end
  local target, tnum, why = nil, nil, nil
  if it and named and wbShown(it) then
    target, tnum = it, num + dir
  elseif it and named then
    why = 'обрезан'
  elseif it then
    -- соседняя ещё без названия: пробуем следующую и ещё одну, иначе встанем
    for _, d in ipairs({ 2 * dir, 3 * dir }) do
      local nx = wbTarget(stem, num + d)
      if nx and wbNamed(nx.node) and wbShown(nx) then
        target, tnum = nx, num + d
        break
      end
    end
    if not target then target, tnum = it, num + dir end
  else
    -- соседнего номера нет: сначала ещё несколько номеров вперёд по этому же
    -- блоку, потом любой следующий товар на экране, и только потом прокрутка.
    for _, d in ipairs({ 2 * dir, 3 * dir, 4 * dir }) do
      local nx = wbTarget(stem, num + d)
      if nx and wbNamed(nx.node) and wbShown(nx) then
        target, tnum = nx, num + d
        break
      end
    end
    if not target then
      local here = wbTarget(stem, num)
      if here and wbScan() then
        local nx = wbNextAfter(here, forward)
        if nx then
          target, tnum, stem = nx, nx.num, nx.stem
        else
          why = 'нет на экране'
        end
      else
        why = here and 'нет списка' or 'курсор потерян'
      end
    end
  end
  if not target then
    -- дошли до края: прокрутка и посадка делаются выше, wbScroll и wbLand
    wbPend = nil
    if not wbScroll(stem, num + dir, dir, 0) then
      wbLog('пусто', forward and 'вперёд' or 'назад', 'c=' .. stem .. num,
        'next=' .. stem .. (num + dir), why, 't=' .. (sf.clock() - t0) .. 'мс')
      return false
    end
    return true
  end
  local okr = pcall(target.node.focus, target.node)
  if not okr then
    wbLog('фокус не принят', stem .. tnum)
    return false
  end
  wbCur.stem, wbCur.num, wbCur.at = stem, tnum, sf.clock()
  wbLog(forward and 'шаг вперёд' or 'шаг назад', 'c=' .. num .. '->' .. tnum,
    'stem=' .. stem, 'h=' .. tostring(math.floor(target.bottom - target.top)),
    't=' .. (sf.clock() - t0) .. 'мс')
  return true
end

-- Команды хода. Для жеста false значит «выполни то же, что и без скрипта».
-- Каждую команду регистрируем с проверкой: ошибка на неизвестном id выключила бы
-- весь скрипт вместе с подписями (05.12 23:51 так упала Э-доставка).
local function wbCmd(id, fn)
  local ok = pcall(sf.onCommand, id, fn)
  if not ok then wbLog('нет команды в манифесте: ' .. id) end
end

-- Любая неудача шага (ход выключен, на экране нет списка товаров, шаг упёрся в
-- край, который не прокручивается) должна превращаться в обычный переход по
-- объектам. Просто отдать жест назад нельзя: значением этого жеста стоит команда
-- самого скрипта, и SandFly при отказе повторяет РОВНО её же — свайп молчал бы
-- (журнал 06.12 01:36:45: на странице товара шесть свайпов подряд «нет списка
-- товаров» и ничего не происходит).
local function wbRun(forward)
  if wbStep(forward) then return nil end
  if not wbNative(forward) then return false end
  return nil
end

wbCmd('next', function()
  return wbRun(true)
end)
wbCmd('prev', function()
  return wbRun(false)
end)
-- Управление чтения «Ход по товарам» больше не ловушка. Для команды, привязанной к
-- жесту, SandFly держит запасное действие, а для управления скрипта — нет
-- (ScriptManager.kt:398 вызывает команду без fallback), и отказ шага означал бы
-- молчание. Поэтому выбор этого управления заодно включает ход: человек выбирает
-- «ходить по товарам» — и ходит (сделано 05.12 22:25).
wbCmd('products', function(event)
  if wbWalkOff() then
    sf.storage.set('walk_off', '0')
    wbCur.items, wbCur.num = nil, nil
    sf.speak('ход по товарам включён')
  end
  return wbRun(event.direction ~= 'previous')
end)
-- Выключатель хода: пока выключен, свайпы идут обычной читалке.
wbCmd('walk', function()
  local off = not wbWalkOff()
  sf.storage.set('walk_off', off and '1' or '0')
  wbCur.items, wbCur.num = nil, nil
  sf.speak(off and 'ход по товарам выключен' or 'ход по товарам включён')
end)


-- ------------------ автосмена режима чтения при входе в WB

-- WB — Compose, и автосмена режима чтения тут может утащить управление под собой.
-- На входе выключаем её, на выходе включаем обратно. Сам скрипт никакое управление
-- чтения больше не выбирает (почему — см. комментарий в конце файла, у хода).
local WBKEY_AUTO = 'pref_selector_auto_switch'
local WBKEY_TABLE = 'pref_auto_enter_table_navigation_key'
local WBKEY_SAVED = 'autoswitch'
local wbPrefs = nil

local function wbGetPrefs()
  if wbPrefs then return wbPrefs end
  local ok, SP = pcall(function()
    return java.import('com.google.android.accessibility.utils.SharedPreferencesUtils')
  end)
  if not ok or not SP then return nil end
  local ok2, TB = pcall(function()
    return java.import('com.google.android.marvin.talkback.TalkBackService')
  end)
  if not ok2 or not TB then return nil end
  local svc = TB:getInstance()
  if not svc then return nil end
  local ok3, p = pcall(function() return SP:getSharedPreferences(svc) end)
  if not ok3 or not p then return nil end
  wbPrefs = p
  return p
end

local function wbReadBool(p, key, def)
  local ok, v = pcall(function() return p:getBoolean(key, def) end)
  if ok and v == true then return true end
  if ok and v == false then return false end
  return def
end

local function wbWriteBool(p, key, value)
  return pcall(function()
    local e = p:edit()
    e:putBoolean(key, value)
    e:apply()
  end)
end

local function wbOffAutoSwitch()
  local p = wbGetPrefs()
  if not p then return false end
  if not sf.storage.get(WBKEY_SAVED) then
    local a = wbReadBool(p, WBKEY_AUTO, true)
    local t = wbReadBool(p, WBKEY_TABLE, false)
    sf.storage.set(WBKEY_SAVED, (a and '1' or '0') .. (t and '1' or '0'))
  end
  wbWriteBool(p, WBKEY_AUTO, false)
  wbWriteBool(p, WBKEY_TABLE, false)
  return true
end

local function wbOnAutoSwitch(quiet)
  local saved = sf.storage.get(WBKEY_SAVED)
  if not saved then
    if not quiet then sf.speak('автосмена и так включена') end
    return
  end
  local p = wbGetPrefs()
  if p then
    wbWriteBool(p, WBKEY_AUTO, saved:sub(1, 1) == '1')
    wbWriteBool(p, WBKEY_TABLE, saved:sub(2, 2) == '1')
  end
  sf.storage.remove(WBKEY_SAVED)
  if not quiet then sf.speak('автосмена режима чтения включена') end
end

-- Выбор управления чтения скриптом (wbPick, wbReassert, SET_READING_CONTROL на
-- «Ход по товарам» при входе) удалён 05.12. Он был ловушкой: SandFly для управления
-- скрипта вызывает команду без запасного действия (ScriptManager.kt:398), и если шаг
-- не получался, свайп молчал; а «Запоминать управление чтения в каждом приложении»
-- через секунду после входа всё равно ставил своё сохранённое управление, и ход не
-- вызывался вовсе. Ход теперь выключен по умолчанию и включается пунктом меню.
local function wbOnAppEnter()
  wbOffAutoSwitch()
end

sf.onAppEnter(wbOnAppEnter)

sf.onAppLeave(function()
  wbOnAutoSwitch(true)
end)

sf.onCommand('autoswitch', function()
  wbOnAutoSwitch(false)
end)

-- Для проверок на компьютере (test-wb79.lua задаёт SF_TEST). На телефоне
-- SandFly такой переменной не заводит, поэтому блок молчит.
if SF_TEST then
  EXPORT = { manifest = manifest, reorder = reorder }
end
