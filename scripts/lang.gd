class_name Lang
## Three languages. The Uzbek text in the code is the key; labels and buttons translate themselves, drawn text goes through Lang.t().
const FILE := "user://settings.json"
const ALL := {uz = "O'zbekcha", ru = "Русский", en = "English"}
static var kept := {}        # settings shared by all maps

static func t(s: String) -> String: return TranslationServer.translate(s)

static func start() -> void:
	if TranslationServer.get_loaded_locales().has("uz"): return
	var by := {}; for k: String in ALL: var x := Translation.new(); x.locale = k; by[k] = x
	for row in TABLE.split("\n", false):
		var c := row.split("|"); if c.size() != 3: push_error("lang: " + row); continue
		by.uz.add_message(c[0], c[0]); by.ru.add_message(c[0], c[1]); by.en.add_message(c[0], c[2])
	for k: String in by: TranslationServer.add_translation(by[k])
	if FileAccess.file_exists(FILE) and not OS.has_environment("OFFROAD_TEST"): var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)); if d is Dictionary: kept = d
	var l: String = OS.get_environment("LANGUAGE_TEST") if OS.has_environment("LANGUAGE_TEST") else kept.get("lang", "uz")
	TranslationServer.set_locale(l if ALL.has(l) else "uz")

static func keep(k: String, v: Variant) -> void:
	kept[k] = v; if OS.has_environment("OFFROAD_TEST"): return
	var f := FileAccess.open(FILE, FileAccess.WRITE); if f: f.store_string(JSON.stringify(kept))

static func use(k: String) -> void: TranslationServer.set_locale(k); keep("lang", k)

const TABLE := """Yangilash|Обновить|Update
Yangi versiya chiqdi: %s|Вышла новая версия: %s|New version available: %s
Yangi versiya chiqdi: %s.  U: yangilash|Вышла новая версия: %s.  U: обновить|New version available: %s.  U: update
Yangi versiya yuklanmoqda: %s|Новая версия загружается: %s|Downloading the new version: %s
Fayl tekshirilmoqda: %s|Проверка файла: %s|Checking the file: %s
Yangi versiya %s tayyor.  U: yangilash|Новая версия %s готова.  U: обновить|New version %s is ready.  U: update
Versiya %s yuklanmadi.  U: qayta urinish|Версия %s не загрузилась.  U: повторить|Version %s did not download.  U: try again
Yangi versiya tayyor|Новая версия готова|The new version is ready
U: yangilash|U: обновить|U: update
Yangi versiya yo'q|Новой версии нет|No new version
Sizda: %s|У вас: %s|You have: %s
O'ynashda davom etish|Играть дальше|Keep playing
Yuklab olinadi: %s. Shu payt o'ynab turaverasiz, saqlangan sayohat qoladi.|Загрузка: %s. Можно играть дальше, сохранённое путешествие останется.|Download: %s. You can keep playing, your saved journey stays.
Bu nusxa o'zini yangilay olmaydi. Yuklab olish sahifasi ochiladi.|Эта копия не может обновить себя. Откроется страница загрузки.|This copy cannot update itself. The download page will open.
Yuklanmoqda: %d%%. Bemalol o'ynab turing.|Загружается: %d%%. Играйте спокойно.|Downloading: %d%%. Feel free to keep playing.
Fayl tekshirilmoqda: %d%%|Проверка файла: %d%%|Checking the file: %d%%
Hammasi tayyor. O'yin yopiladi, yangilanadi va o'zi qayta ochiladi.|Всё готово. Игра закроется, обновится и откроется сама.|All set. The game closes, updates and opens again by itself.
Yuklab bo'lmadi. Internetni tekshirib, yana urinib ko'ring.|Не удалось загрузить. Проверьте интернет и попробуйте ещё раз.|The download failed. Check the connection and try again.
Yana urinish|Повторить|Try again
Yangilab, qayta ochish|Обновить и открыть снова|Update and reopen
Sahifani ochish|Открыть страницу|Open the page
Yangilab bo'lmadi|Обновить не удалось|The update did not work
Eski versiya joyida. Keyinroq yana urinib ko'ring|Старая версия на месте. Попробуйте позже|The old version is still here. Try again later
O'yinni yangilash, yangi versiya chiqqanda|Обновить игру, когда выйдет новая версия|Update the game when a new version is out
Ko'prik|Мост|Bridge
Shisha tunnel|Стеклянный туннель|Glass tunnel
Dengiz ko'prigi|Морской мост|Sea bridge
Oxirida: %s|В конце: %s|At the far end: %s
Gavayi va Bali|Гавайи и Бали|Hawaii and Bali
Amerika|Америка|America
Drift rejimi|Режим дрифта|Drift mode
Yordamchilar yoqildi|Помощники включены|Driver aids on
Mashina sirpanmaydi|Машину не заносит|The car will not slide
Orqasi erkin sirpanadi. Q: qaytarish|Зад свободно скользит. Q: вернуть|The rear slides freely. Q: switch back
Davom etish|Продолжить|Continue
Xarita|Карта|Map
Mashinalar|Машины|Vehicles
Ob-havo va vaqt|Погода и время|Weather and time
Dunyolar|Миры|Worlds
Sozlamalar|Настройки|Settings
Tugmalar|Управление|Controls
Chiqish|Выход|Quit
Sayohat|Путешествие|Journey
To'xtab turibmiz|Стоим на привале|Taking a break
Ko'rilgan joylar|Найдено мест|Places found
Bosib o'tilgan yo'l|Пройдено|Distance driven
Keyingi manzil|Следующая цель|Next stop
Mashina|Машина|Vehicle
Soat|Время|Time
Garaj: rang va tyuning|Гараж: цвет и тюнинг|Garage: paint and tuning
Fasl|Время года|Season
Ob-havo|Погода|Weather
Vaqt|Время суток|Time of day
Grafika|Графика|Graphics
Musiqa|Музыка|Music
Til|Язык|Language
Musiqa: yoniq|Музыка: включена|Music: on
Musiqa: o'chiq|Музыка: выключена|Music: off
Vaqt o'zi yursin: ha|Время идёт само: да|Time runs by itself: yes
Vaqt o'zi yursin: yo'q|Время идёт само: нет|Time runs by itself: no
Tez|Быстро|Fast
Muvozanat|Баланс|Balanced
Eng chiroyli|Красиво|Best looking
Quyosh chiqishi|Рассвет|Sunrise
Ertalab|Утро|Morning
Tush|Полдень|Noon
Quyosh botishi|Закат|Sunset
Tun|Ночь|Night
Bahor|Весна|Spring
Yoz|Лето|Summer
Kuz|Осень|Autumn
Qish|Зима|Winter
Tropik|Тропики|Tropics
Bahor keldi|Пришла весна|Spring is here
Yoz keldi|Пришло лето|Summer is here
Kuz keldi|Пришла осень|Autumn is here
Qish keldi|Пришла зима|Winter is here
Ochiq|Ясно|Clear
Bulutli|Облачно|Cloudy
Yomg'ir|Дождь|Rain
Yomg'ir / qor|Дождь / снег|Rain / snow
Momaqaldiroq|Гроза|Thunderstorm
Tuman|Туман|Fog
Kuchli shamol|Сильный ветер|Gale
Tornado|Торнадо|Tornado
Qor bo'roni|Метель|Blizzard
Qor|Снег|Snow
Islandiya va Alyaska|Исландия и Аляска|Iceland and Alaska
Tropik orol: Gavayi va Bali|Тропический остров: Гавайи и Бали|Tropical island: Hawaii and Bali
Shu yerdasiz|Вы здесь|You are here
Yo'lga chiqish|Отправиться|Travel there
Yo'lga chiqdik, bir necha soniya kuting|Выезжаем, подождите пару секунд|On our way, a few seconds
Sayohatni boshidan boshlash|Начать путешествие заново|Start the journey over
Hammasi 0 bo'ladi. Yana bosing|Всё обнулится. Нажмите ещё раз|This clears everything. Press again
km/soat|км/ч|km/h
km|км|km
m|м|m
Yurildi|Пройдено|Driven
Balandlik|Высота|Altitude
Qiyalik|Уклон|Slope
O'CHIQ|ВЫКЛ|OFF
BLOK|БЛОК|LOCK
Belgilangan joy|Отмеченное место|Marked spot
chapga|налево|left
o'ngga|направо|right
to'g'ri|прямо|straight on
Sayohat yakunlandi. M: yangi sayohat|Путешествие завершено. M: новое|Journey complete. M: a new one
keyingi|дальше|next
%d / %d joy, yana %.0f km|%d / %d мест, ещё %.0f км|%d / %d places, %.0f km to go
Bosing: yo'l ko'rsatadi. Ikki marta: ko'chadi|Клик: маршрут. Двойной: перенестись|Click: route. Double click: go there
Suring, g'ildirak: kattalashtirish. O'ng tugma: sayohatga|Тяните, колесо: масштаб. Правая: к путешествию|Drag, wheel: zoom. Right click: back to the journey
Shim|С|N
Sharq|В|E
Jan|Ю|S
G'arb|З|W
W A S D: haydash     Bo'shliq: tormoz     C: kamera     M: xarita     R: yo'lga qaytish     Esc: menyu va barcha tugmalar|W A S D: езда     Пробел: тормоз     C: камера     M: карта     R: на дорогу     Esc: меню и управление|W A S D: drive     Space: brake     C: camera     M: map     R: back to the road     Esc: menu and controls
Haydash|Езда|Driving
Qiyin joylarda|В трудных местах|On rough ground
Ko'rinish|Вид|View
Bo'shliq|Пробел|Space
Sichqon|Мышь|Mouse
Gaz  /  tormoz, orqaga yurish|Газ  /  тормоз, задний ход|Throttle  /  brake, reverse
Rul|Руль|Steering
Qo'l tormozi, bosib turganda|Ручник, пока держите|Handbrake while held
Ruchnoyni qotirish / tushirish|Поставить / снять ручник|Set / release the handbrake
Dvigatelni o'chirish / yoqish|Заглушить / завести мотор|Engine off / on
Yo'lga qaytish: ag'darilsa yoki adashsangiz|На дорогу: если перевернулись или заблудились|Back to the road: if you roll over or get lost
4L, sekin va kuchli: tik qiyalik, tosh, chuqur loy|4L, медленно и сильно: крутой склон, камни, грязь|4L, slow and strong: steep slopes, rocks, deep mud
2H / 4H: ikki yoki to'rt g'ildirak tortadi|2H / 4H: тянут два или четыре колеса|2H / 4H: two or four driven wheels
Blokirovka: g'ildirak joyida aylansa|Блокировка: если колесо буксует|Differential lock: when a wheel spins
Shina bosimi: qum, qor, loy uchun (to'xtab)|Давление шин: песок, снег, грязь (стоя)|Tyre pressure: sand, snow, mud (standing still)
Lebyodka: tiqilib qolsangiz tortib chiqaradi|Лебёдка: вытащит, если застряли|Winch: pulls you out when stuck
Oynaga suv sepib yuvish|Омыть лобовое стекло|Spray and wipe the windscreen
Kamera: orqa, yaqin, kapot, g'ildirak, kino, salon|Камера: сзади, ближе, капот, колесо, кино, салон|Camera: chase, near, bonnet, wheel, film, cabin
Atrofga qarash|Осмотреться|Look around
Chiroqlar|Фары|Lights
Bosib turing: vaqt tez o'tadi|Держите: время летит|Hold: time flies
Ekrandagi yozuvlarni yashirish|Скрыть надписи|Hide the instruments
Suratga olish|Сделать снимок|Take a picture
Kadr tezligi|Частота кадров|Frame rate
Katta xarita va sayohat rejasi. Bir bosish: yo'l chizadi. Topilgan joyga ikki bosish: ko'chiradi|Большая карта и план. Клик: маршрут. Двойной клик по найденному месту: перенестись|Large map and plan. Click: route. Double click on a found place: go there
Garaj: mashina, rang, tyuning|Гараж: машина, цвет, тюнинг|Garage: vehicle, paint, tuning
O'yin to'xtaydi, menyu ochiladi|Пауза и меню|Pause and menu
Rang|Цвет|Paint
Qoplama|Покрытие|Finish
Ko'tarish: past joyga kamroq tegadi|Лифт: реже цепляет дном|Lift: touches the ground less
Amortizator|Амортизаторы|Dampers
Shina: MT loy va qorda, Yo'l asfaltda yaxshi|Шины: MT для грязи и снега, дорожные для асфальта|Tyres: MT for mud and snow, road for asphalt
Dvigatel kuchi|Мощность двигателя|Engine power
Zavod|Завод|Stock
Zavod rangi|Заводской|Factory paint
Oq|Белый|White
Kumush|Серебро|Silver
To'q kulrang|Тёмно-серый|Dark grey
Qora|Чёрный|Black
Qizil|Красный|Red
To'q sariq|Оранжевый|Orange
Sariq|Жёлтый|Yellow
Qum|Песочный|Sand
Harbiy yashil|Хаки|Olive
O'rmon yashili|Лесной зелёный|Forest green
Moviy|Голубой|Light blue
Ko'k|Синий|Blue
Jigarrang|Коричневый|Brown
Yaltiroq|Глянец|Gloss
Metallik|Металлик|Metallic
Mat|Матовый|Matt
Yumshoq|Мягкие|Soft
Qattiq|Жёсткие|Firm
Yo'l|Дорожные|Road
AT, zavod|AT, завод|AT, stock
MT, loy|MT, грязь|MT, mud
+4 sm|+4 см|+4 cm
+8 sm|+8 см|+8 cm
Hammasini zavod holatiga qaytarish|Вернуть всё к заводскому|Back to stock
Tayyor|Готово|Done
Land Rover Defender 110 klassik|Land Rover Defender 110 классика|Land Rover Defender 110 classic
Qoya zabt etuvchi|Скалолаз|Rock crawler
Cho'l poygachisi|Пустынный гонщик|Desert racer
Vodiyni kashf eting|Откройте долину|Discover the valley
Amerikani kashf eting|Откройте Америку|Discover America
Irlandiya va Shotlandiyani kashf eting|Откройте Ирландию и Шотландию|Discover Ireland and Scotland
Amerika: cho'l va sekvoyalar|Америка: пустыня и секвойи|America: desert and redwoods
Cho'l yo'li|Дорога через пустыню|Desert highway
Monumentlar vodiysi|Долина монументов|Monument Valley
Qo'lqop qoyalar|Скалы-рукавицы|The Mittens
Barmoq qoya|Скала-палец|The Thumb
Qum tepalari|Песчаные дюны|Sand dunes
Taqa burilishi|Изгиб Подкова|Horseshoe Bend
Kanyon ko'li|Озеро в каньоне|Canyon lake
Qizil kanyon|Красный каньон|Red canyon
Tosh kamar|Каменная арка|Stone arch
Kanyon labi|Край каньона|Canyon rim
Baland yassi tog'|Высокое плато|High mesa
G'arbiy yassi tog'|Западное плато|West mesa
Sharqiy manzara|Восточный вид|East overlook
Dovon etagi|Подножие перевала|Foot of the pass
Sekvoya dovoni|Перевал секвой|Redwood pass
O'rmon chekkasi|Опушка леса|Edge of the forest
Gigantlar xiyoboni|Аллея гигантов|Avenue of the Giants
Qadimiy sekvoyalar|Древние секвойи|Ancient redwoods
Jimjit o'rmon|Тихий лес|Silent forest
Shimoliy qirg'oq|Северный берег|North coast
Okean ustidagi yo'l|Дорога над океаном|Road over the ocean
Janubiy qirg'oq|Южный берег|South coast
Oltin plyaj|Золотой пляж|Golden beach
Quruq soy|Сухое русло|Dry wash
Silliq qoyalar|Гладкие скалы|Slickrock
Irlandiya va Shotlandiya|Ирландия и Шотландия|Ireland and Scotland
Moher qoyalari|Утёсы Мохер|Cliffs of Moher
G'arbiy mayoq|Западный маяк|West lighthouse
Shimoliy mayoq|Северный маяк|North lighthouse
Janubiy mayoq|Южный маяк|South lighthouse
Okean yo'li|Дорога у океана|Ocean road
Shamol burni|Мыс ветров|Windy head
Dovon shimoli|Север перевала|North of the pass
Dovon janubi|Юг перевала|South of the pass
Bulutli dovon|Облачный перевал|Cloudy pass
Vodiy og'zi|Устье долины|Mouth of the glen
Ko'l boshi|Начало озера|Head of the loch
Ko'ldagi qasr|Замок на озере|Castle in the loch
Ko'l etagi|Конец озера|Foot of the loch
Tog' vodiysi|Горная долина|Mountain glen
G'arbiy plyaj|Западный пляж|West beach
Daryo quyilishi|Устье реки|River mouth
Sharqiy plyaj|Восточный пляж|East beach
Qadimiy toshlar|Древние камни|Ancient stones
Qishloq|Деревня|Village
Ferma|Ферма|Farm
Torf botqog'i|Торфяное болото|Peat bog
Yashil tepalar|Зелёные холмы|Green hills
Tropik orolni kashf eting|Откройте тропический остров|Discover the tropical island
Dvigatel yondi|Двигатель заведён|Engine running
Dvigatel o'chirildi|Двигатель заглушен|Engine off
Tabiat ovozini tinglang.  Z: yoqish|Послушайте природу.  Z: завести|Listen to nature.  Z: start
Ruchnoy tortildi|Ручник поднят|Handbrake set
Ruchnoy tushirildi|Ручник снят|Handbrake released
X: tushirish|X: снять|X: release
Z: yoqish|Z: завести|Z: start
Orqa g'ildiraklar tortadi|Тянут задние колёса|Rear wheels drive
To'rttala g'ildirak tortadi|Тянут все четыре колеса|All four wheels drive
Shina: 15 PSI|Шины: 15 PSI|Tyres: 15 PSI
Shina: 35 PSI|Шины: 35 PSI|Tyres: 35 PSI
Qum, qor va loyda yaxshi tishlaydi|Лучше держит на песке, снегу и в грязи|Better grip on sand, snow and mud
Qattiq yo'l uchun|Для твёрдой дороги|For hard roads
Avval to'xtang|Сначала остановитесь|Stop first
Shina bosimi faqat turganda o'zgaradi|Давление меняют стоя|Tyre pressure changes only at a standstill
Lebyodka|Лебёдка|Winch
Lebyodka yechildi|Лебёдка отцеплена|Winch released
Tortyapti: %s|Тянет: %s|Pulling on: %s
yer langari|якорь|ground anchor
daraxt|дерево|tree
tosh|камень|rock
Surat saqlandi|Снимок сохранён|Picture saved
Xarita chegarasi|Край карты|Edge of the map
Bu yog'i faqat manzara. M: xarita, R: yo'lga qaytish|Дальше только пейзаж. M: карта, R: на дорогу|Only scenery beyond. M: map, R: back to the road
Dvigatel o'chiq|Двигатель выключен|Engine is off
Ruchnoy tortilgan|Ручник поднят|Handbrake is on
Tiqilib qoldingizmi?|Застряли?|Stuck?
F: lebyodka bilan tortish     R: yo'lga qaytish|F: вытянуть лебёдкой     R: на дорогу|F: pull with the winch     R: back to the road
Mashina suvda suzyapti|Машина плывёт|The car is afloat
R: yo'lga qaytish|R: на дорогу|R: back to the road
Lava!|Лава!|Lava!
Juda issiq, mashina yo'lga qaytarildi|Слишком горячо, машина возвращена на дорогу|Too hot, the car is back on the road
Yetib keldingiz|Вы приехали|You have arrived
Yangi sayohat|Новое путешествие|New journey
0 / %d, birinchi manzil: %s|0 / %d, первая цель: %s|0 / %d, first stop: %s
Yangi joy topildi: %d / %d|Найдено новое место: %d / %d|New place found: %d / %d
Manzilga yetdingiz: %d / %d|Цель достигнута: %d / %d|Stop reached: %d / %d
Sayohat yakunlandi: hamma joyni ko'rdingiz!|Путешествие завершено: вы видели всё!|Journey complete: you have seen every place!
Bukri kit|Горбатый кит|Humpback whale
Qirg'oqda to'xtab, tomosha qiling|Остановитесь на берегу и смотрите|Stop on the shore and watch
Qo'ng'ir ayiq|Бурый медведь|Brown bear
Tinch turing, u o'z yo'lida ketadi|Стойте тихо, он пройдёт мимо|Stay calm, it will go its own way
Tulki|Лиса|Fox
Jim tursangiz, yoningizga kelishi mumkin|Замрите, и она может подойти|Keep still and it may come closer
Oqbosh burgut|Белоголовый орлан|White-headed eagle
Lager|Лагерь|Camp
Tosh darvoza|Каменные ворота|Stone gate
Shimoliy burun|Северный мыс|North cape
Dengiz yoqasi|Берег моря|Seaside
Janubiy o'rmon|Южный лес|South forest
Janub tepaligi|Южный холм|South hill
Ko'l bo'yi|Берег озера|Lakeside
Daryo darasi|Речное ущелье|River gorge
Katta sharshara|Большой водопад|Great waterfall
Muzlik|Ледник|Glacier
Bazalt ustunlar|Базальтовые столбы|Basalt columns
Qorli dovon|Снежный перевал|Snow pass
Shamol tizmasi|Ветреный хребет|Windy ridge
Shimol o'rmoni|Северный лес|North woods
Daryo kechuvi|Речной брод|River ford
Daryo etagi|Устье реки|River mouth
Oq cho'qqi|Белая вершина|White peak
Ko'l shimoli|Север озера|Lake north
G'arb yaylovi|Западный луг|West meadow
Fyord boshi|Начало фьорда|Fjord head
Fyord og'zi|Устье фьорда|Fjord mouth
To'lqinlar sohili|Берег волн|Surf beach
Qora qum|Чёрный песок|Black sand
Palmazor qo'ltig'i|Пальмовая бухта|Palm bay
Geyzerlar vodiysi|Долина гейзеров|Geyser valley
Vulqon og'zi|Кратер вулкана|Volcano crater
Muz g'ori|Ледяная пещера|Ice cave
Gullar dalasi|Цветочное поле|Flower field
Oltin qayinzor|Золотая берёзовая роща|Golden birches
Osmon dovoni|Небесный перевал|Sky pass
Muzlik yo'li|Ледниковая дорога|Glacier road
Palma xiyoboni|Пальмовая аллея|Palm avenue
Laguna|Лагуна|Lagoon
Sholi zinapoyalari|Рисовые террасы|Rice terraces
Bo'lingan darvoza|Расколотые ворота|Split gate
Ko'ldagi ibodatxona|Храм на озере|Lake temple
O'rmon sharsharasi|Лесной водопад|Forest falls
Jungli|Джунгли|Jungle
Daryo-yo'l boshi|Начало дороги-реки|Stream road, top
Daryo-yo'l etagi|Конец дороги-реки|Stream road, foot
Osmon darvozasi|Небесные врата|Heaven's gate
Shimoliy vodiy|Северная долина|North valley
Shimoliy plyaj|Северный пляж|North beach
Qoya ustidagi yo'l|Дорога на скале|Cliff road
G'arbiy burun|Западный мыс|West cape
G'arbiy qo'ltiq|Западная бухта|West bay
Lava dalasi|Лавовое поле|Lava field
Banyan o'rmoni|Баньяновый лес|Banyan grove
Janubiy plyaj|Южный пляж|South beach"""
