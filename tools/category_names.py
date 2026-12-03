#!/usr/bin/env python3
"""Category names in three languages, so a category someone adds themselves follows the app language.

When a person types "Fitness", "İdman zalı" or "Спортзал" as a category name, the app finds it here
and shows it in the current language. Names not in this list are shown exactly as typed.

Each line: key, then English, Azerbaijani, Russian. Names are separated by "|"; the first one is what
the app shows, the others are other ways people write the same thing (matched without caring about
capital letters, accents, "ı/i", "ə/e", "ё/е", spaces or punctuation). A name that starts with "!"
is only shown, never matched (for a word that means something else in another language).

Run:  python3 tools/category_names.py
It writes App/Localization/CategoryNames.swift and web/category-names.js, and stops if one spelling
points to two different categories.
"""
import json, os, re, sys, unicodedata

N = [
# --- Built-in categories (same names as cat.* in make_strings.py) ---
("restaurant", "Restaurant|Restaurants|Eating out|Dining out|Dining", "Restoran|Restoranlar", "Рестораны|Ресторан"),
("groceries", "Groceries|Grocery|Supermarket|Grocery store", "Ərzaq|Ərzaq məhsulları|Market|Supermarket|Marketlər", "Продукты|Продукты питания|Супермаркет|Магазин продуктов"),
("publicTransport", "Public transport|Public transit|Transit", "İctimai nəqliyyat", "Общ. транспорт|Общественный транспорт"),
("car", "Car|Auto|Vehicle|Car expenses", "Avtomobil|Maşın|Avto|Maşın xərcləri", "Автомобиль|Машина|Авто|Расходы на авто"),
("shopping", "Shopping|Purchases", "Alış-veriş|Alışveriş|Alış veriş", "Покупки|Шопинг"),
("home", "Home|House", "Ev", "Дом"),
("bills", "Bills and utilities|Bills|Utilities|Utility bills", "Kommunal|Kommunal xərclər|Kommunal ödənişlər|Kommunal xidmətlər", "Коммунальные|Коммунальные услуги|Коммуналка|ЖКХ|Счета|Коммунальные платежи"),
("subscriptions", "Subscriptions|Subscription", "Abunəliklər|Abunəlik", "Подписки|Подписка"),
("health", "Health|Healthcare|Medical", "Sağlamlıq|Səhiyyə", "Здоровье|Медицина"),
("entertainment", "Entertainment|Fun|Leisure", "Əyləncə|Əyləncələr|Asudə vaxt", "Развлечения|Досуг"),
("travel", "Travel|Trips|Trip|Travelling|Traveling", "Səyahət|Səyahətlər|Səfər|Səfərlər", "Путешествия|Путешествие|Поездки|Поездка"),
("education", "Education|Studies|Study|Learning", "Təhsil|Oxumaq", "Образование|Учёба"),
("gifts", "Gifts|Gift|Presents|Present", "Hədiyyələr|Hədiyyə", "Подарки|Подарок"),
("bankFees", "Bank fees|Fees|Commission|Commissions|Bank charges", "Bank komissiyaları|Komissiya|Komissiyalar|Bank xərcləri", "Комиссии банка|Комиссия|Комиссии|Банковские комиссии"),
("other", "Other|Others|Misc|Miscellaneous", "Digər|Müxtəlif|Başqa|Sair", "Другое|Разное|Прочее"),
("salary", "Salary|Wage|Wages|Paycheck", "Maaş|Əmək haqqı", "Зарплата|Заработная плата|ЗП"),
("giftsReceived", "Gifts received|Gift money|Received gifts", "Alınan hədiyyələr|Hədiyyə pulu", "Полученные подарки|Подаренные деньги"),
("refunds", "Refunds|Refund|Returns", "Geri ödəmələr|Geri ödəmə|Geri qaytarma|Qaytarma", "Возвраты|Возврат"),
("otherIncome", "Other income", "Digər gəlir", "Другой доход|Прочие доходы"),
("taxi", "Taxi|Taxis|Cab|Cabs|Ride hailing", "Taksi", "Такси"),
("mobileInternet", "Mobile and internet|Mobile & internet|Phone and internet|Telecom|Communication", "Mobil və internet|Rabitə|Telefon və internet|Mobil rabitə və internet", "Связь и интернет|Связь|Телефон и интернет"),
("clothing", "Clothing|Clothes|Apparel", "Geyim|Paltar|Geyimlər|Paltarlar", "Одежда"),
("beauty", "Beauty and care|Beauty & care|Beauty|Beauty salon", "Gözəllik və baxım|Gözəllik|Gözəllik salonu|Baxım", "Красота и уход|Красота|Салон красоты"),
("kids", "Kids|Children|Child|Baby|Babies", "Uşaqlar|Uşaq|Körpə|Uşaq xərcləri", "Дети|Ребёнок|Малыш|Расходы на детей"),
("freelance", "Freelance and side income|Freelance|Side income|Side job|Side hustle|Part-time job|Gig work|Extra income|Additional income", "Əlavə gəlir|Frilans|Əlavə iş|Yarım ştat", "Доп. доход|Дополнительный доход|Фриланс|Подработка|Халтура"),
("cashbackInterest", "Cashback and interest|Cashback & interest", "Keşbek və faiz|Keşbek və faizlər", "Кэшбэк и проценты"),

# --- Food and drink ---
("food", "Food|Meals|Eating", "Yemək|Yeməklər|Qida", "Еда|Питание"),
("cafe", "Cafe|Café|Cafes|Coffee|Coffee shop|Coffee shops", "Kafe|Kafelər|Qəhvə|Qəhvəxana", "Кафе|Кофе|Кофейня|Кофейни"),
("fastFood", "Fast food", "Fast food|Fastfud|Fast-fud", "Фастфуд|Фаст-фуд"),
("delivery", "Food delivery|Delivery|Takeaway|Takeout", "Yemək çatdırılması|Çatdırılma|Sifariş yemək", "Доставка еды|Доставка|Еда на вынос"),
("lunch", "Lunch|Lunches|Business lunch", "Nahar|Günorta yeməyi|Biznes nahar", "Обед|Обеды|Бизнес-ланч"),
("breakfast", "Breakfast", "Səhər yeməyi", "Завтрак|Завтраки"),
("dinner", "Dinner|Supper", "Şam yeməyi|Axşam yeməyi", "Ужин|Ужины"),
("snacks", "Snacks|Snack", "Qəlyanaltı|Qəlyanaltılar", "Перекусы|Перекус|Снеки"),
("sweets", "Sweets|Desserts|Dessert|Candy|Pastry", "Şirniyyat|Şirniyyatlar|Desert|Desertlər|Şirni", "Сладости|Десерты|Десерт|Сладкое"),
("bakery", "Bakery|Bread|Bakeries", "Çörəkxana|Çörək|Un məmulatları|Şirniyyat və çörək", "Пекарня|Хлеб|Выпечка"),
("fruitVeg", "Fruits and vegetables|Fruit|Fruits|Vegetables", "Meyvə-tərəvəz|Meyvə|Tərəvəz|Meyvə və tərəvəz", "Овощи и фрукты|Фрукты|Овощи|Фрукты и овощи"),
("meat", "Meat|Butcher", "Ət|Ət məhsulları|Qəssab", "Мясо|Мясные продукты"),
("bazaar", "Bazaar|Farmers market", "Bazar", "Рынок|Базар"),
("drinkingWater", "Drinking water|Water delivery|Bottled water", "İçməli su|Su çatdırılması", "Питьевая вода|Доставка воды"),
("alcohol", "Alcohol|Wine|Beer", "Spirtli içkilər|Alkoqol|İçki|Şərab|Pivə", "Алкоголь|Спиртное|Вино|Пиво"),
("bars", "Bars|Bar|Pubs|Pub|Nightlife|Clubs", "Barlar|Bar|Gecə həyatı|Klublar|Gecə klubu", "Бары|Бар|Ночная жизнь|Клубы|Ночной клуб"),
("tobacco", "Cigarettes|Tobacco|Smoking|Vape", "Siqaret|Tütün|Siqaretlər", "Сигареты|Табак|Курение|Вейп"),
("hookah", "Hookah|Shisha", "Qəlyan|Nargilə", "Кальян"),
("tips", "Tips|Tip|Gratuity", "Çay pulu|Bəxşiş", "Чаевые"),

# --- Transport and car ---
("transport", "Transport|Transportation|Commute|Commuting|Travel costs", "Nəqliyyat|Yol|Yol xərcləri|Yol pulu", "Транспорт|Проезд|Дорога"),
("metro", "Metro|Subway|Underground", "Metro|Metro kartı", "Метро"),
("bus", "Bus|Buses", "Avtobus|Avtobuslar", "Автобус|Автобусы"),
("train", "Train|Trains|Railway|Train tickets", "Qatar|Qatar biletləri", "Поезд|Поезда|ЖД билеты|Ж/д билеты"),
("flights", "Flights|Flight|Air tickets|Plane tickets|Airfare|Airline tickets", "Aviabiletlər|Aviabilet|Təyyarə biletləri|Uçuşlar|Uçuş", "Авиабилеты|Авиабилет|Перелёты|Перелёт|Билеты на самолёт"),
("fuel", "Fuel|Petrol|Gasoline|Diesel|Gas station", "Benzin|Yanacaq|Dizel|Yanacaqdoldurma", "Бензин|Топливо|Заправка|Дизель|АЗС"),
("parking", "Parking|Car park", "Parkovka|Dayanacaq|Avtomobil dayanacağı", "Парковка|Стоянка"),
("carRepair", "Car repair|Car service|Car maintenance|Car parts", "Avtomobil təmiri|Maşın təmiri|Avtoservis|Texniki xidmət|Ehtiyat hissələri", "Ремонт авто|Автосервис|Обслуживание авто|Ремонт машины|Запчасти"),
("carWash", "Car wash", "Avtoyuma|Maşın yuma|Moyka", "Автомойка|Мойка"),
("carInsurance", "Car insurance|Auto insurance", "Avtomobil sığortası|Avto sığorta|Maşın sığortası", "Автостраховка|ОСАГО|КАСКО|Страховка авто"),
("carRental", "Car rental|Rental car|Car hire", "Avtomobil icarəsi|Maşın kirayəsi|Avtomobil kirayəsi", "Аренда авто|Прокат авто|Аренда машины"),
("fines", "Fines|Fine|Traffic fines|Penalties", "Cərimələr|Cərimə|Yol cəriməsi", "Штрафы|Штраф|Штрафы ГАИ"),
("tolls", "Tolls|Road tolls", "Yol haqqı|Ödənişli yol", "Платные дороги|Плата за дорогу"),
("scooter", "Scooter|Bike|Bicycle|Bike sharing", "Skuter|Velosiped|Samokat", "Самокат|Велосипед|Кикшеринг|Велопрокат"),

# --- Home ---
("rent", "Rent|Housing|Apartment rent", "Kirayə|Ev kirayəsi|İcarə|Mənzil kirayəsi", "Аренда|Аренда жилья|Аренда квартиры|Съём жилья"),
("mortgage", "Mortgage", "İpoteka", "Ипотека"),
("buildingFees", "Building fees|Maintenance fee|Service charge|HOA", "MTK|Mənzil haqqı|Bina xidməti|Mənzil-istismar", "Квартплата|Обслуживание дома|Содержание дома"),
("electricity", "Electricity|Power|Electric bill|Light bill", "İşıq|Elektrik|Elektrik enerjisi|İşıq pulu", "Электричество|Свет|Электроэнергия"),
("gas", "Gas|Natural gas|Gas bill", "Qaz|Qaz pulu|Təbii qaz", "Газ|Оплата газа"),
("water", "Water|Water bill", "Su|Su pulu", "Вода|Оплата воды|Водоснабжение"),
("internet", "Internet|Wi-Fi|Wifi|Broadband", "İnternet|İnternet pulu", "Интернет|Вай-фай|Wi-Fi"),
("mobile", "Mobile|Mobile phone|Phone bill|Phone|Cell phone|Phone credit|Top-up", "Mobil rabitə|Telefon|Mobil|Telefon pulu|Balans|Mobil balans", "Мобильная связь|Телефон|Сотовая связь|Баланс телефона"),
("tv", "TV|Television|Cable TV", "Televiziya|TV|Kabel TV|Kabel televiziyası", "Телевидение|ТВ|Кабельное ТВ"),
("furniture", "Furniture", "Mebel", "Мебель"),
("homeRepair", "Home repair|Repairs|Repair|Renovation", "Təmir|Ev təmiri|Təmir işləri", "Ремонт|Ремонт дома|Ремонт квартиры"),
("cleaning", "Cleaning|Cleaning service|Housekeeping", "Təmizlik|Təmizlik xidməti|Ev təmizliyi", "Уборка|Клининг"),
("household", "Household|Household goods|Household items|Home supplies|Cleaning supplies", "Məişət|Məişət əşyaları|Təsərrüfat malları|Təmizlik vasitələri", "Хозтовары|Бытовые товары|Хозяйственные товары|Быт|Бытовая химия"),
("appliances", "Appliances|Home appliances", "Məişət texnikası", "Бытовая техника"),
("homeDecor", "Home decor|Decor|Interior", "Ev dekoru|Dekor|İnteryer", "Декор|Интерьер|Декор для дома"),
("garden", "Garden|Plants|Country house|Dacha", "Bağ|Bitkilər|Bağ evi|Bağça işləri", "Сад|Дача|Растения|Огород"),
("homeInsurance", "Home insurance|Property insurance", "Ev sığortası|Əmlak sığortası", "Страховка жилья|Страхование имущества"),
("homeSecurity", "Security|Alarm|Concierge", "Mühafizə|Siqnalizasiya|Konsyerj", "Охрана|Сигнализация|Консьерж"),

# --- Clothes and personal care ---
("shoes", "Shoes|Footwear", "Ayaqqabı|Ayaqqabılar", "Обувь"),
("accessories", "Accessories|Bags|Watches", "Aksesuarlar|Aksesuar|Çantalar|Saatlar", "Аксессуары|Сумки|Часы"),
("jewelry", "Jewelry|Jewellery|Gold", "Zərgərlik|Zinət əşyaları|Qızıl", "Ювелирные изделия|Украшения|Золото|Бижутерия"),
("salon", "Salon|Hair salon", "Salon", "Салон"),
("hair", "Haircut|Hairdresser|Barber|Barbershop|Hair", "Bərbər|Bərbərxana|Saç|Saç kəsimi|Saç düzümü", "Парикмахерская|Стрижка|Барбершоп|Барбер|Парикмахер"),
("nails", "Manicure|Nails|Pedicure", "Manikür|Dırnaq|Pedikür", "Маникюр|Ногти|Педикюр"),
("cosmetics", "Cosmetics|Makeup|Make-up|Skincare", "Kosmetika|Makiyaj|Dəriyə qulluq", "Косметика|Макияж|Уход за кожей"),
("perfume", "Perfume|Fragrance|Perfumes", "Ətir|Ətriyyat|Ətirlər", "Парфюм|Духи|Парфюмерия"),
("personalCare", "Personal care|Hygiene|Toiletries|Self-care", "Şəxsi gigiyena|Gigiyena|Şəxsi qulluq|Özünə qulluq", "Гигиена|Личная гигиена|Уход за собой"),
("spa", "Spa|Massage|Sauna", "Spa|Masaj|Sauna|Hamam", "Спа|SPA|Массаж|Сауна|Баня"),
("laundry", "Laundry|Dry cleaning|Tailor", "Kimyəvi təmizləmə|Camaşırxana|Dərzi|Paltar yuma", "Химчистка|Прачечная|Ателье|Портной"),

# --- Health ---
("pharmacy", "Pharmacy|Medicine|Medicines|Medication|Drugstore", "Aptek|Dərman|Dərmanlar|Aptek xərcləri", "Аптека|Лекарства|Медикаменты"),
("doctor", "Doctor|Doctors|Clinic|Medical visits|Checkup", "Həkim|Həkimlər|Klinika|Müayinə", "Врач|Врачи|Клиника|Поликлиника|Приём врача"),
("dentist", "Dentist|Dental|Teeth", "Diş həkimi|Stomatoloq|Diş|Dişlər|Stomatologiya", "Стоматолог|Зубной врач|Стоматология|Зубы"),
("hospital", "Hospital", "Xəstəxana", "Больница"),
("labTests", "Medical tests|Lab tests|Tests|Blood tests", "Analizlər|Analiz|Laboratoriya", "Анализы|Анализ|Лаборатория"),
("glasses", "Glasses|Optics|Contact lenses|Eyewear|Lenses", "Eynək|Optika|Linzalar|Kontakt linzalar", "Очки|Оптика|Линзы|Контактные линзы"),
("vitamins", "Vitamins|Supplements", "Vitaminlər|Vitamin|Qida əlavələri", "Витамины|БАДы|Добавки"),
("therapy", "Therapy|Psychologist|Mental health|Counseling", "Psixoloq|Terapiya|Psixoterapiya|Ruhi sağlamlıq", "Психолог|Терапия|Психотерапия|Психотерапевт"),
("healthInsurance", "Health insurance|Medical insurance", "Tibbi sığorta|Sağlamlıq sığortası", "Медицинская страховка|Медстраховка|ДМС"),
("insurance", "Insurance", "Sığorta", "Страховка|Страхование"),

# --- Sport ---
("sport", "Sport|Sports", "İdman", "Спорт"),
("fitness", "Fitness|Gym|Fitness club|Workout|Gym membership", "Fitnes|İdman zalı|Zal|Fitnes klub|Məşq", "Фитнес|Спортзал|Тренажёрный зал|Тренажерка|Фитнес-клуб|Абонемент в зал"),
("pool", "Swimming pool|Swimming|Pool", "Hovuz|Üzgüçülük|Üzmə", "Бассейн|Плавание"),
("yoga", "Yoga|Pilates", "Yoqa|Pilates", "Йога|Пилатес"),
("sportsGear", "Sports equipment|Sportswear|Sports gear", "İdman ləvazimatları|İdman geyimi|İdman avadanlığı", "Спорттовары|Спортивная одежда|Спортинвентарь"),
("football", "Football|Soccer", "Futbol", "Футбол"),
("martialArts", "Martial arts|Boxing|Karate", "Döyüş idmanı|Boks|Karate|Güləş", "Единоборства|Бокс|Карате|Борьба"),
("coach", "Coach|Personal trainer|Trainer", "Məşqçi|Fərdi məşqçi", "Тренер|Персональный тренер"),

# --- Fun and hobbies ---
("cinema", "Cinema|Movies|Movie theater|Films", "Kino|Kinoteatr|Filmlər", "Кино|Кинотеатр|Фильмы"),
("concerts", "Concerts|Concert|Shows|Live music", "Konsert|Konsertlər|Şou", "Концерты|Концерт|Шоу"),
("theatre", "Theatre|Theater|Opera|Ballet", "Teatr|Opera|Balet", "Театр|Опера|Балет"),
("events", "Events|Tickets|Event tickets", "Tədbirlər|Biletlər|Tədbir", "Мероприятия|Билеты|Мероприятие"),
("museum", "Museums|Museum|Exhibitions|Exhibition|Galleries", "Muzey|Muzeylər|Sərgilər|Sərgi|Qalereya", "Музеи|Музей|Выставки|Выставка|Галереи"),
("games", "Games|Gaming|Video games|PlayStation|Console", "Oyunlar|Oyun|Video oyunlar|Kompüter oyunları", "Игры|Видеоигры|Компьютерные игры|Игровая приставка"),
("hobbies", "Hobbies|Hobby|Crafts", "Hobbi|Hobbilər|Əl işləri", "Хобби|Рукоделие|Увлечения"),
("books", "Books|Book|E-books|Audiobooks", "Kitablar|Kitab|Elektron kitablar|Audio kitablar", "Книги|Книга|Электронные книги|Аудиокниги"),
("music", "Music|Music lessons|Instruments", "Musiqi|Musiqi alətləri|Musiqi dərsləri", "Музыка|Музыкальные инструменты|Уроки музыки"),
("streaming", "Streaming|Streaming services|Video streaming", "Strim xidmətləri|Striminq|Onlayn kino", "Стриминг|Онлайн-кинотеатры|Онлайн кинотеатр"),
("photo", "Photography|Photo|Photo shoot", "Foto|Fotoqrafiya|Foto çəkiliş", "Фото|Фотография|Фотосессия"),
("outings", "Outings|Going out|Weekend|Picnic", "Gəzinti|Həftəsonu|Piknik|Gəzmək", "Прогулки|Выходные|Пикник|Отдых на выходных"),
("betting", "Betting|Gambling|Lottery|Casino", "Mərc|Lotereya|Qumar|Kazino", "Ставки|Лотерея|Азартные игры|Казино"),

# --- Family, kids and pets ---
("babyGoods", "Baby goods|Diapers|Baby food", "Uşaq məhsulları|Pampers|Uşaq bezi|Uşaq qidası", "Детские товары|Подгузники|Памперсы|Детское питание"),
("toys", "Toys", "Oyuncaqlar|Oyuncaq", "Игрушки|Игрушка"),
("school", "School|School supplies|School fees", "Məktəb|Məktəb ləvazimatları|Məktəb xərcləri", "Школа|Школьные принадлежности|Расходы на школу"),
("kindergarten", "Kindergarten|Daycare|Nursery|Preschool", "Uşaq bağçası|Bağça", "Детский сад|Детсад|Садик"),
("nanny", "Nanny|Babysitter|Childcare", "Dayə|Uşaq baxıcısı|Baxıcı", "Няня|Присмотр за ребёнком"),
("kidsActivities", "Kids activities|After-school|Clubs for kids", "Uşaq dərnəkləri|Dərnək|Dərnəklər", "Кружки|Секции|Детские кружки"),
("pocketMoney", "Pocket money|Allowance", "Cib xərcliyi|Xərclik|Cib pulu", "Карманные деньги"),
("family", "Family|Parents|Family support|Relatives", "Ailə|Valideynlər|Ailəyə kömək|Qohumlar|Valideynlərə kömək", "Семья|Родители|Помощь родителям|Помощь семье|Родственники"),
("pets", "Pets|Pet|Pet food|Dog|Cat|Pet supplies", "Ev heyvanları|Heyvanlar|Pişik|Heyvan yemi|Ev heyvanı", "Питомцы|Домашние животные|Кошка|Собака|Корм для животных|Зоотовары"),
("vet", "Vet|Veterinarian|Veterinary", "Baytar|Veterinar|Baytarlıq", "Ветеринар|Ветклиника"),

# --- Learning ---
("courses", "Courses|Course|Training|Online courses|Classes", "Kurslar|Kurs|Təlim|Təlimlər|Onlayn kurslar", "Курсы|Курс|Обучение|Онлайн-курсы|Тренинги"),
("university", "University|College|Tuition|Tuition fees", "Universitet|Təhsil haqqı|Kollec", "Университет|Институт|Оплата учёбы|Колледж"),
("languages", "Language courses|Languages|English lessons|English", "Dil kursları|Dillər|İngilis dili|Dil", "Языковые курсы|Языки|Английский язык|Английский"),
("tutor", "Tutor|Tutoring|Private lessons|Lessons", "Repetitor|Fərdi dərslər|Dərslər|Hazırlıq", "Репетитор|Репетиторы|Частные уроки|Уроки"),
("stationery", "Stationery|Office supplies", "Dəftərxana|Dəftərxana ləvazimatları", "Канцелярия|Канцтовары"),
("exams", "Exams|Exam fees|Certificates", "İmtahanlar|İmtahan|Sertifikatlar", "Экзамены|Экзамен|Сертификаты"),

# --- Work and tech ---
("work", "Work|Job|Office|Work expenses", "İş|Ofis|İş xərcləri", "Работа|Офис|Рабочие расходы"),
("business", "Business|Business expenses|Company", "Biznes|Biznes xərcləri|Şirkət", "Бизнес|Расходы на бизнес|Компания"),
("software", "Software|Apps|Applications|App purchases", "Proqramlar|Tətbiqlər|Proqram təminatı|Proqram", "Программы|Приложения|Софт|ПО"),
("cloud", "Cloud storage|Cloud|Hosting|Domain", "Bulud|Bulud yaddaşı|Hostinq|Domen", "Облако|Облачное хранилище|Хостинг|Домен"),
("electronics", "Electronics|Gadgets|Tech|Technology|Devices", "Elektronika|Texnika|Qadcetlər|Cihazlar", "Электроника|Гаджеты|Техника|Устройства"),
("computer", "Computer|Laptop|PC", "Kompüter|Noutbuk", "Компьютер|Ноутбук|ПК"),
("phoneDevice", "New phone|Smartphone|Phone accessories", "Yeni telefon|Smartfon|Telefon aksesuarları", "Новый телефон|Смартфон|Аксессуары для телефона"),
("ai", "AI tools|AI|ChatGPT|Claude", "Süni intellekt|Sİ alətləri|AI", "Искусственный интеллект|ИИ|Нейросети"),

# --- Money ---
("loan", "Loan|Loans|Credit|Loan payment|Loan payments", "Kredit|Kreditlər|Kredit ödənişi|Nisyə", "Кредит|Кредиты|Займ|Платёж по кредиту"),
("creditCard", "Credit card|Credit card payment", "Kredit kartı|Kredit kartı ödənişi|Taksit kartı", "Кредитная карта|Кредитка|Платёж по кредитке"),
("installments", "Installments|Installment|Buy now pay later", "Taksit|Hissə-hissə ödəniş|Taksitlər", "Рассрочка|Рассрочки"),
("debt", "Debt|Debts|Debt repayment|Borrowed money", "Borc|Borclar|Borc ödənişi|Borc qaytarma", "Долги|Долг|Возврат долга"),
("taxes", "Taxes|Tax", "Vergi|Vergilər", "Налоги|Налог"),
("savings", "Savings|Saving|Piggy bank|Emergency fund", "Yığım|Yığımlar|Qənaət|Ehtiyat fondu", "Сбережения|Накопления|Копилка|Подушка безопасности"),
("deposit", "Deposit|Deposits|Bank deposit", "Əmanət|Depozit|Əmanətlər", "Вклад|Депозит|Вклады"),
("investments", "Investments|Investing|Stocks|Crypto", "İnvestisiya|İnvestisiyalar|Səhmlər|Kripto", "Инвестиции|Акции|Крипта|Криптовалюта"),
("transfers", "Transfers|Transfer|Money transfer|Money transfers", "Köçürmələr|Köçürmə|Pul köçürməsi|Kartdan karta", "Переводы|Перевод|Денежные переводы"),
("cash", "Cash|Cash withdrawal|ATM", "Nağd|Nağd pul|Bankomat|Nağdlaşdırma", "Наличные|Снятие наличных|Банкомат|Нал"),
("exchange", "Currency exchange|Exchange", "Valyuta mübadiləsi|Valyuta|Valyuta dəyişmə", "Обмен валюты|Валюта"),

# --- Giving and occasions ---
("charity", "Charity|Donations|Donation", "Xeyriyyə|İanə|Sədəqə|Nəzir", "Благотворительность|Пожертвования|Пожертвование|Садака"),
("celebrations", "Holidays|Celebrations|Celebration|Parties|Party", "Bayram|Bayramlar|Şənlik|Ziyafət|Məclis", "Праздники|Праздник|Вечеринки|Вечеринка|Застолье"),
("newYear", "New Year|Christmas", "Yeni il|Yeni il bayramı", "Новый год"),
("novruz", "Novruz|Nowruz", "Novruz|Novruz bayramı", "Новруз"),
("wedding", "Weddings|Wedding|Engagement", "Toy|Toylar|Nişan|Toy xərcləri|Toy məclisi", "Свадьба|Свадьбы|Помолвка"),
("birthday", "Birthday|Birthdays", "Ad günü|Ad günləri", "День рождения|Дни рождения"),
("flowers", "Flowers|Bouquet", "Gül|Güllər|Çiçəklər|Gül dəstəsi", "Цветы|Букет"),
("funeral", "Funeral|Condolences|Memorial", "Yas|Hüzr|Ehsan", "Похороны|Поминки"),
("religion", "Religion|Mosque|Church", "Din|Məscid|Kilsə|Ziyarət", "Религия|Мечеть|Церковь|Паломничество"),

# --- Travel ---
("hotels", "Hotels|Hotel|Accommodation|Lodging|Airbnb", "Otel|Otellər|Mehmanxana|Qalacaq yer", "Отели|Отель|Гостиница|Жильё в поездке"),
("vacation", "Vacation|Holiday trip|Resort", "Məzuniyyət|İstirahət|Kurort", "Отпуск|Отдых|Курорт"),
("visa", "Visa|Visas|Passport", "Viza|Vizalar|Pasport", "Виза|Визы|Паспорт"),
("souvenirs", "Souvenirs|Souvenir", "Suvenirlər|Suvenir", "Сувениры|Сувенир"),
("tours", "Tours|Tour|Excursions|Excursion|Sightseeing", "Turlar|Tur|Ekskursiyalar|Ekskursiya", "Туры|Тур|Экскурсии|Экскурсия"),

# --- Other spending ---
("onlineShopping", "Online shopping|Online orders|Marketplaces", "Onlayn alış-veriş|Onlayn sifarişlər|Onlayn sifariş", "Онлайн-покупки|Интернет-магазины|Маркетплейсы|Заказы онлайн"),
("postal", "Postal|Parcels|Shipping|Post", "Poçt|Bağlamalar|Kargo|Bağlama", "Почта|Посылки|Доставка посылок|Карго"),
("unexpected", "Unexpected|Unexpected expenses|Emergency|Emergencies", "Gözlənilməz xərclər|Gözlənilməz|Təcili|Fövqəladə", "Непредвиденные расходы|Непредвиденное|Срочное|Экстренные расходы"),
("personal", "Personal|Personal expenses|Me|For myself", "Şəxsi|Şəxsi xərclər|Özüm üçün", "Личное|Личные расходы|Для себя"),
("documents", "Documents|Notary|Government fees|Legal", "Sənədlər|Notarius|Dövlət rüsumu|Hüquqi xidmət|ASAN xidmət", "Документы|Нотариус|Госпошлина|Юридические услуги"),
("lending", "Money lent|Lent to friends|Loans to friends", "Borc verilən|Borc verdim|Dostlara borc", "Дал в долг|Одолжил|Долг друзьям"),

# --- Income ---
("bonus", "Bonus|Bonuses", "Bonus|Mükafat|Premiya|Bonuslar", "Премия|Бонус|Бонусы|Премии"),
("advance", "Advance|Salary advance", "Avans", "Аванс"),
("businessIncome", "Business income|Sales|Revenue|Profit", "Biznes gəliri|Satış|Satışlar|Mənfəət|Qazanc", "Доход от бизнеса|Продажи|Выручка|Прибыль"),
("rentalIncome", "Rental income|Rent income|Rent received", "Kirayə gəliri|İcarə gəliri|Kirayədən gəlir", "Доход от аренды|Сдача квартиры|Сдача в аренду"),
("interest", "Interest|Deposit interest|Interest income", "Faiz|Faizlər|Əmanət faizi|Faiz gəliri", "Проценты|Проценты по вкладу|Процентный доход"),
("dividends", "Dividends|Dividend", "Dividendlər|Dividend", "Дивиденды"),
("cashback", "Cashback|Cash back|Rewards", "Keşbek|Cashback|Bonus geri qaytarma", "Кэшбэк|Кешбэк|Cashback"),
("pension", "Pension|Retirement", "Pensiya|Təqaüd", "Пенсия"),
("scholarship", "Scholarship|Stipend|Grant", "Stipendiya|Qrant", "Стипендия|Грант"),
("benefits", "Benefits|Social benefits|Child benefit", "Müavinət|Sosial müavinət|Uşaq pulu", "Пособие|Пособия|Детское пособие"),
("soldItems", "Sold items|Selling things|Second-hand sales", "Əşya satışı|Satılan əşyalar|İşlənmiş əşya satışı", "Продажа вещей|Продажа б/у"),
("debtReturned", "Debt returned|Money returned to me", "Qaytarılan borc|Borc qaytarıldı", "Вернули долг|Возврат долга мне"),
("allowanceIn", "Money from family|Family help received", "Ailədən pul|Ailədən kömək", "Деньги от семьи|Помощь от семьи"),
("winnings", "Winnings|Prize|Prizes", "Uduş|Mükafat pulu|Priz", "Выигрыш|Приз|Призы"),
("tipsReceived", "Tips received", "Alınan çay pulu|Alınan bəxşiş", "Полученные чаевые"),
]

STOP = {"and", "ve", "и", "the", "for", "of"}

def norm(s: str) -> str:
    """Same rules as CategoryNames.normalize (Swift) and catNorm (web)."""
    s = s.lower()
    s = unicodedata.normalize("NFD", s)
    s = "".join(ch for ch in s if unicodedata.category(ch) != "Mn")
    s = s.replace("ı", "i").replace("ə", "e")
    s = re.sub(r"[^\w]+|_", " ", s)
    words = [w for w in s.split() if w not in STOP]
    return " ".join(words)

def build():
    index = {}   # normalized -> {key, langs}
    errors = []
    entries = []
    keys = set()
    for key, en, az, ru in N:
        if key in keys:
            errors.append(f"duplicate key {key}")
        keys.add(key)
        raw = {"en": en.split("|"), "az": az.split("|"), "ru": ru.split("|")}
        names = {l: [v.lstrip("!") for v in vs] for l, vs in raw.items()}
        entries.append((key, names))
        for lang, variants in raw.items():
            for v in variants:
                if v.startswith("!"):
                    continue
                n = norm(v)
                if not n:
                    errors.append(f"{key}: '{v}' is empty after normalizing")
                    continue
                hit = index.setdefault(n, {"key": key, "langs": []})
                if hit["key"] != key:
                    errors.append(f"'{v}' ({lang}) is in both {hit['key']} and {key}")
                elif lang not in hit["langs"]:
                    hit["langs"].append(lang)
    return entries, index, errors

def swift_str(s): return json.dumps(s, ensure_ascii=False)

def main():
    entries, index, errors = build()
    if errors:
        print("\n".join(errors)); sys.exit(1)
    root = os.path.join(os.path.dirname(__file__), "..")

    # Swift: one plain text block parsed on first use (a 1,700-line dictionary literal is slow to compile).
    rows = [f"D\t{k}\t{n['en'][0]}\t{n['az'][0]}\t{n['ru'][0]}" for k, n in entries]
    rows += [f"L\t{n}\t{h['key']}\t{','.join(h['langs'])}" for n, h in sorted(index.items())]
    for r in rows:
        assert '"""' not in r and "\\" not in r
    lines = ["// Generated by tools/category_names.py. Edit that file and run it again.", "",
             "enum CategoryNameTable {",
             "    /// key -> names to show in English, Azerbaijani, Russian.",
             "    static let display: [String: (en: String, az: String, ru: String)] = {",
             "        var d: [String: (en: String, az: String, ru: String)] = [:]",
             "        for row in rows where row.first == \"D\" {",
             "            let f = row.split(separator: \"\\t\", omittingEmptySubsequences: false).map(String.init)",
             "            if f.count == 5 { d[f[1]] = (f[2], f[3], f[4]) }",
             "        }",
             "        return d",
             "    }()",
             "",
             "    /// Normalized spelling -> (key, comma-separated languages that spelling belongs to).",
             "    static let lookup: [String: (key: String, langs: String)] = {",
             "        var d: [String: (key: String, langs: String)] = [:]",
             "        for row in rows where row.first == \"L\" {",
             "            let f = row.split(separator: \"\\t\", omittingEmptySubsequences: false).map(String.init)",
             "            if f.count == 4 { d[f[1]] = (f[2], f[3]) }",
             "        }",
             "        return d",
             "    }()",
             "",
             "    private static var rows: [Substring] { text.split(separator: \"\\n\") }",
             "",
             '    private static let text = """']
    lines += rows
    lines += ['"""', "}", ""]
    with open(os.path.join(root, "App/Localization/CategoryNames.generated.swift"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    js = {"d": {k: [n["en"][0], n["az"][0], n["ru"][0]] for k, n in entries},
          "l": {n: [h["key"], ",".join(h["langs"])] for n, h in sorted(index.items())}}
    with open(os.path.join(root, "web/category-names.js"), "w", encoding="utf-8") as f:
        f.write("// Generated by tools/category_names.py. Edit that file and run it again.\n")
        f.write("const CATNAMES = " + json.dumps(js, ensure_ascii=False, separators=(",", ":")) + ";\n")
    print(len(entries), "categories,", len(index), "spellings")

if __name__ == "__main__":
    main()
