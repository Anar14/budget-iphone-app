/* Qəpik-quruş, website version.
   One file, no build step. Everything is kept in this browser (localStorage).
   Screens and wording follow the iPhone app; amounts are AZN with two decimals. */
(() => {
'use strict';

/* ---------- small helpers ---------- */
const pad = n => String(n).padStart(2, '0');
const iso = d => d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate());
const parse = s => { const [a, b, c] = s.split('-').map(Number); return new Date(a, b - 1, c); };
const addDays = (d, n) => { const x = new Date(d); x.setDate(x.getDate() + n); return x; };
const r2 = x => Math.round(x * 100) / 100;
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const num = v => { const n = parseFloat(String(v ?? '').replace(/\s/g, '').replace(',', '.')); return isFinite(n) ? n : 0; };
const nowHM = () => { const n = new Date(); return pad(n.getHours()) + ':' + pad(n.getMinutes()); };
const dim = d => new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
let TODAY, TD, YM;
function refreshToday() { const n = new Date(); TODAY = new Date(n.getFullYear(), n.getMonth(), n.getDate()); TD = iso(TODAY); YM = TD.slice(0, 7); }
refreshToday();

/* ---------- words in three languages: [English, Azerbaijani, Russian] ---------- */
const D = {
stats:['Statistics','Statistika','Статистика'],statsOpen:['Month vs last month, forecast, trends and more','Ay müqayisəsi, proqnoz, trendlər və daha çox','Сравнение месяцев, прогноз, тренды и другое'],
statsEmpty:['Statistics appear once you have some entries.','Əməliyyatlar olanda statistika burada görünəcək.','Статистика появится, когда будут записи.'],
statsBasis:['Based on {n} of entries, since {d}.','Əməliyyatlar {d} tarixindən başlayır ({n}).','Записи начинаются с {d} ({n}).'],
statsShort:['Figures get more accurate as your history grows.','Tarixçə böyüdükcə rəqəmlər daha dəqiq olacaq.','С ростом истории цифры станут точнее.'],
days_one:['{n} day','{n} gün','{n} день'],days_few:['{n} days','{n} gün','{n} дня'],days_many:['{n} days','{n} gün','{n} дней'],days_other:['{n} days','{n} gün','{n} дня'],
cmpT:['This month vs last month','Bu ay və keçən ay','Этот месяц и прошлый'],perDayNow:['Spent per day this month','Bu ay gündəlik xərc','Тратите в день в этом месяце'],
cmpMore:['{p}% more per day','gündə {p}% çox','в день на {p}% больше'],cmpLess:['{p}% less per day','gündə {p}% az','в день на {p}% меньше'],cmpSameP:['About the same','Təxminən eyni','Примерно так же'],
cmpFull:['Compared per day with the same days of last month.','Keçən ayın eyni günləri ilə gündəlik müqayisə.','Сравнение в день с теми же днями прошлого месяца.'],
cmpPartial:['Your entries start on {d}, so last month counts only from that day, per day.','Əməliyyatların {d} tarixindən başlayır, ona görə keçən ay yalnız o gündən, gündəlik ortaya görə sayılır.','Ваши записи начинаются с {d}, поэтому прошлый месяц считается только с этого дня, в среднем за день.'],
cmpNone:['You started this month, so the comparison with last month begins next month.','Bu ay başlamısan, ona görə keçən ayla müqayisə gələn ay başlayacaq.','Вы начали в этом месяце, поэтому сравнение с прошлым месяцем появится в следующем.'],
lastMonthAll:['All of {m}','{m}, bütün ay','Весь {m}'],cmpCats:['Biggest changes, at the same pace','Ən böyük dəyişikliklər, eyni templə','Самые большие изменения при том же темпе'],cmpNew:['nothing last month','keçən ay yox idi','в прошлом месяце не было'],cmpEarly:['It is early in the month, so a few big days can swing this a lot.','Ayın əvvəlidir, ona görə bir neçə böyük xərc bu rəqəmi çox dəyişə bilər.','Месяц только начался, поэтому несколько крупных трат сильно влияют на эту цифру.'],wasAbout:['last month about {a}','keçən ay təxminən {a}','в прошлом месяце около {a}'],
fcT:['Daily average and forecast','Gündəlik orta və proqnoz','Среднее в день и прогноз'],fcDaily:['Per day','Gündə','В день'],fcEnd:['Expected by {d}','{d} tarixinədək gözlənilir','Ожидается к {d}'],
fcSoFar:['Spent so far','İndiyədək','Уже потрачено'],fcStill:['Likely still to spend','Hələ xərclənəcək','Ещё, скорее всего'],
fcBasis_one:['Per day is the average of the last {n} day, without subscriptions.','Gündəlik məbləğ son {n} günün ortasıdır, abunəliklər daxil deyil.','В день: среднее за последний {n} день, без подписок.'],
fcBasis_few:['Per day is the average of the last {n} days, without subscriptions.','Gündəlik məbləğ son {n} günün ortasıdır, abunəliklər daxil deyil.','В день: среднее за последние {n} дня, без подписок.'],
fcBasis_many:['Per day is the average of the last {n} days, without subscriptions.','Gündəlik məbləğ son {n} günün ortasıdır, abunəliklər daxil deyil.','В день: среднее за последние {n} дней, без подписок.'],
fcBasis_other:['Per day is the average of the last {n} days, without subscriptions.','Gündəlik məbləğ son {n} günün ortasıdır, abunəliklər daxil deyil.','В день: среднее за последние {n} дня, без подписок.'],
fcSubs:['The forecast adds {a} AZN of subscriptions still to pay this month.','Proqnoza bu ay hələ ödənilməli {a} AZN abunəlik əlavə olunub.','В прогноз добавлены подписки, которые ещё нужно оплатить в этом месяце: {a} AZN.'],
fcRough:['With under two weeks of entries this is a rough guess.','İki həftədən az əməliyyat olduğu üçün bu, təxmini rəqəmdir.','Записей меньше чем за две недели, поэтому это грубая оценка.'],
fcUnder:['{a} AZN under your budget','Büdcədən {a} AZN az','На {a} AZN меньше бюджета'],fcOver:['{a} AZN over your budget','Büdcədən {a} AZN çox','На {a} AZN больше бюджета'],
trT:['Trends','Trendlər','Тренды'],trWeeks:['Weeks','Həftələr','Недели'],trMonths:['Months','Aylar','Месяцы'],trPartial:['Not complete','Tam deyil','Неполный'],trPartialS:['not complete','tam deyil','неполный'],
trAvgW:['A full week costs you {a} AZN on average.','Tam həftə orta hesabla {a} AZN olur.','Полная неделя обходится в среднем в {a} AZN.'],trAvgM:['A full month costs you {a} AZN on average.','Tam ay orta hesabla {a} AZN olur.','Полный месяц обходится в среднем в {a} AZN.'],
trSavedS:['saved','qənaət','сбережено'],trGrow:['A new bar appears with each week and month you record.','Yazdığın hər həftə və ay üçün yeni sütun əlavə olunacaq.','С каждой новой неделей и месяцем появится новый столбец.'],
topT:['Top spending','Ən çox xərclər','Крупнейшие траты'],topPay:['Biggest payments','Ən böyük ödənişlər','Самые крупные платежи'],topOften:['Where you pay most often','Ən tez-tez ödədiyin yerlər','Где вы платите чаще всего'],avgEach:['{a} AZN each on average','hər dəfə orta {a} AZN','в среднем {a} AZN за раз'],
wdT:['Spending by weekday','Həftənin günləri üzrə xərc','Траты по дням недели'],wdTop:['You spend the most on {w}s: {a} AZN on average.','Ən çox xərclədiyin gün: {w}, orta hesabla {a} AZN.','Больше всего вы тратите в день «{w}»: в среднем {a} AZN.'],
wdBasis:['Average for each day of the week since {d}, without subscriptions.','{d} tarixindən bəri həftənin hər günü üçün orta, abunəliklər daxil deyil.','Среднее по каждому дню недели с {d}, без подписок.'],
wdFew:['Each day has only a few weeks behind it so far.','Hələlik hər gün üçün cəmi bir neçə həftə var.','Пока у каждого дня всего несколько недель.'],
wdNeed:['This shows up after two weeks of entries.','Bu, iki həftəlik əməliyyatdan sonra görünəcək.','Это появится после двух недель записей.'],
subMonth:['Per month','Ayda','В месяц'],subYear:['Per year','İldə','В год'],subYearEach:['{a} AZN a year','ildə {a} AZN','{a} AZN в год'],subNone:['No subscriptions yet.','Hələ abunəlik yoxdur.','Подписок пока нет.'],
subRates:['Other currencies are counted at the rates in Settings.','Digər valyutalar Ayarlardakı məzənnə ilə hesablanır.','Другие валюты считаются по курсам из настроек.'],
home:['Home','Əsas','Главная'],spentOfB:['Spent {a} of {b}','Xərclənib: {a} / {b}','Потрачено {a} из {b}'],aheadPace:['{a} AZN ahead of pace','Plandan {a} AZN çox','На {a} AZN выше плана'],onPace:['On pace','Plan üzrə','В графике'],overBudget:['Over budget','Büdcə aşılıb','Бюджет превышен'],
notSpending:['not spending','xərc deyil','не расход'],nCards:['{n} cards','{n} kart','карт: {n}'],remindTomorrow:['Reminder · Tomorrow','Xatırlatma · Sabah','Напоминание · Завтра'],dueTodayB:['Due today','Bu gün ödənilir','Оплата сегодня'],
vsPrevPill:['vs {p}','{p} ilə müqayisədə','к периоду {p}'],reached:['Reached','Çatıldı','Достигнуто'],setBudgetHero:['See how much you can spend each day.','Hər gün nə qədər xərcləyə biləcəyini gör.','Узнайте, сколько можно тратить в день.'],
guessed:['Guessed from {m}','{m} üzrə təxmin edildi','Угадано по «{m}»'],checkAZN:['Check AZN','AZN-i yoxla','Проверьте AZN'],needsCat:['Needs a category','Kateqoriya seç','Выберите категорию'],needsCatTitle:['Choose a category for these Apple Pay payments','Bu Apple Pay ödənişləri üçün kateqoriya seç','Выберите категорию для этих платежей Apple Pay'],needsCatHint:['The app will remember each shop.','Tətbiq hər mağazanı yadda saxlayacaq.','Приложение запомнит каждый магазин.'],estimate:['estimate, tap to edit','təxmini, dəyişmək üçün toxun','оценка, нажмите, чтобы изменить'],
iconSearch:['Search icons, e.g. coffee','İkon axtar, məsələn qəhvə','Поиск значка, например кофе'],iconNone:['No icon matches. Try another word.','Uyğun ikon yoxdur. Başqa söz yoxla.','Ничего не найдено. Попробуйте другое слово.'],sumTitle:['{m} summary','{m} xülasəsi','Итоги: {m}'],sumSub:['Your month in short','Ayın qısa xülasəsi','Ваш месяц коротко'],sumSpent:['Spent in {m}','{m} xərcləri','Расходы за {m}'],sumBudget:['Budget','Büdcə','Бюджет'],sumUnder:['under budget','büdcədən az','меньше бюджета'],sumOver:['over budget','büdcədən çox','больше бюджета'],sumNoBudget:['no budget set','büdcə yoxdur','бюджет не задан'],sumSaved:['Saved','Qənaət','Сбережено'],sumSavedS:['income − spending','gəlir − xərc','доход − расходы'],sumTop:['Top category','Ən çox xərc','Больше всего'],sumChange:['Biggest change','Ən böyük dəyişiklik','Самое большое изменение'],sumVisited:['Most visited: {p}, {n}','Ən çox gedilən: {p}, {n}','Чаще всего: {p}, {n}'],sumReport:['See {m} report','{m} hesabatına bax','Открыть отчёт за {m}'],sumDone:['Done','Hazırdır','Готово'],sumCard:['{m} summary is ready','{m} xülasəsi hazırdır','Итоги за {m} готовы'],
saveAmt:['Save {a}','{a} yadda saxla','Сохранить {a}'],visits_one:['{n} visit','{n} dəfə','{n} раз'],visits_few:['{n} visits','{n} dəfə','{n} раза'],visits_other:['{n} visits','{n} dəfə','{n} раз'],leftDays:['{a} AZN left · {d} days','{a} AZN qalıb · {d} gün','Осталось {a} AZN · дней: {d}'],overBy:['{a} AZN over budget','Büdcədən {a} AZN artıq','Бюджет превышен на {a} AZN'],
useArchive:['Use or archive','İstifadə et və ya arxivlə','Использовать или в архив'],archiveGoal:['Archive this goal','Məqsədi arxivlə','Отправить цель в архив'],archiveHint:['You reached {g}. Archive it to keep it out of the way; the amount stays in the history.','{g} məqsədinə çatdın. Arxivləsən, siyahıdan çıxacaq; məbləğ tarixçədə qalır.','Цель «{g}» достигнута. В архиве она не мешает; сумма останется в истории.'],archived:['Archived','Arxiv','Архив'],
apT:['Apple Pay automation','Apple Pay avtomatlaşdırması','Автоматизация Apple Pay'],apWeb:['Automatic Apple Pay recording works in the iPhone app.','Apple Pay ödənişlərinin avtomatik yazılması iPhone tətbiqində işləyir.','Автоматическая запись Apple Pay работает в приложении для iPhone.'],
display:['Display','Görünüş','Экран'],moreS:['More','Digər','Ещё'],replace:['Replace','Əvəz et','Заменить'],sameDaysP:['Same days of {p}: {a} AZN','{p}, eyni günlər: {a} AZN','Те же дни ({p}): {a} AZN'],shareOf:['{p}% of spending','Xərclərin {p}%-i','{p}% расходов'],clearFilter:['Show everything','Hamısını göstər','Показать всё'],unpaid:['{n}: payment removed','{n}: ödəniş silindi','{n}: оплата удалена'],
subs:['Subscriptions','Abunəliklər','Подписки'],reports:['Reports','Hesabatlar','Отчёты'],plan:['Plan','Plan','План'],settings:['Settings','Ayarlar','Настройки'],
add:['Add','Əlavə et','Добавить'],allCards:['All cards','Bütün kartlar','Все карты'],cash:['Cash','Nağd','Наличные'],
spentIn:['Spent in {m}','{m} xərcləri','Расходы за {m}'],income:['Income','Gəlir','Доход'],expense:['Expense','Xərc','Расход'],transfer:['Transfer','Köçürmə','Перевод'],saved:['Saved','Qənaət','Сбережено'],
safe:['Safe to spend today','Bu gün xərcləyə bilərsən','Можно потратить сегодня'],safeHint:['From your {b} AZN budget, {d} days left','{b} AZN büdcədən, {d} gün qalıb','Из бюджета {b} AZN, осталось дней: {d}'],
dueSoon:['Due soon','Tezliklə ödəniləcək','Скоро оплата'],markPaid:['Mark as paid','Ödənildi','Отметить оплату'],latest:['Latest','Son əməliyyatlar','Последние'],seeAll:['See all','Hamısı','Все'],
overdue:['Overdue','Gecikib','Просрочено'],upcoming:['Upcoming','Qarşıdan gələn','Предстоящие'],paidMonth:['Paid this month','Bu ay ödənilib','Оплачено в этом месяце'],
dueOn:['due {d}','son tarix {d}','до {d}'],wasDue:['was due {d}','{d} ödənilməli idi','нужно было {d}'],paidOn:['paid {d}','{d} ödənilib','оплачено {d}'],tomorrow:['tomorrow','sabah','завтра'],
addSub:['Add subscription','Abunəlik əlavə et','Добавить подписку'],editSub:['Edit subscription','Abunəliyə düzəliş','Изменить подписку'],subsNote:['Nothing is recorded until you tap Mark as paid.','"Ödənildi" basana qədər heç nə yazılmır.','Ничего не записывается, пока вы не отметите оплату.'],perMonth:['About {a} AZN a month','Ayda təxminən {a} AZN','Около {a} AZN в месяц'],noSubs:['No subscriptions yet.','Hələ abunəlik yoxdur.','Подписок пока нет.'],
day:['Day','Gün','День'],week:['Week','Həftə','Неделя'],month:['Month','Ay','Месяц'],totalSpent:['Spent','Xərc','Потрачено'],byCat:['By category','Kateqoriyalar üzrə','По категориям'],topMerch:['Top places','Ən çox xərclənən yerlər','Где тратили больше всего'],
vsWhat:['Change compared with {p}','{p} ilə müqayisə','Сравнение с периодом {p}'],dailyAvg:['Daily average {a} AZN','Gündəlik orta {a} AZN','В среднем {a} AZN в день'],noSpend:['No spending in this period','Bu dövrdə xərc yoxdur','В этот период расходов нет'],tapBar:['Tap a bar to see that day.','Günü görmək üçün sütuna toxun.','Нажмите на столбец, чтобы открыть день.'],wholePeriod:['Whole period','Bütün dövr','Весь период'],vsDayAvg:['vs daily average','gündəlik orta ilə müqayisədə','к среднему за день'],pays_one:['{n} payment','{n} ödəniş','{n} платёж'],pays_few:['{n} payments','{n} ödəniş','{n} платежа'],pays_many:['{n} payments','{n} ödəniş','{n} платежей'],pays_other:['{n} payments','{n} ödəniş','{n} платежа'],overDayBud:['{a} AZN over the daily budget','gündəlik büdcədən {a} AZN çox','на {a} AZN больше дневного бюджета'],underDayBud:['{a} AZN under the daily budget','gündəlik büdcədən {a} AZN az','на {a} AZN меньше дневного бюджета'],noPlaces:['No places recorded for {c}.','{c} üçün yer qeyd olunmayıb.','Для «{c}» мест нет.'],scrubHint:['Drag your finger across the bars to see each day.','Hər günü görmək üçün barmağını sütunlar üzərində sürüşdür.','Проведите пальцем по столбцам, чтобы увидеть каждый день.'],dayBudget:['Daily budget {a} AZN','Gündəlik büdcə {a} AZN','Дневной бюджет {a} AZN'],openDay:['Open day','Günü aç','Открыть день'],morePays:['+{n} more','+{n} daha','ещё {n}'],dayNone:['No spending','Xərc yoxdur','Расходов нет'],seeAllN:['See all ({n})','Hamısına bax ({n})','Показать все ({n})'],cmpFew:['Too little history for {p} to compare.','{p} üçün müqayisəyə kifayət qədər məlumat yoxdur.','За {p} слишком мало данных для сравнения.'],tapSlice:['Tap a slice or a row to see its payments.','Ödənişləri görmək üçün dilimə və ya sətrə toxun.','Нажмите на сегмент или строку, чтобы увидеть платежи.'],
type:['Type','Növ','Тип'],category:['Category','Kateqoriya','Категория'],wallet:['Wallet','Hesab','Кошелёк'],from:['From','Haradan','Откуда'],to:['To','Haraya','Куда'],
note:['Note or place (optional)','Qeyd və ya yer (istəyə görə)','Заметка или место (необязательно)'],date:['Date','Tarix','Дата'],time:['Time','Saat','Время'],today:['Today','Bu gün','Сегодня'],yesterday:['Yesterday','Dünən','Вчера'],otherDate:['Other date','Başqa tarix','Другая дата'],more:['More','Daha çox','Ещё'],less:['Fewer','Az göstər','Меньше'],
settle:['Settle up with a friend','Dostla hesablaşma','Расчёт с другом'],settleHint:['You are paying a friend back for your share. It counts as spending in this category, not a plain transfer.','Dostuna öz payını qaytarırsan. Bu, sadə köçürmə yox, bu kateqoriyada xərc sayılır.','Вы возвращаете другу свою долю. Это считается расходом в этой категории, а не простым переводом.'],friend:["Friend's name","Dostun adı",'Имя друга'],friendTo:['To {n}, settle up','{n}, hesablaşma','{n}, расчёт'],
save:['Save','Yadda saxla','Сохранить'],cancel:['Close','Bağla','Закрыть'],undo:['Undo','Geri qaytar','Отменить'],savedT:['Saved','Yadda saxlandı','Сохранено'],deleted:['Deleted','Silindi','Удалено'],selectB:['Select','Seç','Выбрать'],place:['Place or merchant','Yer və ya satıcı','Место или продавец'],memo:['Note','Qeyd','Заметка'],tags:['Tags','Etiketlər','Метки'],tagsHint:['Separated by commas','Vergüllə ayır','Через запятую'],attention:['Needs a look','Baxmaq lazımdır','Нужно проверить'],isThisSub:['Is this your {n} subscription?','Bu, {n} abunəliyindir?','Это ваша подписка {n}?'],yesPaid:['Yes, mark as paid','Bəli, ödənildi','Да, отметить оплату'],no:['No','Xeyr','Нет'],checkAznT:['Check the AZN amount: {n}','AZN məbləğini yoxla: {n}','Проверьте сумму в AZN: {n}'],checkAznH:['{o} was estimated as {a}. Tap to enter what the bank took.','{o} təxminən {a} hesablanıb. Bankın tutduğunu yazmaq üçün toxun.','{o} примерно равно {a}. Нажмите, чтобы ввести списанную сумму.'],useExisting:['The payment {n} ({a}) will be marked as this subscription.','{n} ({a}) ödənişi bu abunəlik kimi qeyd olunacaq.','Платёж {n} ({a}) будет отмечен как эта подписка.'],allCats:['All categories','Bütün kateqoriyalar','Все категории'],dragHint:['Drag ⠿ to change the order.','Sıranı dəyişmək üçün ⠿ işarəsini sürüşdür.','Перетащите ⠿, чтобы изменить порядок.'],moveH:['Move {n}','{n} köçür','Переместить {n}'],selAll:['Select all','Hamısını seç','Выбрать все'],deselAll:['Deselect all','Seçimi ləğv et','Снять выбор'],doneB:['Done','Hazır','Готово'],selItems:['Select items','Əməliyyatları seç','Выберите операции'],nSel:['{n} selected','{n} seçilib','Выбрано: {n}'],tapSel:['Tap transactions to select','Seçmək üçün əməliyyatlara toxun','Нажмите на операции, чтобы выбрать'],selSum:['{n} selected · spent {s}','{n} seçilib · xərc {s}','Выбрано: {n} · расход {s}'],delN:['Delete {n}','{n} sil','Удалить ({n})'],delAsk:['Delete {n} transactions? Wallet balances and reports will update.','{n} əməliyyat silinsin? Hesab qalıqları və hesabatlar yenilənəcək.','Удалить операции ({n})? Балансы и отчёты обновятся.'],deletedN:['{n} deleted','{n} silindi','Удалено: {n}'],markedPaid:['{n} marked as paid','{n} ödənildi','{n}: оплачено'],paidDate:['Date paid','Ödəniş tarixi','Дата оплаты'],dueDate:['Due date','Son tarix','Срок оплаты'],changeDate:['Change date','Tarixi dəyiş','Изменить дату'],
spToggle:['Split with friends','Dostlarla böl','Разделить с друзьями'],spToggleH:['Friends will pay you back part of this','Dostların bunun bir hissəsini sənə qaytaracaq','Друзья вернут вам часть суммы'],spWho:['Who owes you, and how much','Kim sənə borcludur və nə qədər','Кто вам должен и сколько'],spName:['Name (optional)','Ad (istəyə görə)','Имя (необязательно)'],friendN:['Friend {n}','Dost {n}','Друг {n}'],spOwes:['Owes, AZN','Borcu, AZN','Должен, AZN'],spAdd:['Add friend','Dost əlavə et','Добавить друга'],spRemove:['Remove friend','Dostu sil','Убрать друга'],spEven:['Split evenly ({n} people)','Bərabər böl ({n} nəfər)','Поровну ({n} чел.)'],spMine:['My share','Mənim payım','Моя доля'],spTooMuch:["Friends can't owe more than you paid.",'Dostların borcu ödədiyindən çox ola bilməz.','Друзья не могут быть должны больше, чем вы заплатили.'],spAddHint:['Spending counts the full {a} until friends pay back. {o} goes to "Owed to me". Paybacks are not income.','Dostlar qaytarana qədər xərcdə tam {a} sayılır. {o} «Mənə borclar» siyahısına düşür. Qaytarılan pul gəlir sayılmır.','Пока друзья не вернут, в расходах учитывается вся сумма {a}. {o} попадает в «Мне должны». Возвраты не считаются доходом.'],spTotal:['Amount I paid, AZN','Ödədiyim məbləğ, AZN','Я заплатил(а), AZN'],stOwed:['owes you','borcludur','должен'],stPaid:['paid back','qaytarıb','вернул(а)'],stForg:['forgiven','bağışlanıb','прощено'],spGot:['Got paid back','Pulu qaytardı','Вернул(а) деньги'],spInto:['Paid back into','Hara qaytardı','Куда вернул(а)'],spForgive:['Forgive','Bağışla','Простить'],spStill:['Still owes','Hələ borcludur','Ещё должен'],paybackTr:['{n} paid back','{n} borcu qaytardı','{n} вернул(а) долг'],owedT:['Owed to me','Mənə borclar','Мне должны'],owedTot:['Still owed','Hələ qaytarılmayıb','Ещё не вернули'],owedH:['Spending counts the full bill until a friend pays back. Paybacks go back into your wallet and are not income.','Dost qaytarana qədər xərcdə tam məbləğ sayılır. Qaytarılan pul hesabına düşür və gəlir sayılmır.','Пока друг не вернёт, в расходах учитывается вся сумма. Возвраты попадают в кошелёк и не считаются доходом.'],owedNone:['Nobody owes you anything.','Heç kim sənə borclu deyil.','Никто вам не должен.'],spLineOwed:['paid {p} · {o} owed','ödənilib {p} · borc {o}','оплачено {p} · долг {o}'],spLineBack:['paid {p} · {b} back','ödənilib {p} · qaytarılıb {b}','оплачено {p} · вернули {b}'],paidBackT:['{n} paid back. This expense is now {a}.','{n} pulu qaytardı. Bu xərc indi {a}.','{n} вернул(а) деньги. Теперь расход: {a}.'],forgivenT:['Forgiven. {a} stays your spending.','Bağışlandı. {a} sənin xərcin olaraq qalır.','Прощено. {a} остаётся вашим расходом.'],linkedT:['Counted as a payback, not income.','Gəlir yox, borcun qaytarılması kimi sayıldı.','Учтено как возврат долга, а не доход.'],isPayback:['Is this {n} paying you back for {p}?','Bu, {n} {p} üçün borcunu qaytarır?','Это {n} возвращает долг за {p}?'],isPaybackH:['+{a} came in on {w} · {f}','+{a} {w} hesabına daxil oldu · {f}','+{a} поступило на {w} · {f}'],yesPayback:['Yes, paid back','Bəli, qaytardı','Да, вернул(а)'],noIncome:["No, it's income",'Xeyr, bu gəlirdir','Нет, это доход'],
currency:['Currency','Valyuta','Валюта'],aznCharged:['AZN taken by the bank','Bankın tutduğu məbləğ, AZN','Списано банком, AZN'],fee:['Bank fee (optional)','Bank komissiyası (istəyə görə)','Комиссия банка (необязательно)'],feeHint:['The fee counts as spending in Bank fees. The transfer itself does not.','Komissiya "Bank komissiyaları"nda xərc sayılır. Köçürmənin özü yox.','Комиссия считается расходом в «Комиссии банка». Сам перевод нет.'],
search:['Search','Axtar','Поиск'],all:['All','Hamısı','Все'],transactions:['Transactions','Əməliyyatlar','Операции'],back:['Back','Geri','Назад'],del:['Delete','Sil','Удалить'],edit:['Edit entry','Düzəliş et','Изменить запись'],
manual:['Manual','Əl ilə','Вручную'],src_ap:['Apple Pay','Apple Pay','Apple Pay'],src_sp:['Spendee','Spendee','Spendee'],amount:['Amount','Məbləğ','Сумма'],atm:['Cash from ATM','Bankomatdan nağd','Снятие в банкомате'],sameWallet:['Pick two different wallets.','İki fərqli hesab seç.','Выберите разные кошельки.'],
shopRules:['Shop rules','Mağaza qaydaları','Правила магазинов'],shopRulesSub:['Which category each shop goes to','Hansı mağaza hansı kateqoriyaya düşür','Какой магазин в какую категорию'],rulesHint:['The app remembers the category you pick for a shop. Tap a rule to change or delete it.','Mağaza üçün seçdiyin kateqoriyanı tətbiq yadda saxlayır. Dəyişmək və ya silmək üçün qaydaya toxun.','Приложение запоминает категорию, выбранную для магазина. Нажмите на правило, чтобы изменить или удалить его.'],rulesEmpty:['No shop rules yet. When you pick a category for a shop, it shows up here.','Hələ qayda yoxdur. Mağaza üçün kateqoriya seçəndə burada görünəcək.','Правил пока нет. Когда вы выберете категорию для магазина, она появится здесь.'],rulesNoMatch:['No shops match.','Uyğun mağaza yoxdur.','Магазины не найдены.'],rulesSearch:['Search shops','Mağaza axtar','Поиск магазина'],alwaysAsk:['Always ask me','Hər dəfə soruş','Всегда спрашивать'],alwaysAskHint:['For shops that sell everything: payments go to Needs a category.','Hər şey satan mağazalar üçün: ödənişlər «Kateqoriya seç» siyahısına düşür.','Для магазинов, где продаётся всё: платежи попадут в «Выберите категорию».'],ruleDeleted:['Rule deleted','Qayda silindi','Правило удалено'],delRule:['Delete rule','Qaydanı sil','Удалить правило'],checkGuesses:['Check guessed payments','Təxmin edilən ödənişləri yoxla','Проверить угаданные платежи'],checkGuessesSub:['{n} Apple Pay payments sorted from the shop name','Mağaza adına görə çeşidlənmiş {n} Apple Pay ödənişi','Платежей Apple Pay, разобранных по названию магазина: {n}'],guessTitle:['Guessed payments','Təxmin edilən ödənişlər','Угаданные платежи'],guessHint:['The app picked these categories from the shop name. Tap ✓ if it\'s right, or tap the payment to change it.','Tətbiq bu kateqoriyaları mağaza adına görə seçib. Düzgündürsə ✓ toxun, yoxsa dəyişmək üçün ödənişə toxun.','Приложение выбрало эти категории по названию магазина. Нажмите ✓, если всё верно, или нажмите на платёж, чтобы изменить.'],guessOk:['Category is right','Kateqoriya düzgündür','Категория верна'],guessAllOk:['All right','Hamısı düzgündür','Всё верно'],guessNone:['Nothing to check.','Yoxlanacaq bir şey yoxdur.','Проверять нечего.'],guessDone:['Marked as checked','Yoxlanıldı','Отмечено как проверенное'],moveQ:['Move the other {m} payments ({n}) to {c} too?','Digər {m} ödənişləri ({n}) də {c} kateqoriyasına keçsin?','Перенести и другие платежи {m} ({n}) в «{c}»?'],moveAll:['Move all','Hamısını köçür','Перенести все'],moveOne:['Only this one','Yalnız bunu','Только этот'],moveDone:['Moved {n} more to {c}','Daha {n} ödəniş {c} kateqoriyasına keçdi','Ещё {n} перенесено в «{c}»'],
learn:['Later {m} payments will go to {c} too.','Sonrakı {m} ödənişləri də {c} olacaq.','Следующие платежи {m} тоже пойдут в {c}.'],autoCat:['Category picked from the place name.','Kateqoriya yerin adına görə seçildi.','Категория выбрана по названию места.'],
noEntries:['No entries yet. Tap Add to record your first payment.','Hələ əməliyyat yoxdur. İlk ödənişi yazmaq üçün "Əlavə et"-ə toxun.','Записей пока нет. Нажмите «Добавить», чтобы записать первый платёж.'],
planIntro:['Everything here is optional. Add only what helps you.','Burada hər şey istəyə bağlıdır. Yalnız lazım olanı əlavə et.','Здесь всё необязательно. Добавьте только то, что помогает.'],
budget:['Monthly budget','Aylıq büdcə','Месячный бюджет'],budgetHint:['Shows "Safe to spend today" on Home.','Əsas ekranda "Bu gün xərcləyə bilərsən" göstərir.','Показывает «Можно потратить сегодня» на главной.'],setBudget:['Set a monthly budget','Aylıq büdcə təyin et','Задать месячный бюджет'],
limits:['Category limits','Kateqoriya limitləri','Лимиты по категориям'],limitHint:['The bar turns orange at 80%.','80%-də zolaq narıncı olur.','На 80% полоса становится оранжевой.'],addLimit:['Add a limit','Limit əlavə et','Добавить лимит'],
goals:['Savings goals','Yığım məqsədləri','Цели накоплений'],addGoal:['Add a goal','Məqsəd əlavə et','Добавить цель'],addMoney:['Put money aside','Pul ayır','Отложить деньги'],remove:['Remove','Sil','Убрать'],goalName:['Goal name','Məqsədin adı','Название цели'],target:['Target, AZN','Hədəf, AZN','Цель, AZN'],
spentOf:['{s} of {l} AZN','{s} / {l} AZN','{s} из {l} AZN'],left:['{a} AZN left','{a} AZN qalıb','Осталось {a} AZN'],over:['{a} AZN over the limit','Limitdən {a} AZN artıq','Превышено на {a} AZN'],near:['80% used','80% istifadə olunub','Использовано 80%'],
language:['Language','Dil','Язык'],appearance:['Appearance','Görünüş','Оформление'],auto:['Automatic','Avtomatik','Авто'],light:['Light','İşıqlı','Светлая'],dark:['Dark','Qaranlıq','Тёмная'],
large:['Larger text','Böyük şrift','Крупный текст'],largeHint:['Makes all text bigger.','Bütün yazıları böyüdür.','Делает весь текст крупнее.'],
walletsCats:['Wallets and categories','Hesablar və kateqoriyalar','Кошельки и категории'],wallets:['Wallets','Hesablar','Кошельки'],categories:['Categories','Kateqoriyalar','Категории'],
import:['Import from Spendee','Spendee-dən idxal','Импорт из Spendee'],export:['Export','İxrac','Экспорт'],exportSub:['Excel or CSV','Excel və ya CSV','Excel или CSV'],
thisMonth:['This month','Bu ay','Этот месяц'],lastMonth:['Last month','Keçən ay','Прошлый месяц'],allTime:['Everything','Hamısı','Всё'],rows:['{n} rows, one per entry','{n} sətir, hər əməliyyat üçün bir','Строк: {n}, по одной на запись'],
format:['Format','Format','Формат'],download:['Download {f}','{f} yüklə','Скачать {f}'],exportDone:['{f} downloaded.','{f} yükləndi.','Файл {f} скачан.'],
spendeeHint:['In Spendee, export your data as a CSV file. Then choose that file here.','Spendee-də məlumatını CSV faylı kimi ixrac et. Sonra həmin faylı burada seç.','Экспортируйте данные из Spendee в файл CSV и выберите его здесь.'],chooseFile:['Choose CSV file','CSV faylı seç','Выбрать файл CSV'],
found:['{n} entries, {a} to {b}','{n} əməliyyat, {a} – {b}','Записей: {n}, {a} – {b}'],skipped:['{n} lines skipped (transfers or unreadable).','{n} sətir buraxıldı (köçürmələr və ya oxunmayan).','Пропущено строк: {n} (переводы или нечитаемые).'],dupes:['{n} were imported before and will be skipped.','{n} əvvəl idxal olunub, buraxılacaq.','{n} уже импортированы и будут пропущены.'],
importInto:['Put Spendee wallet "{w}" into','Spendee hesabı "{w}" bura yazılsın','Кошелёк Spendee «{w}» записать в'],match:['Match Spendee categories','Spendee kateqoriyalarını uyğunlaşdır','Сопоставьте категории Spendee'],doImportN:['Import {n} entries','{n} əməliyyatı idxal et','Импортировать записей: {n}'],importedN:['{n} entries imported','{n} əməliyyat idxal olundu','Импортировано записей: {n}'],
badFile:['This file could not be read.','Bu fayl oxunmadı.','Не удалось прочитать файл.'],missingCols:['The file has no {c} column.','Faylda {c} sütunu yoxdur.','В файле нет столбца {c}.'],
name:['Name','Ad','Название'],price:['Price','Qiymət','Цена'],billDay:['Billing day','Ödəniş günü','День оплаты'],payFrom:['Pay from','Hansı hesabdan','Оплатить с'],
needName:['Enter a name.','Ad yaz.','Введите название.'],needAmount:['Enter an amount.','Məbləğ yaz.','Введите сумму.'],
addWallet:['Add a wallet','Hesab əlavə et','Добавить кошелёк'],editWallet:['Edit wallet','Hesaba düzəliş','Изменить кошелёк'],kindCard:['Card','Kart','Карта'],kindCash:['Cash','Nağd','Наличные'],
startBal:['Starting balance, AZN','Başlanğıc qalıq, AZN','Начальный остаток, AZN'],startBalHint:['What was on it before your first entry here.','İlk əməliyyatdan əvvəl orada olan məbləğ.','Сколько было до первой записи здесь.'],
hideWallet:['Hide wallet','Hesabı gizlət','Скрыть кошелёк'],hidden:['Hidden','Gizli','Скрыт'],showAgain:['Show again','Yenidən göstər','Показать снова'],walletInUse:['It has entries, so it is hidden, not deleted.','Əməliyyatları var, ona görə silinmir, gizlədilir.','В нём есть записи, поэтому он скрыт, а не удалён.'],
addCat:['Add a category','Kateqoriya əlavə et','Добавить категорию'],editCat:['Edit category','Kateqoriyaya düzəliş','Изменить категорию'],color:['Colour','Rəng','Цвет'],icon:['Icon','İkon','Значок'],hideCat:['Hide category','Kateqoriyanı gizlət','Скрыть категорию'],catHint:['Hidden categories stay on old entries.','Gizli kateqoriyalar köhnə əməliyyatlarda qalır.','Скрытые категории остаются в старых записях.'],
rates:['Exchange rates','Valyuta məzənnələri','Курсы валют'],ratesHint:['How many AZN one unit costs. Used to estimate payments in other currencies; you can always type what the bank really took.','Bir vahid neçə AZN-dir. Digər valyutada ödənişləri təxmin etmək üçün; bankın tutduğu məbləği həmişə özün yaza bilərsən.','Сколько AZN стоит одна единица. Нужно для оценки платежей в других валютах; реальную сумму банка всегда можно ввести вручную.'],
data:['Your data','Məlumatların','Ваши данные'],dataHint:['Saved only in this browser on this device. Save a backup now and then; you can also use it to move to another device.','Yalnız bu cihazda, bu brauzerdə saxlanılır. Vaxtaşırı ehtiyat nüsxə saxla; başqa cihaza keçmək üçün də ondan istifadə edə bilərsən.','Хранится только в этом браузере на этом устройстве. Время от времени сохраняйте копию; с ней можно перейти на другое устройство.'],
backup:['Save a backup','Ehtiyat nüsxə saxla','Сохранить копию'],lastBackup:['Last backup: {d}','Son ehtiyat nüsxə: {d}','Последняя копия: {d}'],never:['never','heç vaxt','никогда'],restore:['Restore a backup','Ehtiyat nüsxəni bərpa et','Восстановить копию'],
restoreAsk:['Replace everything here with this backup?','Buradakı hər şey bu ehtiyat nüsxə ilə əvəz olunsun?','Заменить всё здесь этой копией?'],restored:['Backup restored','Ehtiyat nüsxə bərpa olundu','Копия восстановлена'],
erase:['Erase all data','Bütün məlumatı sil','Стереть все данные'],eraseAsk:['Erase all entries, wallets and settings in this browser? This cannot be undone.','Bu brauzerdəki bütün əməliyyatlar, hesablar və ayarlar silinsin? Bunu geri qaytarmaq olmur.','Стереть все записи, кошельки и настройки в этом браузере? Это нельзя отменить.'],
install:['Put it on your Home Screen','Əsas ekrana əlavə et','Добавить на экран «Домой»'],installHint:['On iPhone: open this site in Safari, tap Share, then Add to Home Screen. It opens like an app, works offline, and Safari keeps its data safe.','iPhone-da: saytı Safari-də aç, Paylaş düyməsinə, sonra "Əsas ekrana" toxun. Tətbiq kimi açılır, internetsiz işləyir və Safari məlumatı qoruyur.','На iPhone: откройте сайт в Safari, нажмите «Поделиться», затем «На экран „Домой“». Он откроется как приложение, работает без интернета, и Safari сохранит данные.'],installBtn:['Install app','Tətbiqi quraşdır','Установить'],
noStorage:['This browser is not saving data (private mode?). Entries will be lost when you close it.','Bu brauzer məlumatı saxlamır (gizli rejim?). Bağlayanda əməliyyatlar itəcək.','Браузер не сохраняет данные (приватный режим?). Записи пропадут после закрытия.'],
welcome:['Welcome','Xoş gəldin','Добро пожаловать'],onbIntro:['A simple budget in AZN. Everything you enter stays in this browser on this device.','AZN ilə sadə büdcə. Daxil etdiyin hər şey bu cihazda, bu brauzerdə qalır.','Простой бюджет в AZN. Всё, что вы вводите, остаётся в этом браузере на этом устройстве.'],
onbWallets:['Your wallets','Hesabların','Ваши кошельки'],onbWalletsHint:['One for each bank card, plus cash. Enter what is on each one today; you can change it later.','Hər bank kartı üçün bir, üstəgəl nağd. Hər birində bu gün nə qədər olduğunu yaz; sonra dəyişə bilərsən.','По одному на каждую карту и наличные. Укажите, сколько на каждом сегодня; потом можно изменить.'],
cardName:['Card name','Kartın adı','Название карты'],balToday:['AZN today','Bu gün, AZN','Сегодня, AZN'],addCard:['Add a card','Kart əlavə et','Добавить карту'],start:['Start','Başla','Начать'],
trySample:['Try it with sample data first','Əvvəlcə nümunə məlumatla yoxla','Сначала попробовать на примере'],sampleOn:['You are looking at sample data.','Nümunə məlumata baxırsan.','Вы смотрите пример данных.'],startOwn:['Start with my own data','Öz məlumatımla başla','Начать со своих данных'],
cat_restaurant:['Restaurant','Restoran','Рестораны'],cat_groceries:['Groceries','Ərzaq','Продукты'],cat_transport:['Public transport','İctimai nəqliyyat','Общ. транспорт'],cat_car:['Car','Avtomobil','Автомобиль'],cat_shopping:['Shopping','Alış-veriş','Покупки'],cat_home:['Home','Ev','Дом'],cat_bills:['Bills and utilities','Kommunal','Коммунальные'],cat_subs:['Subscriptions','Abunəliklər','Подписки'],cat_health:['Health','Sağlamlıq','Здоровье'],cat_fun:['Entertainment','Əyləncə','Развлечения'],cat_travel:['Travel','Səyahət','Путешествия'],cat_edu:['Education','Təhsil','Образование'],cat_gifts:['Gifts','Hədiyyələr','Подарки'],cat_fees:['Bank fees','Bank komissiyaları','Комиссии банка'],cat_other:['Other','Digər','Другое'],
cat_salary:['Salary','Maaş','Зарплата'],cat_giftsIn:['Gifts received','Alınan hədiyyələr','Полученные подарки'],cat_refunds:['Refunds','Geri ödəmələr','Возвраты'],cat_otherIn:['Other income','Digər gəlir','Другой доход'],cat_taxi:['Taxi','Taksi','Такси'],cat_bakery:['Bakery','Çörəkxana','Пекарня'],cat_mobileInternet:['Mobile and internet','Mobil və internet','Связь и интернет'],cat_clothing:['Clothing','Geyim','Одежда'],cat_beauty:['Beauty and care','Gözəllik və baxım','Красота и уход'],cat_sport:['Sport','İdman','Спорт'],cat_kids:['Kids','Uşaqlar','Дети'],cat_pets:['Pets','Ev heyvanları','Питомцы'],cat_freelance:['Freelance and side income','Əlavə gəlir','Доп. доход'],cat_cashbackInterest:['Cashback and interest','Keşbek və faiz','Кэшбэк и проценты'],
col_date:['Date','Tarix','Дата'],col_time:['Time','Saat','Время'],col_type:['Type','Növ','Тип'],col_cat:['Category','Kateqoriya','Категория'],col_wallet:['Wallet','Hesab','Кошелёк'],col_to:['To wallet','Hansı hesaba','В кошелёк'],col_amt:['Amount (AZN)','Məbləğ (AZN)','Сумма (AZN)'],col_orig:['Original amount','İlkin məbləğ','Исходная сумма'],col_cur:['Currency','Valyuta','Валюта'],col_note:['Place or note','Yer və ya qeyd','Место или заметка'],col_src:['Source','Mənbə','Источник'],sheet:['Entries','Əməliyyatlar','Операции']
};
const LI = { en: 0, az: 1, ru: 2 }, LOC = { en: 'en-GB', az: 'az-Latn-AZ', ru: 'ru-RU' };
const t = (k, v) => { const r = D[k]; let s = r ? (r[LI[S.lang]] ?? r[0]) : k; if (v) for (const x in v) s = s.split('{' + x + '}').join(v[x]); return s; };
const loc = () => LOC[S.lang] || 'en-GB';
// Counted words: "1 visit", "3 visits"; in Russian "1 раз", "3 раза", "5 раз".
const tn = (k, n) => { let f = 'other'; try { f = new Intl.PluralRules(loc()).select(n); } catch (e) {} return t(D[k + '_' + f] ? k + '_' + f : k + '_other', { n }); };
const nf = (n, f) => { try { return new Intl.NumberFormat(loc(), { minimumFractionDigits: f, maximumFractionDigits: f }).format(n); } catch (e) { return n.toFixed(f); } };
const fmt = n => nf(n, 2), fmt0 = n => nf(Math.round(n), 0);
/* ---------- dates in the app's language ----------
   Month and weekday names are written out here rather than taken from the browser,
   because many browsers have no Azerbaijani date names and show things like "M11 19, Thu". */
const DN = {
  en: { m: ['January','February','March','April','May','June','July','August','September','October','November','December'],
        mg: null, ms: ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'],
        w: ['Sunday','Monday','Tuesday','Wednesday','Thursday','Friday','Saturday'], ws: ['Sun','Mon','Tue','Wed','Thu','Fri','Sat'] },
  az: { m: ['yanvar','fevral','mart','aprel','may','iyun','iyul','avqust','sentyabr','oktyabr','noyabr','dekabr'],
        mg: null, ms: ['yan','fev','mar','apr','may','iyn','iyl','avq','sen','okt','noy','dek'],
        w: ['bazar','bazar ertəsi','çərşənbə axşamı','çərşənbə','cümə axşamı','cümə','şənbə'], ws: ['B.','B.e.','Ç.a.','Ç.','C.a.','C.','Ş.'] },
  ru: { m: ['январь','февраль','март','апрель','май','июнь','июль','август','сентябрь','октябрь','ноябрь','декабрь'],
        mg: ['января','февраля','марта','апреля','мая','июня','июля','августа','сентября','октября','ноября','декабря'],
        ms: ['янв.','февр.','мар.','апр.','мая','июн.','июл.','авг.','сент.','окт.','нояб.','дек.'],
        w: ['воскресенье','понедельник','вторник','среда','четверг','пятница','суббота'], ws: ['вс','пн','вт','ср','чт','пт','сб'] }
};
const dn = () => DN[S.lang] || DN.en;
// Weekday first in every language: "Thursday, 19 November" · "Cümə axşamı, 19 noyabr" · "Четверг, 19 ноября"
const fullDate = (d, withYear) => {
  const n = dn(), y = withYear ? ' ' + d.getFullYear() : '';
  return `${n.w[d.getDay()]}, ${d.getDate()} ${(n.mg || n.m)[d.getMonth()]}${y}`;
};
// "19 Nov" · "19 noy" · "19 нояб."
const shortDate = d => `${d.getDate()} ${dn().ms[d.getMonth()]}`;
// "November 2026" · "Noyabr 2026" · "Ноябрь 2026"
const monthYear = d => cap(dn().m[d.getMonth()]) + ' ' + d.getFullYear();
// "17–23 Nov" in one month, "28 Oct – 3 Nov" across two
const dateRange = (s, e) => s.getMonth() === e.getMonth() && s.getFullYear() === e.getFullYear()
  ? `${s.getDate()}–${e.getDate()} ${dn().ms[e.getMonth()]}` : `${shortDate(s)} – ${shortDate(e)}`;
const cap = s => s.charAt(0).toUpperCase() + s.slice(1);
const monthName = d => { const m = dn().m[d.getMonth()]; return S.lang === 'ru' ? m : cap(m); };
const short = s => shortDate(parse(s));
const dayLabel = s => s === TD ? t('today') : s === iso(addDays(TODAY, -1)) ? t('yesterday') : cap(fullDate(parse(s), s.slice(0, 4) !== TD.slice(0, 4)));

/* ---------- icons (24px line icons) ---------- */
const P = {rest:'M7 3v8M5 3v4a2 2 0 004 0V3M7 11v10M17 3c-2 0-3 3-3 6s1 3 3 3v9',groc:'M4 9h16l-2 11H6zM8 9l4-6 4 6',bus:'M6 4h12v13H6zM6 12h12M8 20v-3M16 20v-3',car:'M3 15l2-6h14l2 6v4H3zM7 19v2M17 19v2M3 15h18',bag:'M5 8h14l-1 13H6zM9 8a3 3 0 016 0',home:'M3 11l9-8 9 8M5 10v10h14V10',bolt:'M13 2L4 14h7l-1 8 9-12h-7z',rep:'M4 12a8 8 0 0114-5l2-2v6h-6M20 12a8 8 0 01-14 5l-2 2v-6h6',heart:'M12 20s-8-5-8-11a4.5 4.5 0 018-3 4.5 4.5 0 018 3c0 6-8 11-8 11z',play:'M6 4l13 8-13 8z',globe:'M12 3a9 9 0 100 18 9 9 0 000-18zM3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18',book:'M12 7v13M4 5h5a3 3 0 013 3 3 3 0 013-3h5v13h-6a2 2 0 00-2 2 2 2 0 00-2-2H4z',gift:'M4 10h16v11H4zM3 7h18v3H3zM12 7v14M12 7C10 3 7 4 8 6M12 7c2-4 5-3 4-1',pct:'M19 5L5 19M7 5a2 2 0 100 4 2 2 0 000-4zM17 15a2 2 0 100 4 2 2 0 000-4z',dots:'M6 12h.01M12 12h.01M18 12h.01',inc:'M12 3v12M7 10l5 5 5-5M4 20h16',tr:'M4 8h15l-4-4M20 16H5l4 4',card:'M3 6h18v12H3zM3 10h18M7 15h4',cash:'M3 7h18v10H3zM12 9.5a2.5 2.5 0 100 5 2.5 2.5 0 000-5z',chev:'M9 5l7 7-7 7',left:'M15 5l-7 7 7 7',
tag:'M3 12V3h9l9 9-9 9zM7.5 7.5h.01',cup:'M4 8h13v6a5 5 0 01-5 5H9a5 5 0 01-5-5zM17 10h2a2 2 0 010 4h-2M8 3v2M12 3v2',shirt:'M8 3L3 7l3 3 2-1v12h8V9l2 1 3-3-5-4a4 4 0 01-8 0z',plane:'M3 13l18-8-6 16-3-7z',dumb:'M6 7v10M3 9v6M18 7v10M21 9v6M6 12h12',paw:'M12 14c-3 0-6 3-6 5s2 2 6 2 6 0 6-2-3-5-6-5zM5 9h.01M9 5h.01M15 5h.01M19 9h.01',kid:'M12 3a3 3 0 100 6 3 3 0 000-6zM6 21v-5a6 6 0 0112 0v5',phone:'M7 2h10v20H7zM11 18h2',dl:'M12 3v12M7 10l5 5 5-5M4 21h16',up:'M12 21V9M7 14l5-5 5 5M4 3h16',sun:'M12 7a5 5 0 100 10 5 5 0 000-10zM12 1v2M12 21v2M4.2 4.2l1.4 1.4M18.4 18.4l1.4 1.4M1 12h2M21 12h2M4.2 19.8l1.4-1.4M18.4 5.6l1.4-1.4',
t_home:'M3 11l9-8 9 8M5 10v10h5v-6h4v6h5V10',wallets:'M3 7h18v12H3zM3 11h18M16 15h2M6 7V5h12v2',bell:'M6 16V11a6 6 0 0112 0v5l2 2H4zM10 20a2 2 0 004 0',alert:'M12 3L2 20h20zM12 10v4M12 17v.5',check:'M5 12.5l4.5 4.5L19 7.5',cal:'M3 5h18v16H3zM3 10h18M8 3v4M16 3v4',arrdn:'M12 5v14M6 13l6 6 6-6',arrup:'M12 19V5M6 11l6-6 6 6',t_subs:'M4 12a8 8 0 0114-5l2-2v6h-6M20 12a8 8 0 01-14 5l-2 2v-6h6',t_rep:'M5 20V11M12 20V5M19 20v-6M3 20h18',t_plan:'M12 3a9 9 0 100 18 9 9 0 000-18zM12 8a4 4 0 100 8 4 4 0 000-8zM12 12h.01',t_set:'M4 7h9M17 7h3M4 17h3M11 17h9M15 5v4M9 15v4',lock:'M6 11h12v10H6zM8 11V8a4 4 0 018 0v3',spark:'M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8zM19 16l.7 1.8 1.8.7-1.8.7-.7 1.8-.7-1.8-1.8-.7 1.8-.7z',x:'M6 6l12 12M18 6L6 18',layers:'M12 3l9 5-9 5-9-5zM3 13l9 5 9-5'};
/* The icon drawings from the design page, used as they are. Older names point at them. */
const DP = {
  home:'<path d="M3.5 10.5 12 3.5l8.5 7V20a1 1 0 0 1-1 1h-5v-6h-5v6h-5a1 1 0 0 1-1-1z"/>',
  repeat:'<path d="M17 2.5l3 3-3 3"/><path d="M4 11.5V10a4.5 4.5 0 0 1 4.5-4.5H20"/><path d="M7 21.5l-3-3 3-3"/><path d="M20 12.5V14a4.5 4.5 0 0 1-4.5 4.5H4"/>',
  chart:'<path d="M5 20v-7"/><path d="M12 20V5"/><path d="M19 20v-10"/>',
  target:'<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/><circle cx="12" cy="12" r="1.2" fill="currentColor"/>',
  sliders:'<path d="M3 6h11M18 6h3M3 12h3M10 12h11M3 18h13M20 18h1"/><circle cx="16" cy="6" r="2"/><circle cx="8" cy="12" r="2"/><circle cx="18" cy="18" r="2"/>',
  plus:'<path d="M12 5v14M5 12h14"/>',
  cart:'<path d="M2.5 4h2.2l2.4 11a1 1 0 0 0 1 .8h9a1 1 0 0 0 1-.8L20 8H5.6"/><circle cx="9" cy="20" r="1.3" fill="currentColor"/><circle cx="17" cy="20" r="1.3" fill="currentColor"/>',
  fork:'<path d="M6 3v6.5a2.5 2.5 0 0 0 5 0V3"/><path d="M8.5 3v18"/><path d="M17.5 21V3c-2.3 1.2-3.5 4.3-3.5 8.5h3.5"/>',
  bus:'<rect x="4.5" y="3" width="15" height="14" rx="3"/><path d="M4.5 10.5h15M7.5 17v3.5M16.5 17v3.5"/><circle cx="8.3" cy="13.8" r=".9" fill="currentColor"/><circle cx="15.7" cy="13.8" r=".9" fill="currentColor"/>',
  car:'<path d="M3 15.5v-3l2-5.2A2 2 0 0 1 6.9 6h10.2a2 2 0 0 1 1.9 1.3l2 5.2v3a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1z"/><path d="M3.5 12h17M6 16.5V19M18 16.5V19"/>',
  percent:'<path d="M18.5 5.5l-13 13"/><circle cx="7" cy="7" r="2.3"/><circle cx="17" cy="17" r="2.3"/>',
  bag:'<path d="M5 8h14l-1.2 12.5H6.2z"/><path d="M9 10V6.5a3 3 0 0 1 6 0V10"/>',
  swap:'<path d="M4 8h15l-3.5-3.5"/><path d="M20 16H5l3.5 3.5"/>',
  income:'<path d="M12 3.5v12M6.5 10l5.5 5.5 5.5-5.5M5 20.5h14"/>',
  play:'<path d="M8 5.5l11 6.5-11 6.5z"/>',
  bolt:'<path d="M13 2.5 4.5 14H11l-1 7.5L19.5 10H13z"/>',
  dots:'<circle cx="6" cy="12" r="1.4" fill="currentColor"/><circle cx="12" cy="12" r="1.4" fill="currentColor"/><circle cx="18" cy="12" r="1.4" fill="currentColor"/>',
  heart:'<path d="M12 20s-7.5-4.6-7.5-10.2A4.2 4.2 0 0 1 12 7.3a4.2 4.2 0 0 1 7.5 2.5C19.5 15.4 12 20 12 20z"/>',
  plane:'<path d="M10.5 3.5c.8-.8 2.2-.8 3 0V9l7 4v2l-7-2v4.5l2.5 2V21L12 20l-4 1v-1.5l2.5-2V13l-7 2v-2l7-4z"/>',
  house:'<path d="M3.5 10.5 12 3.5l8.5 7V20h-17z"/>',
  bell:'<path d="M6 16.5V11a6 6 0 0 1 12 0v5.5l1.5 1.5h-15z"/><path d="M10 20.5a2 2 0 0 0 4 0"/>',
  check:'<path d="M5 12.5l4.5 4.5L19 7.5"/>',
  chev:'<path d="M9 5.5l6.5 6.5L9 18.5"/>',
  chevL:'<path d="M15 5.5 8.5 12l6.5 6.5"/>',
  card:'<rect x="2.5" y="5" width="19" height="14" rx="2.5"/><path d="M2.5 10h19M6.5 15h4"/>',
  cash:'<rect x="2" y="6" width="20" height="12" rx="2"/><circle cx="12" cy="12" r="2.6"/><path d="M5.5 9.5v5M18.5 9.5v5"/>',
  wallets:'<rect x="3" y="6" width="18" height="13" rx="2.5"/><path d="M3 10h18M16 14.5h2"/><path d="M6 6V5a1.5 1.5 0 0 1 1.5-1.5h9A1.5 1.5 0 0 1 18 5v1"/>',
  face:'<path d="M4 8.5V6a2 2 0 0 1 2-2h2.5M15.5 4H18a2 2 0 0 1 2 2v2.5M20 15.5V18a2 2 0 0 1-2 2h-2.5M8.5 20H6a2 2 0 0 1-2-2v-2.5"/><path d="M9 9v1.5M15 9v1.5M12 9v4.5h-1"/><path d="M9 16c1.6 1.2 4.4 1.2 6 0"/>',
  layers:'<path d="M12 3 2.5 8 12 13l9.5-5z"/><path d="M2.5 12.5 12 17.5l9.5-5"/><path d="M2.5 16.5 12 21.5l9.5-5"/>',
  upload:'<path d="M12 15.5V4M7 8.5l5-5 5 5M4.5 20h15"/>',
  download:'<path d="M12 4v11.5M7 10.5l5 5 5-5M4.5 20h15"/>',
  doc:'<path d="M14 3H6.5A1.5 1.5 0 0 0 5 4.5v15A1.5 1.5 0 0 0 6.5 21h11a1.5 1.5 0 0 0 1.5-1.5V8z"/><path d="M14 3v5h5M8.5 13h7M8.5 17h5"/>',
  table:'<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 9.5h18M3 14.5h18M9 4v16"/>',
  restore:'<path d="M4 12a8 8 0 1 0 2.5-5.8"/><path d="M4 3.5V8h4.5"/><path d="M12 8v4.5l3 2"/>',
  spark:'<path d="M12 2.5l1.9 5.6 5.6 1.9-5.6 1.9L12 17.5l-1.9-5.6L4.5 10l5.6-1.9z"/><path d="M18.5 16l.8 2.2 2.2.8-2.2.8-.8 2.2-.8-2.2-2.2-.8 2.2-.8z"/>',
  user:'<circle cx="12" cy="8" r="4"/><path d="M4.5 20.5c1-3.8 4.2-5.8 7.5-5.8s6.5 2 7.5 5.8"/>',
  users:'<circle cx="9" cy="8.5" r="3.5"/><path d="M2.5 19.5c.8-3.3 3.6-5 6.5-5s5.7 1.7 6.5 5"/><circle cx="17" cy="9" r="2.8"/><path d="M17.5 14.3c2.2.3 3.6 1.9 4 4.2"/>',
  back:'<path d="M21 5H8.5L2.5 12l6 7H21z"/><path d="M11.5 9l6 6M17.5 9l-6 6"/>',
  cal:'<rect x="3" y="5" width="18" height="16" rx="2.5"/><path d="M3 10h18M8 3v4M16 3v4"/>',
  note:'<path d="M4 6h16M4 12h16M4 18h10"/>',
  textsize:'<path d="M2.5 19 7.5 5.5 12.5 19M4.5 14h6"/><path d="M14 19l3.5-8.5L21 19M15.2 16.2h4.6"/>',
  globe:'<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c3 3.4 3 14.6 0 18M12 3c-3 3.4-3 14.6 0 18"/>',
  lock:'<rect x="5" y="11" width="14" height="10" rx="2.5"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
  alert:'<path d="M12 3.5 2.5 20h19z"/><path d="M12 10v4.5M12 17.2v.3"/>',
  clock:'<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3.5 2"/>',
  x:'<path d="M6 6l12 12M18 6 6 18"/>',
  arrowDn:'<path d="M12 5v14M6 13l6 6 6-6"/>',
  arrowUp:'<path d="M12 19V5M6 11l6-6 6 6"/>',
  trophy:'<path d="M7 4h10v5a5 5 0 0 1-10 0z"/><path d="M7 6H4v1.5A3.5 3.5 0 0 0 7.5 11M17 6h3v1.5a3.5 3.5 0 0 1-3.5 3.5M12 14v3.5M8.5 21h7M9.5 17.5h5"/>',
  undo:'<path d="M9 14 4 9l5-5"/><path d="M4 9h10.5a5.5 5.5 0 0 1 0 11H11"/>'
};
const DP_NAME = {rest:'fork',groc:'cart',bus:'bus',car:'car',bag:'bag',home:'house',bolt:'bolt',rep:'repeat',heart:'heart',play:'play',globe:'globe',pct:'percent',dots:'dots',inc:'income',tr:'swap',card:'card',cash:'cash',chev:'chev',left:'chevL',plane:'plane',dl:'download',up:'upload',t_home:'home',wallets:'wallets',bell:'bell',alert:'alert',check:'check',cal:'cal',arrdn:'arrowDn',arrup:'arrowUp',t_subs:'repeat',t_rep:'chart',t_plan:'target',t_set:'sliders',lock:'lock',spark:'spark',x:'x',layers:'layers'};
const svg = (p, c) => {
  if (p && p.startsWith('ph-')) return `<svg class="ph${c ? ' ' + c : ''}" viewBox="0 0 256 256" aria-hidden="true">${CI.paths[p.slice(3)] || CI.paths.tag || ''}</svg>`;
  const d = DP[DP_NAME[p] || p];
  return `<svg viewBox="0 0 24 24" aria-hidden="true"${c ? ` class="${c}"` : ''}>${d || `<path d="${P[p] || P.tag}"/>`}</svg>`;
};
const COLOR_CHOICES = ['#D2551E','#2F8A4E','#1F6FB2','#3F4A56','#B8336A','#9C4A1A','#C27A0E','#6A4BC4','#C4314B','#0E7C86','#4F5BD5','#5C7CFA','#A61E4D','#8A6A3A','#7A7274'];
// The colours built-in categories had before the burgundy redesign, so they can move to the new palette.
const OLD_COLS = {"restaurant": "#d9480f", "groceries": "#2b8a3e", "transport": "#1864ab", "car": "#495057", "shopping": "#c2255c", "home": "#9c4a1a", "bills": "#b35c00", "subs": "#6741d9", "health": "#c92a2a", "fun": "#0b7285", "travel": "#1971c2", "edu": "#4c6ef5", "gifts": "#a61e4d", "fees": "#5c636e", "other": "#5c636e", "salary": "#2b8a3e", "giftsIn": "#2b8a3e", "refunds": "#2b8a3e", "otherIn": "#2b8a3e"};

/* ---------- built-in categories, same list as the iPhone app ---------- */
/* Category icons: Phosphor (solid), from category-icons.js. Older icon names move to the matching new one. */
const CI = window.CATICONS || { paths: {}, groups: [], words: {}, fromOld: {} };
const phOf = ic => ic && String(ic).startsWith('ph-') ? ic : 'ph-' + (CI.fromOld[ic] || 'tag');
const BASE_CATS = [['groceries','#2F8A4E','groc'],['restaurant','#D2551E','rest'],['bakery','#B5651D','ph-cookie'],['transport','#1F6FB2','bus'],['taxi','#C9A227','ph-taxi'],['car','#3F4A56','car'],['home','#9C4A1A','home'],['bills','#C27A0E','bolt'],['mobileInternet','#3B7DD8','ph-wifi-high'],['subs','#6A4BC4','rep'],['shopping','#B8336A','bag'],['clothing','#8E3A8A','ph-t-shirt'],['beauty','#D6336C','ph-sparkle'],['health','#C4314B','heart'],['sport','#2B9348','ph-barbell'],['fun','#0E7C86','play'],['travel','#4F5BD5','plane'],['edu','#5C7CFA','book'],['kids','#F08C00','ph-baby'],['pets','#8D6E63','ph-paw-print'],['gifts','#A61E4D','gift'],['fees','#8A6A3A','pct'],['other','#7A7274','dots'],['salary','#2F8A4E','inc',1],['freelance','#2F8A4E','ph-laptop',1],['cashbackInterest','#2F8A4E','ph-coins',1],['giftsIn','#2F8A4E','gift',1],['refunds','#2F8A4E','inc',1],['otherIn','#2F8A4E','dots',1]]
  .map(([id, col, ic, inc]) => ({ id, col, ic: phOf(ic), inc: !!inc, name: '', hidden: false }));
const RATES0 = { USD: 1.70, EUR: 1.95, GBP: 2.25, TRY: 0.042, RUB: 0.021, GEL: 0.63 };

/* ---------- state ---------- */
const CAT_STOP = new Set(['and', 've', 'и', 'the', 'for', 'of']);
const catNorm = x => x.toLowerCase().normalize('NFD').replace(/\p{Mn}/gu, '').replace(/ı/g, 'i').replace(/ə/g, 'e').split(/[^\p{L}\p{N}]+/u).filter(w => w && !CAT_STOP.has(w)).join(' ');
// Built-in categories added in an update, and the common names (category-names.js keys) of a category
// the person may already have made for the same thing ("Fitness" for Sport). Same list as Seed.addedLater.
const ADDED_LATER = { taxi: ['taxi'], bakery: ['bakery'], mobileInternet: ['mobileInternet', 'mobile', 'internet'], clothing: ['clothing'], beauty: ['beauty', 'salon', 'hair', 'nails', 'cosmetics', 'personalCare'], sport: ['sport', 'fitness'], kids: ['kids', 'babyGoods', 'toys'], pets: ['pets', 'vet'], freelance: ['freelance'], cashbackInterest: ['cashbackInterest', 'cashback', 'interest'] };
function standIn(id, cats) {
  const keys = ADDED_LATER[id], b = BASE_CATS.find(x => x.id === id); if (!keys || !b || typeof CATNAMES === 'undefined') return null;
  return cats.find(c => c.name && !c.hidden && c.inc === b.inc && !BASE_CATS.some(x => x.id === c.id) && (h => h && keys.includes(h[0]))(CATNAMES.l[catNorm(c.name)])) || null;
}
const KEY = 'qepik-qurus-web-v1';
function blank(lang) {
  return { v: 1, lang: lang || guessLang(), theme: 'auto', large: false, onboarded: false, sample: false,
    wallets: [], cats: BASE_CATS.map(c => ({ ...c })), tx: [], subs: [], budget: 0, limits: [], goals: [],
    rules: {}, rates: { ...RATES0 }, nextId: 1, lastW: null, lastBackup: null };
}
function guessLang() { const l = (navigator.language || 'az').slice(0, 2); return l === 'ru' ? 'ru' : l === 'en' ? 'en' : 'az'; }
let storageOK = true;
let S;
try { S = JSON.parse(localStorage.getItem(KEY)); } catch (e) { storageOK = false; }
try { localStorage.setItem(KEY + '-probe', '1'); localStorage.removeItem(KEY + '-probe'); } catch (e) { storageOK = false; }
if (!S || !Array.isArray(S.tx)) S = blank();
upgrade(S);
function upgrade(s) {
  const b = blank(s.lang);
  for (const k in b) if (s[k] === undefined) s[k] = b[k];
  for (const c of BASE_CATS) if (!s.cats.find(x => x.id === c.id) && !standIn(c.id, s.cats)) s.cats.push({ ...c });
  // Built-in categories still on their original colour move to the new palette; colours the person picked stay.
  for (const c of s.cats) { const b0 = BASE_CATS.find(x => x.id === c.id); if (b0 && OLD_COLS[c.id] && String(c.col).toLowerCase() === OLD_COLS[c.id]) c.col = b0.col; if (c.id === 'travel' && c.ic === 'globe') c.ic = 'plane'; c.ic = phOf(c.ic); }
  return s;
}
let Sync = null; // Google sign-in and cloud sync (sync.js); null when it is not set up
const persist = () => { const j = JSON.stringify(S); try { localStorage.setItem(KEY, j); } catch (e) { storageOK = false; } if (Sync) Sync.changed(j); };
if (navigator.storage && navigator.storage.persist) navigator.storage.persist().catch(() => {});

const ui = { tab: 'home', page: null, f: { w: 'all', type: 'all', q: '' }, rep: { mode: 'month', a: TD }, sheet: null, toast: null, onb: null };

/* ---------- lookups ---------- */
const catById = id => S.cats.find(c => c.id === id);
const needsCat = x => x.src === 'ap' && x.type === 'exp' && x.cat === 'other';
// An unpaid subscription this payment looks like (same idea as the iPhone app): name matches, amount within 15%, due within a week.
const linkedTx = () => new Set(S.subs.flatMap(s => Object.values(s.paidTx || {})));
function subMatch(x, linked) {
  if (x.type !== 'exp' || x.nosub || !x.d.startsWith(YM) || (linked || linkedTx()).has(x.id)) return null;
  const pk = mkey(x.note); if (!pk) return null;
  return S.subs.find(s => {
    if (s.paid[YM]) return false;
    if (Math.abs(parse(subDue(s)) - parse(x.d)) > 7 * 864e5) return false;
    const sk = mkey(s.name); if (!sk) return false;
    if (!(pk.includes(sk) || sk.includes(pk) || pk.split(' ')[0] === sk.split(' ')[0])) return false;
    const cur = x.cur && x.cur !== 'AZN' ? x.cur : 'AZN', amt = cur === 'AZN' ? x.amt : x.orig;
    return s.cur !== cur || Math.abs(s.price - amt) <= s.price * 0.15;
  }) || null;
}
// A category name the person typed follows the language too when it is a common one (category-names.js).
const catLocal = name => {
  const hit = typeof CATNAMES !== 'undefined' && CATNAMES.l[catNorm(name)]; if (!hit) return name;
  if (hit[1].split(',').includes(S.lang)) return name;
  const d = CATNAMES.d[hit[0]]; return d ? (d[LI[S.lang]] ?? d[0]) : name;
};
const cn = id => { const c = catById(id); if (c && c.name) return catLocal(c.name.trim()); return D['cat_' + id] ? t('cat_' + id) : '?'; };
const catCol = id => (catById(id) || { col: '#7A7274' }).col;
// Charts need a different colour for every category. A category keeps its own colour unless one
// earlier in the category list already uses the same or a very similar one (a new category left on
// the first colour is Restaurant's orange); then it borrows the first spare colour.
const SPARE_COLS = ['#D2551E','#2F8A4E','#1F6FB2','#6A4BC4','#B8336A','#0E7C86','#C27A0E','#4F5BD5','#C4314B','#8E3A8A','#3F4A56','#C9A227','#5C7CFA','#9C4A1A','#2B9348','#D6336C','#3B7DD8','#F08C00','#8D6E63','#A61E4D','#7A7274'];
const rgbOf = h => { const v = parseInt(String(h).replace('#', ''), 16) || 0; return [(v >> 16) & 255, (v >> 8) & 255, v & 255]; };
// "Redmean" distance: a cheap colour difference that follows the eye better than plain RGB.
const colDist = (a, b) => { const x = rgbOf(a), y = rgbOf(b), r = (x[0] + y[0]) / 2, dr = x[0] - y[0], dg = x[1] - y[1], db = x[2] - y[2]; return Math.sqrt((2 + r / 256) * dr * dr + 4 * dg * dg + (2 + (255 - r) / 256) * db * db); };
const farthest = used => SPARE_COLS.reduce((best, p) => { const d = Math.min(...used.map(u => colDist(u, p))); return d > best[1] ? [p, d] : best; }, ['', -1])[0];
const COL_MIN = 60;
function chartCols(ids) {
  const order = id => { const i = S.cats.findIndex(c => c.id === id); return i < 0 ? 1e9 : i; };
  const used = [], out = {};
  for (const id of ids.slice().sort((a, b) => order(a) - order(b))) {
    let c = catCol(id);
    if (used.some(u => colDist(u, c) < COL_MIN)) c = SPARE_COLS.find(p => used.every(u => colDist(u, p) >= COL_MIN)) || farthest(used);
    used.push(c); out[id] = c;
  }
  return out;
}
const freeCol = () => COLOR_CHOICES.find(p => S.cats.every(c => c.hidden || colDist(c.col, p) >= COL_MIN)) || COLOR_CHOICES[0];
const catIc = id => { const c = catById(id) || { col: '#7A7274', ic: 'dots' }; return `<span class="ic" style="background:${c.col}">${svg(c.ic)}</span>`; };
const visCats = inc => S.cats.filter(c => c.inc === inc && !c.hidden);
const walletById = id => S.wallets.find(w => w.id === id);
const wn = id => { const w = walletById(id); if (!w) return '—'; if (w.kind === 'cash' && (!w.name || w.name === 'Cash')) return t('cash'); return w.name; };
const visWallets = () => S.wallets.filter(w => !w.hidden);
const rate = c => c === 'AZN' ? 1 : (S.rates[c] || 0);
const conv = (a, c) => r2(a * rate(c));
const currencies = () => ['AZN', ...Object.keys(S.rates)];

/* ---------- merchant names and auto-categories (same rules as the iPhone app) ---------- */
const STOP = new Set(['llc','mmc','ltd','inc','ojsc','asc','qsc','co','the','baku','baki','az','aze','azerbaijan','www','com','store','shop','magaza','market']);
function mkey(s) {
  const f = String(s || '').toLowerCase().replace(/ə/g, 'e').replace(/ı/g, 'i').normalize('NFD').replace(/[̀-ͯ]/g, '');
  return f.replace(/\d/g, '').replace(/[^\p{L} ]/gu, ' ').split(' ').filter(w => w && !STOP.has(w)).slice(0, 3).join(' ');
}
// BUILTIN (shop word → category) is in merchants.js, made by tools/merchants.py.
// A learned rule covers the same shop, or longer/shorter names in whole words ("bravo" ↔ "bravo supermarket"),
// but not another shop that only shares the first word ("park bulvar" ≠ "park cinema").
function learnedRule(k) {
  if (S.rules[k]) return S.rules[k];
  const w = k.split(' '); let best = null, longer = null;
  for (const rk in S.rules) {
    const r = rk.split(' ');
    if (r.length < w.length && r.every((x, i) => x === w[i])) { if (!best || r.length > best[0]) best = [r.length, S.rules[rk]]; }
    else if (r.length > w.length && w.every((x, i) => x === r[i])) { if (!longer || rk.length < longer[0]) longer = [rk.length, S.rules[rk]]; }
  }
  return best ? best[1] : longer ? longer[1] : null;
}
// Built-in shop words match whole words ("metro" isn't "metropol"), plus common endings ("aptek" → "aptekler")
// on 4+ letter words, or anything after a 7+ letter word ("azpetrol" → "azpetrolstation").
const ENDINGS = new Set(['i','u','a','e','y','si','su','in','un','ya','ye','da','de','dan','den','lar','ler','lari','leri','liq','lik','luq','luk','ligi','ci','cu','chi','xana']);
function kwMatch(kw, w) {
  const kws = kw.split(' '), last = kws[kws.length - 1];
  for (let i = 0; i + kws.length <= w.length; i++) {
    if (!kws.slice(0, -1).every((x, j) => w[i + j] === x)) continue;
    const x = w[i + kws.length - 1];
    if (x === last) return true;
    if (last.length >= 4 && x.startsWith(last) && (last.length >= 7 || ENDINGS.has(x.slice(last.length)))) return true;
  }
  return false;
}
// "Always ask me" for a shop that sells everything: its payments are never guessed.
const ASK = '?';
const isAsk = note => { const k = mkey(note); return !!k && learnedRule(k) === ASK; };
// Remembers the category picked for a shop, unless the shop is set to "Always ask me".
function learnRule(note, cat) { const k = mkey(note); if (k && !isAsk(note)) S.rules[k] = cat; return !!k && !isAsk(note); }
// Other payments of the same type from exactly the same shop that are in another category.
const samePlace = (x, cat) => { const k = mkey(x.note); return k && x.type !== 'tr' ? S.tx.filter(y => y.id !== x.id && y.type === x.type && !y.settle && y.cat !== cat && y.note && mkey(y.note) === k) : []; };
const guessedTx = () => sorted().filter(x => x.guess);
function suggestCat(note, inc) {
  const k = mkey(note); if (!k) return null;
  const ok = id => { const c = catById(id) || standIn(id, S.cats); return c && !c.hidden && c.inc === inc ? c.id : null; };
  const learned = learnedRule(k);
  if (learned === ASK) return null;
  if (learned) return ok(learned);
  if (inc) return null;
  const w = k.split(' ');
  for (const [kw, c] of BUILTIN) if (kwMatch(kw, w)) return ok(c);
  return null;
}

/* ---------- AI guesses with Google Gemini (same question as the iPhone app, BudgetKit/AICategoryPrompt.swift) ----------
   Only for places that the shop rules and the shop list don't know. Sends the place name, the category names
   and the shop rules; never amounts, dates, wallets or notes. The person's own Gemini key stays in this browser. */
Object.assign(D, {
aiTitle:['AI guesses','Süni intellekt təxminləri','Подсказки ИИ'],
aiNoKey:['Off: add a Gemini key to turn on','Söndürülüb: açmaq üçün Gemini açarı əlavə et','Выключено: добавьте ключ Gemini, чтобы включить'],
aiOn:['On: Gemini picks a category for new places','Açıqdır: yeni yerlər üçün kateqoriyanı Gemini seçir','Включено: категорию для новых мест выбирает Gemini'],
aiHint:["When your shop rules and the app's shop list don't know a place, Google Gemini picks the category. The iPhone app does the same for Apple Pay payments.",'Mağaza qaydaların və tətbiqin mağaza siyahısı yeri tanımayanda kateqoriyanı Google Gemini seçir. iPhone tətbiqi Apple Pay ödənişləri üçün eyni şeyi edir.','Если ни ваши правила, ни список магазинов приложения не знают место, категорию выбирает Google Gemini. Приложение на iPhone делает то же для платежей Apple Pay.'],
aiKey:['Gemini API key','Gemini API açarı','Ключ Gemini API'],
aiKeyPh:['Paste the key (AIza…)','Açarı yapışdır (AIza…)','Вставьте ключ (AIza…)'],
aiKeySave:['Check and save','Yoxla və yadda saxla','Проверить и сохранить'],
aiKeyGet:['Get a free key from Google AI Studio','Google AI Studio-dan pulsuz açar al','Получить бесплатный ключ в Google AI Studio'],
aiKeySaved:['Key saved in this browser','Açar bu brauzerdə saxlanılıb','Ключ сохранён в этом браузере'],
aiKeyHint:['The key stays in this browser only; it is not synced or put in backups. The iPhone app asks for it separately.','Açar yalnız bu brauzerdə qalır: sinxronlaşdırılmır və ehtiyat nüsxəyə düşmür. iPhone tətbiqi onu ayrıca soruşur.','Ключ хранится только в этом браузере: он не синхронизируется и не попадает в резервные копии. Приложение на iPhone попросит его отдельно.'],
aiKeyOK:['The key works. New places will get a category from Gemini.','Açar işləyir. Yeni yerlər kateqoriyanı Gemini-dən alacaq.','Ключ работает. Новые места получат категорию от Gemini.'],
aiKeyBad:['The key did not work: {e}','Açar işləmədi: {e}','Ключ не сработал: {e}'],
aiChecking:['Checking…','Yoxlanılır…','Проверка…'],
aiPrivT:['What is sent to Google','Google-a nə göndərilir','Что отправляется в Google'],
aiPriv:['Only the place name, your category names and your shop rules (for example "bravo → Groceries"). Never amounts, dates, cards, wallets or notes. On Gemini\'s free plan Google may use what it receives to improve its products.','Yalnız yerin adı, kateqoriyalarının adları və mağaza qaydaların (məsələn, «bravo → Ərzaq»). Məbləğ, tarix, kart, hesab və qeydlər heç vaxt göndərilmir. Gemini-nin pulsuz planında Google aldığı məlumatlardan öz məhsullarını yaxşılaşdırmaq üçün istifadə edə bilər.','Только название места, названия ваших категорий и ваши правила магазинов (например, «bravo → Продукты»). Суммы, даты, карты, кошельки и заметки не отправляются никогда. На бесплатном плане Gemini Google может использовать полученные данные для улучшения своих продуктов.'],
aiGuessed:['AI guess from {m}','{m} adına görə süni intellekt təxmini','Подсказка ИИ по «{m}»'],
});
const AI_KEY = 'qepik-qurus-gemini-key', AI_MODEL = 'gemini-3.1-flash-lite';
const aiKey = () => { try { return localStorage.getItem(AI_KEY) || ''; } catch (e) { return ''; } };
const AI_INSTR = 'You sort card payments into budget categories. You get the shop name exactly as the bank wrote it. Names may be in Azerbaijani, Russian or English, written in Latin or Cyrillic letters, and may include a branch, a city or a payment company. Answer with one category from the list. If the name does not tell you what kind of place it is, answer "Other" and set sure to false.';
const aiFold = s => String(s).toLowerCase().replace(/ə/g, 'e').replace(/ı/g, 'i').normalize('NFD').replace(/[\u0300-\u036f]/g, '').trim();
const aiMemo = {};
// Asks Gemini; resolves to { category, sure } or throws with Google's reason.
async function aiAsk(key, prompt, labels, ms) {
  const ctl = new AbortController(), timer = setTimeout(() => ctl.abort(), ms || 8000);
  try {
    const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${AI_MODEL}:generateContent?key=${encodeURIComponent(key)}`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, signal: ctl.signal,
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: AI_INSTR }] },
        contents: [{ role: 'user', parts: [{ text: prompt }] }],
        generationConfig: { temperature: 0, responseMimeType: 'application/json', responseSchema: { type: 'OBJECT', properties: { category: { type: 'STRING', enum: labels }, sure: { type: 'BOOLEAN', description: 'True only when the shop name clearly shows what kind of place it is' } }, required: ['category', 'sure'], propertyOrdering: ['category', 'sure'] } },
      }),
    });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) throw new Error((j.error && j.error.message) || 'HTTP ' + r.status);
    const text = ((j.candidates || [])[0]?.content?.parts || []).map(p => p.text || '').join('').replace(/```(json)?/g, '').trim();
    return JSON.parse(text);
  } finally { clearTimeout(timer); }
}
// A category id for a place the app doesn't know, or null (no key, offline, not sure, "Always ask me").
async function aiGuess(note, inc) {
  const key = aiKey(), name = String(note || '').trim(), k = mkey(name);
  if (!key || !k || isAsk(name)) return null;
  const seen = new Set(), list = visCats(inc).filter(c => { const f = aiFold(cn(c.id)); if (!f || seen.has(f)) return false; seen.add(f); return true; });
  if (list.length < 2) return null;
  const memo = (inc ? 'i|' : 'e|') + k;
  if (memo in aiMemo) return aiMemo[memo];
  const labels = list.map(c => cn(c.id).trim());
  const ex = Object.entries(S.rules).filter(([, c]) => c !== ASK && catById(c) && !catById(c).hidden && catById(c).inc === inc).slice(-30).reverse();
  const prompt = ['Categories:', ...labels.map(l => '- ' + l), ...(ex.length ? ['', 'How this person sorted other shops:', ...ex.map(([r, c]) => `- ${r} → ${cn(c)}`)] : []), '', 'Shop: ' + name].join('\n');
  let a; try { a = await aiAsk(key, prompt, labels); } catch (e) { return null; }
  if (!a || !a.sure) return (aiMemo[memo] = null);
  const f = aiFold(String(a.category || '').replace(/^["'«]+|["'».]+$/g, ''));
  const hit = list.find(c => aiFold(cn(c.id)) === f) || list.find(c => aiFold(c.id) === f);
  return (aiMemo[memo] = hit && hit.id !== 'other' && hit.id !== 'otherIn' ? hit.id : null);
}
let aiTimer = null;
// Add sheet: once typing stops for a moment, ask about a place the shop list doesn't know.
function aiAddGuess(q) {
  clearTimeout(aiTimer);
  const note = q.note.trim(); if (!aiKey() || note.length < 3 || q.catPicked || q.type === 'tr') return;
  aiTimer = setTimeout(async () => {
    const c = await aiGuess(note, q.type === 'inc');
    if (!c || ui.sheet !== q || q.catPicked || q.note.trim() !== note || q.type === 'tr') return;
    q.cat = c; q.autoCat = true; q.aiCat = true;
    const cw = document.getElementById('catwrap'); if (cw) cw.innerHTML = catChips(q, q.type);
  }, 900);
}
function sheetAI(q) {
  const has = !!aiKey();
  return head(t('aiTitle')) + `<p class="hint para">${t('aiHint')}</p><h2 class="h">${t('aiKey')}</h2>`
    + (has ? `<section class="card"><div class="row"><div class="grow"><div class="t1">${t('aiKeySaved')}</div></div><button class="link" data-act="aidel">${t('del')}</button></div></section>`
      : `<div class="field"><input class="in" type="password" id="f-ai" data-in="key" autocomplete="off" spellcheck="false" placeholder="${t('aiKeyPh')}" aria-label="${t('aiKey')}" value="${esc(q.key || '')}"></div>
  <button class="btn wide" data-act="aisave"${q.busy ? ' disabled' : ''}>${q.busy ? t('aiChecking') : t('aiKeySave')}</button>
  <p class="para"><a href="https://aistudio.google.com/apikey" target="_blank" rel="noopener">${t('aiKeyGet')}</a></p>`)
    + (q.msg ? `<p class="hint para${q.ok ? '' : ' negt'}">${esc(q.msg)}</p>` : '')
    + `<p class="hint para">${t('aiKeyHint')}</p><h2 class="h">${t('aiPrivT')}</h2><p class="hint para">${t('aiPriv')}</p>`;
}
async function aiSaveKey(q) {
  const key = (q.key || '').trim(); if (!key) return;
  q.busy = true; q.msg = ''; renderSheet();
  try {
    await aiAsk(key, 'Categories:\n- Groceries\n- Transport\n\nShop: Bravo Supermarket', ['Groceries', 'Transport'], 20000);
    try { localStorage.setItem(AI_KEY, key); } catch (e) { }
    q.key = ''; q.ok = true; q.msg = t('aiKeyOK');
  } catch (e) { q.ok = false; q.msg = t('aiKeyBad', { e: e.name === 'AbortError' ? 'timeout' : e.message }); }
  q.busy = false; if (ui.sheet === q) renderSheet();
}

/* ---------- sums ---------- */
function netOf(tx) { const n = {}; for (const w of S.wallets) n[w.id] = 0; for (const x of tx) { if (n[x.w] === undefined) n[x.w] = 0; if (x.type === 'inc') n[x.w] += x.amt; else if (x.type === 'exp') n[x.w] -= x.amt; else { n[x.w] -= x.amt; if (n[x.to] === undefined) n[x.to] = 0; n[x.to] += x.amt; } } return n; }
const bal = () => { const n = netOf(S.tx); for (const w of S.wallets) n[w.id] = r2((n[w.id] || 0) + (w.open || 0)); return n; };
const sorted = () => S.tx.slice().sort((a, b) => (b.d + b.t).localeCompare(a.d + a.t) || b.id - a.id);
const sumE = a => a.reduce((s, x) => s + x.amt, 0);
const snap = () => JSON.stringify(S);

/* ---------- split with friends ----------
   x.split = { paid: 30, f: [{ n: 'Rashad', a: 10, s: 'o' }] }: s is o (owes), p (paid back) or f (forgiven).
   The expense counts the full amount until a friend pays back; x.amt is always paid minus what came back.
   Paybacks are never income: into the same wallet they just shrink the expense, into another wallet they
   are a transfer from the wallet that paid. */
const spSum = (s, st) => r2(s.f.filter(f => f.s === st).reduce((a, f) => a + f.a, 0));
const spCount = s => Math.max(0, r2(s.paid - spSum(s, 'p')));
const frName = (f, i) => (f.n || '').trim() || t('friendN', { n: i + 1 });
const owedList = () => sorted().filter(x => x.type === 'exp' && x.split).flatMap(x => x.split.f.map((f, i) => ({ x, i, f })).filter(o => o.f.s === 'o'));
const spRowsOk = (rows, total) => total > 0 && rows.length > 0 && rows.every(r => num(r.a) > 0) && r2(rows.reduce((a, r) => a + num(r.a), 0)) <= r2(total);
// An income from the last 30 days with exactly what a friend owes, after the expense: "Is this Elvin paying you back?"
function paybackSug() {
  const ow = owedList(); if (!ow.length) return null; const since = iso(addDays(TODAY, -30));
  for (const x of sorted()) { if (x.type !== 'inc' || x.nopay || x.d < since) continue; const o = ow.find(o => Math.abs(o.f.a - x.amt) < 0.005 && o.x.d <= x.d); if (o) return { inc: x, o }; }
  return null;
}
function paidBack(x, i, w) {
  const f = x.split.f[i]; f.s = 'p'; x.amt = spCount(x.split);
  if (w && w !== x.w) S.tx.push({ id: S.nextId++, d: TD, t: nowHM(), type: 'tr', amt: f.a, w: x.w, to: w, note: t('paybackTr', { n: frName(f, i) }), src: 'man', cur: 'AZN' });
}
function linkPayback(inc, x, i) {
  const f = x.split.f[i]; f.s = 'p'; x.amt = spCount(x.split);
  if (!inc.w || inc.w === x.w) S.tx = S.tx.filter(y => y.id !== inc.id);
  else { inc.type = 'tr'; inc.to = inc.w; inc.w = x.w; delete inc.cat; if (!inc.note) inc.note = t('paybackTr', { n: frName(f, i) }); }
}
const stPill = st => `<span class="pill ${st === 'o' ? 'gold' : st === 'p' ? 'pos' : 'mute'}">${t(st === 'o' ? 'stOwed' : st === 'p' ? 'stPaid' : 'stForg')}</span>`;
const spFr = rows => r2(rows.reduce((a, r) => a + (num(r.a) || 0), 0));
const spHint = (total, fr) => fr > r2(total) ? `<span class="negt">${t('spTooMuch')}</span>` : fr > 0 && total > 0 ? esc(t('spAddHint', { a: fmt(total) + ' AZN', o: fmt(fr) + ' AZN' })) : '';
const spTotal = q => q.kind === 'add' ? (q.type === 'exp' && q.cur !== 'AZN' ? (num(q.azn) || conv(num(q.amt), q.cur)) : num(q.amt)) : num(q.amt);
// "Who owes you, and how much": on Add (new expense) and Edit (also Got paid back and Forgive).
function spEditor(q, actions) {
  const rows = q.sp, total = spTotal(q), fr = spFr(rows);
  return `<div class="field" id="spbox"><span class="lab">${t('spWho')}</span>${rows.map((r, i) => r.s === 'o' && !r.ch
    ? `<div class="sprow"><input class="in" data-sp="${i}" data-k="n" value="${esc(r.n)}" placeholder="${t('spName')}" aria-label="${esc(t('friendN', { n: i + 1 }))}" autocomplete="off"><input class="in num spa" data-sp="${i}" data-k="a" inputmode="decimal" value="${esc(r.a)}" placeholder="0.00" aria-label="${esc(t('spOwes') + ', ' + t('friendN', { n: i + 1 }))}">${rows.length > 1 ? `<button class="spx" data-act="sprm" data-i="${i}" aria-label="${t('spRemove')}">×</button>` : ''}${actions ? `<div class="spact"><button class="btn sm" data-act="sprow" data-v="p" data-i="${i}">${t('spGot')}</button><button class="btn sm sec" data-act="sprow" data-v="f" data-i="${i}">${t('spForgive')}</button></div>` : ''}</div>`
    : `<div class="sprow done"><b>${esc(frName(r, i))}</b>${stPill(r.s)}<span class="grow"></span><span class="num">${fmt(num(r.a))}</span>${r.ch ? `<div class="spact">${r.s === 'p' ? `<label class="t2" for="spw${i}">${t('spInto')}</label><select class="in" id="spw${i}" data-spw="${i}">${visWallets().map(w => `<option value="${w.id}"${w.id === r.w ? ' selected' : ''}>${esc(wn(w.id))}</option>`).join('')}</select>` : ''}<button class="link" data-act="sprow" data-v="o" data-i="${i}">${t('spStill')}</button></div>` : ''}</div>`).join('')}
  <div class="sptools"><button class="link" data-act="spadd">+ ${t('spAdd')}</button><button class="link" data-act="speven"${total > 0 ? '' : ' disabled'}>${t('spEven', { n: rows.length + 1 })}</button></div>
  <div class="spshare"><span class="t2">${t('spMine')}</span><b class="num" id="sp-mine">${fmt(r2(total - fr))} AZN</b></div><p class="hint" id="sp-hint">${spHint(total, fr)}</p></div>`;
}
// Typing in the split rows or the amount: update My share and the save button without redrawing the inputs.
function spLive(q) {
  if (!q.split) return; const total = spTotal(q), fr = spFr(q.sp);
  const m = document.getElementById('sp-mine'), h = document.getElementById('sp-hint'), b = document.querySelector('[data-act="saveadd"],[data-act="saveedit"]');
  if (m) m.textContent = fmt(r2(total - fr)) + ' AZN'; if (h) h.innerHTML = spHint(total, fr);
  if (b) b.disabled = !spRowsOk(q.sp, total) || (q.kind === 'add' && !(num(q.amt) > 0));
}
function usage(type) { const u = {}; S.tx.filter(x => x.type === type).forEach(x => u[x.cat] = (u[x.cat] || 0) + 1); return u; }
function toast(msg, undo) { ui.toast = { msg, undo, id: Date.now() }; const id = ui.toast.id; renderToast(); setTimeout(() => { if (ui.toast && ui.toast.id === id) { ui.toast = null; renderToast(); } }, 4000); }

/* ---------- subscriptions ---------- */
const subDay = s => Math.min(s.day, dim(TODAY));
function subState(s) { if (s.paid[YM]) return 'paid'; return subDay(s) < TODAY.getDate() ? 'overdue' : 'upcoming'; }
const subAzn = s => s.cur === 'AZN' ? s.price : conv(s.price, s.cur);
function subWhen(s) {
  const st = subState(s), ds = YM + '-' + pad(subDay(s));
  if (st === 'paid') return t('paidOn', { d: short(s.paid[YM]) });
  if (st === 'overdue') return t('wasDue', { d: short(ds) });
  return t('dueOn', { d: subDay(s) - TODAY.getDate() === 1 ? t('tomorrow') : short(ds) });
}
function subBadge(s) {
  const st = subState(s), left = subDay(s) - TODAY.getDate();
  if (st === 'paid') return `<span class="pill pos">${svg('check')}${esc(cap(subWhen(s)))}</span>`;
  if (st === 'overdue') return `<span class="pill neg">${svg('alert')}${esc(cap(subWhen(s)))}</span>`;
  if (left === 0) return `<span class="pill acc">${svg('bell')}${t('dueTodayB')}</span>`;
  if (left === 1) return `<span class="pill gold">${svg('bell')}${t('remindTomorrow')}</span>`;
  return `<span class="pill mute">${svg('cal')}${esc(cap(subWhen(s)))}</span>`;
}
function subRow(s) {
  const st = subState(s);
  const price = fmt(s.price) + ' ' + s.cur;
  const info = `<button class="rowbtn" data-act="editsub" data-id="${s.id}" aria-label="${esc(s.name + ', ' + price + ', ' + subWhen(s))}">${catIc(s.cat || 'subs')}<div class="grow"><div class="t1">${esc(s.name)}</div>`;
  // Paid this month: a quiet row with the date it was paid and a way to take the payment back.
  if (st === 'paid') return `<div class="row sr">${info}<div class="t2 pos paidl">${svg('check', 'ico')}<span>${esc(cap(subWhen(s)))}</span></div></div></button><div class="amt"><div class="num t2">${price}</div><div class="paidact"><button class="link mini" data-act="paydate" data-id="${s.id}">${t('changeDate')}</button><button class="link mini" data-act="unpay" data-id="${s.id}">${t('undo')}</button></div></div></div>`;
  return `<div class="row sr" style="flex-wrap:wrap;row-gap:6px">${info}<div class="t2">${esc(wn(s.w))}</div></div><div class="amt num">${price}</div></button><div class="subact">${subBadge(s)}<button class="btn sm${st === 'overdue' ? '' : ' sec'}" data-act="pay" data-id="${s.id}">${svg('check', 'ico')}${t('markPaid')}</button></div></div>`;
}
// The day a payment is recorded on unless the person picks another: the due date once it has come, so a bill
// marked late still lands on the day it was taken, otherwise today.
const subDue = s => YM + '-' + pad(subDay(s));
const payDay = s => subDue(s) <= TD ? subDue(s) : TD;
// Records the payment as one expense and remembers which entry it was, so Undo can take it back.
function payNow(s, w, azn, est, d) {
  const fx = s.cur !== 'AZN', id = S.nextId++; d = d || payDay(s);
  S.tx.push({ id, d, t: d === TD ? nowHM() : '12:00', type: 'exp', cat: s.cat || 'subs', amt: r2(azn), cur: s.cur, orig: fx ? s.price : undefined, est: fx && est ? true : undefined, w, note: s.name, src: 'man' });
  s.paid[YM] = d; s.paidTx = s.paidTx || {}; s.paidTx[YM] = id;
}
// Due date, today, or any other day up to today.
function payDateField(q, s) {
  const due = subDue(s), opts = due < TD ? [[due, t('dueDate') + ', ' + short(due)], [TD, t('today')]] : [[TD, t('today')]];
  return `<div class="field"><span class="lab">${t('paidDate')}</span>${chips('sday', opts, q.d, t('paidDate'))}
  <input class="in" type="date" data-in="d" value="${q.d}" min="${YM}-01" max="${TD}" aria-label="${t('otherDate')}" style="margin-top:8px${opts.some(o => o[0] === q.d) ? '' : ';border-color:var(--acc)'}"></div>`;
}
function unpay(s) {
  const id = s.paidTx && s.paidTx[YM], day = s.paid[YM];
  let x = id && S.tx.find(y => y.id === id);
  if (!x) x = S.tx.find(y => y.type === 'exp' && y.d === day && y.note === s.name);
  // A payment that was already logged (Apple Pay, typed in) stays: only the link goes.
  const kept = s.linked && s.linked[YM];
  if (x && !kept) S.tx = S.tx.filter(y => y !== x);
  if (x && kept) x.nosub = true;
  delete s.paid[YM]; if (s.paidTx) delete s.paidTx[YM]; if (s.linked) delete s.linked[YM];
}
// The payment already in the list that this bill looks like, so marking it paid doesn't log it twice.
const existingPay = s => { const lk = linkedTx(); return sorted().find(x => subMatch(x, lk) === s) || null; };
function payWith(s, x) {
  if (!x.cat || x.cat === 'other') x.cat = s.cat || 'subs';
  s.paid[YM] = x.d; s.paidTx = s.paidTx || {}; s.paidTx[YM] = x.id; s.linked = s.linked || {}; s.linked[YM] = true; delete x.nosub;
}

/* ---------- rows ---------- */
function txRow(x) {
  let title, sub, amt, ic, cls = '';
  const src = x.src === 'ap' ? t('src_ap') : x.src === 'sp' ? t('src_sp') : t('manual');
  if (x.type === 'tr') { title = x.note === 'ATM' ? t('atm') : (x.note || t('transfer')); sub = wn(x.w) + ' → ' + wn(x.to); amt = fmt(x.amt); cls = ' t2'; ic = `<span class="ic w">${svg('tr')}</span>`; }
  else { title = x.settle ? t('friendTo', { n: x.friend }) : (x.note || cn(x.cat)); sub = cn(x.cat) + ' · ' + wn(x.w); amt = (x.type === 'exp' ? '−' : '+') + fmt(x.amt); cls = x.type === 'inc' ? ' pos' : ''; ic = catIc(x.cat); }
  // The note is normally the title; when something else is the title (settle-up), show the note on its own line.
  const note = (x.note || '').trim(), extra = note && note !== title && !(x.type === 'tr' && note === 'ATM') ? note : '';
  // Paid in another currency: the original amount leads, the exact AZN the bank took sits under it.
  const foreign = x.cur && x.cur !== 'AZN' && x.orig;
  // An AZN amount estimated from the rate is marked ≈ and asks to be checked against the bank.
  const fx = foreign ? `<div class="t2 num">${x.est ? '≈ ' : ''}${amt} AZN</div>${x.est ? `<div class="chk">${t('checkAZN')}</div>` : ''}` : '';
  // An Apple Pay payment the app couldn't place went to Other: ask for a category (manual Other entries are fine).
  const nc = needsCat(x) ? `<div class="chk">${t('needsCat')}</div>` : '';
  if (foreign) amt = (x.type === 'exp' ? '−' : x.type === 'inc' ? '+' : '') + fmt(x.orig) + ' ' + x.cur;
  const badge = x.type === 'tr' ? t('notSpending') : src;
  // Split with friends: "paid 30.00 · 20.00 owed", then "paid 30.00 · 20.00 back".
  const so = x.type === 'exp' && x.split ? spSum(x.split, 'o') : 0, sb = x.type === 'exp' && x.split ? spSum(x.split, 'p') : 0;
  const spl = so > 0 ? t('spLineOwed', { p: fmt(x.split.paid), o: fmt(so) }) : sb > 0 ? t('spLineBack', { p: fmt(x.split.paid), b: fmt(sb) }) : '';
  const aria = `${title}, ${extra ? extra + ', ' : ''}${sub}, ${x.type === 'exp' ? '−' : x.type === 'inc' ? '+' : ''}${fmt(x.amt)} AZN, ${src}${x.est ? ', ' + t('checkAZN') : ''}${needsCat(x) ? ', ' + t('needsCat') : ''}${spl ? ', ' + spl : ''}`;
  const sel = ui.sel ? ui.sel.includes(x.id) : null;
  const tick = ui.sel ? `<span class="tick${sel ? ' on' : ''}" aria-hidden="true">${sel ? '<svg viewBox="0 0 24 24"><path d="m6 12.5 4 4 8-9"/></svg>' : ''}</span>` : '';
  return `<button class="row" data-act="${ui.sel ? 'seltx' : 'edit'}" data-id="${x.id}"${ui.sel ? '' : ' data-lp="txmenu"'}${ui.sel ? ` aria-pressed="${sel}"` : ''} aria-label="${esc(aria)}">${tick}${ic}<div class="grow"><div class="t1">${esc(title)}</div>${extra ? `<div class="t2">${esc(extra)}</div>` : ''}<div class="t2">${esc(sub)} · <span class="tag">${badge}</span></div></div><div class="amt"><div class="num${cls}">${amt}</div>${fx}${spl ? `<div class="spl num${so > 0 ? ' owe' : ''}">${esc(spl)}</div>` : ''}${nc}</div></button>`;
}

/* ---------- screens ---------- */
const BUTA = '<svg class="buta" viewBox="0 0 120 150" aria-hidden="true"><path d="M70 10c32 4 46 40 38 74-8 36-42 58-70 50C14 127 4 102 12 80c8-22 34-28 46-14 10 11 4 28-10 26"/><path d="M68 32c20 6 28 32 22 54-6 22-28 36-46 30" stroke-dasharray="1 9"/></svg>';
/* ---------- monthly summary (the 1st to the 3rd) ---------- */
// The month that just ended, while its summary is offered: the 1st to the 3rd, with at least 5 entries.
function readyMonth() {
  if (TODAY.getDate() > 3) return null;
  const lm = new Date(TODAY.getFullYear(), TODAY.getMonth() - 1, 1), ym = iso(lm).slice(0, 7);
  return S.tx.filter(x => x.d.startsWith(ym)).length >= 5 ? ym : null;
}
function monthSummary(ym) {
  const start = new Date(+ym.slice(0, 4), +ym.slice(5, 7) - 1, 1), prev = iso(new Date(start.getFullYear(), start.getMonth() - 1, 1)).slice(0, 7);
  const inM = S.tx.filter(x => x.d.startsWith(ym)), ex = inM.filter(x => x.type === 'exp');
  const pex = S.tx.filter(x => x.type === 'exp' && x.d.startsWith(prev));
  const by = {}, pby = {}; ex.forEach(x => by[x.cat] = (by[x.cat] || 0) + x.amt); pex.forEach(x => pby[x.cat] = (pby[x.cat] || 0) + x.amt);
  const top = Object.entries(by).sort((a, b) => b[1] - a[1])[0];
  let big = null; for (const c in by) if (pby[c] > 0) { const ch = (by[c] - pby[c]) / pby[c]; if (!big || Math.abs(ch) > Math.abs(big[1])) big = [c, ch]; }
  const vis = {}; ex.filter(x => !x.settle && x.note).forEach(x => { const k = x.note.trim().toLowerCase(); vis[k] = vis[k] || [x.note.trim(), 0]; vis[k][1]++; });
  const most = Object.values(vis).filter(v => v[1] > 1).sort((a, b) => b[1] - a[1])[0];
  return { ym, start, prevStart: new Date(start.getFullYear(), start.getMonth() - 1, 1), spent: sumE(ex), prevSpent: sumE(pex), inc: sumE(inM.filter(x => x.type === 'inc')), top, big, most };
}
function sheetSummary(q) {
  const m = monthSummary(q.ym), mx = Math.max(m.spent, m.prevSpent, 1), mn = monthName(m.start), pn = monthName(m.prevStart);
  const ch = m.prevSpent > 0 ? Math.round((m.spent - m.prevSpent) / m.prevSpent * 100) : null;
  const sign = n => n > 0 ? '+' : n < 0 ? '−' : '';
  const diff = S.budget - m.spent, saved = m.inc - m.spent;
  const stat = (k, v, sub, col) => `<div class="stat"><div class="k">${k}</div><div class="v num"${col ? ` style="color:${col}"` : ''}>${v}</div><div class="s">${sub}</div></div>`;
  return `<div class="grab"></div><div class="shd"><div><h3 id="sh-t">${t('sumTitle', { m: mn })}</h3><div class="t2">${t('sumSub')}</div></div><button class="link" data-act="close">${t('sumDone')}</button></div>
  <section class="sumhero">${BUTA}<div class="lab" style="color:var(--onhero2)">${t('sumSpent', { m: mn })}</div><div class="huge num">${fmt(m.spent)} <small>AZN</small></div>
  ${ch !== null ? `<span class="ppill">${svg(ch > 0 ? 'arrup' : 'arrdn')}${sign(ch)}${Math.abs(ch)}%</span>` : ''}
  <div class="cmpbars"><div><span>${esc(pn)}</span><span class="tr"><i style="width:${m.prevSpent / mx * 100}%;background:rgba(255,255,255,.45)"></i></span><span class="num">${fmt0(m.prevSpent)}</span></div><div><span>${esc(mn)}</span><span class="tr"><i style="width:${m.spent / mx * 100}%;background:var(--gold)"></i></span><span class="num">${fmt0(m.spent)}</span></div></div></section>
  <div class="stats">
  ${S.budget > 0 ? stat(t('sumBudget'), fmt0(Math.abs(diff)), diff >= 0 ? t('sumUnder') : t('sumOver'), diff >= 0 ? 'var(--pos)' : 'var(--neg)') : stat(t('sumBudget'), '—', t('sumNoBudget'))}
  ${stat(t('sumSaved'), fmt0(saved), t('sumSavedS'), saved < 0 ? 'var(--neg)' : 'var(--goldt)')}
  ${m.top ? `<div class="stat"><div class="k">${t('sumTop')}</div><div class="v num" style="display:flex;gap:6px;align-items:center">${catIc(m.top[0])}${fmt0(m.top[1])}</div><div class="s">${esc(cn(m.top[0]))}</div></div>` : ''}
  ${m.big ? stat(t('sumChange'), sign(Math.round(m.big[1] * 100)) + Math.abs(Math.round(m.big[1] * 100)) + '%', esc(cn(m.big[0])), m.big[1] > 0 ? 'var(--warn)' : 'var(--pos)') : ''}
  </div>
  ${m.most ? `<section class="card pad sumvis"><span class="gold">${svg('trophy')}</span><span>${t('sumVisited', { p: esc(m.most[0]), n: tn('visits', m.most[1]) })}</span></section>` : ''}
  <button class="btn wide" style="margin-top:14px" data-act="sumrep" data-v="${m.ym}">${t('sumReport', { m: mn })}</button>
  <button class="btn plain wide" data-act="close">${t('sumDone')}</button>`;
}
function home() {
  const b = bal(), ws = visWallets(), cards = ws.filter(w => w.kind === 'card');
  const monthTx = S.tx.filter(x => x.d.startsWith(YM));
  const spent = sumE(monthTx.filter(x => x.type === 'exp'));
  const inc = sumE(monthTx.filter(x => x.type === 'inc'));
  const dl = dim(TODAY) - TODAY.getDate() + 1;
  const due = S.subs.filter(s => { const st = subState(s); return st === 'overdue' || (st === 'upcoming' && subDay(s) - TODAY.getDate() <= 1); });
  // Tapping a wallet card filters the latest entries below to that wallet; All cards (or the same card again) clears it.
  const hw = ui.homeW && walletById(ui.homeW) ? ui.homeW : null;
  const wcard = (w) => `<button class="wal" data-act="hw" data-v="${w.id}" aria-pressed="${hw === w.id}" aria-label="${esc(wn(w.id))}, ${fmt(b[w.id])} AZN"><span class="wn">${svg(w.kind === 'card' ? 'card' : 'cash')}<span>${esc(wn(w.id))}</span></span><span><span class="wb num" style="display:block">${fmt(b[w.id])}<small>AZN</small></span></span></button>`;
  const allCard = cards.length ? `<button class="wal all" data-act="hw" data-v="all" aria-pressed="${!hw}" aria-label="${t('allCards')}, ${fmt(cards.reduce((a, w) => a + b[w.id], 0))} AZN"><span class="wn">${svg('wallets')}<span>${t('allCards')}</span></span><span><span class="wb num" style="display:block">${fmt(cards.reduce((a, w) => a + b[w.id], 0))}<small>AZN</small></span><span class="ws">${t('nCards', { n: cards.length })}</span></span></button>` : '';
  let hero;
  if (S.budget > 0) {
    const safe = Math.max(0, (S.budget - spent) / dl);
    const pace = (TODAY.getDate() / dim(TODAY)) * 100, used = spent / S.budget * 100, ahead = spent - S.budget * TODAY.getDate() / dim(TODAY);
    const pill = spent > S.budget ? t('overBudget') : ahead >= 1 ? t('aheadPace', { a: fmt0(ahead) }) : t('onPace');
    // When a payment comes in (added here or synced from the phone), the amount counts to its new value and the bar fills.
    const key = TD + '|' + S.budget, was = ui.heroShown && ui.heroShown.key === key ? ui.heroShown : null;
    ui.heroAnim = was && (Math.abs(was.safe - safe) >= 0.005 || Math.abs(was.used - used) > 0.01) ? { safe: was.safe, used: was.used, delta: r2(spent - was.spent) } : null;
    ui.heroShown = { key, safe, used, spent };
    hero = `<section class="hero" id="hero">${BUTA}<div class="lab">${t('safe')}</div><div class="huge num"><span id="hsafe" data-v="${safe}">${fmt(safe)}</span> <small>AZN</small></div><div class="t2">${t('safeHint', { b: fmt0(S.budget), d: dl })}</div>
    <div class="pace" aria-hidden="true"><div class="ptrack"><div class="pfill${spent > S.budget ? ' over' : ''}" id="hfill" data-w="${Math.min(100, used)}%" style="width:${Math.min(100, used)}%"></div><div class="pmark" style="left:${pace}%"></div></div></div>
    <div class="prow"><span class="num">${t('spentOfB', { a: fmt(spent), b: fmt0(S.budget) })}</span><span class="ppill">${pill}</span></div></section>`;
  } else {
    hero = `<section class="card pad"><div class="lab">${t('safe')}</div><p class="t2 para" style="margin:2px 0 10px">${t('setBudgetHero')}</p><button class="btn sm" data-act="sheet" data-v="budget">${t('setBudget')}</button></section>`;
  }
  const month = `<section class="card pad figrow"><div><div class="lab">${t('spentIn', { m: monthName(TODAY) })}</div><b class="num">${fmt(spent)} AZN</b></div><div><div class="lab">${t('income')}</div><b class="num pos">+${fmt(inc)} AZN</b></div></section>`;
  const latest = sorted().filter(x => !hw || x.w === hw || x.to === hw).slice(0, 8);
  const pick = sorted().filter(needsCat).slice(0, 5);
  const lk = linkedTx(), look = sorted().filter(x => x.d >= iso(addDays(TODAY, -60))).map(x => ({ x, s: subMatch(x, lk) })).filter(o => o.s || o.x.est).slice(0, 5);
  const lookCard = look.length ? `<div class="sh"><h2>${t('attention')}</h2></div><section class="card">${look.map(({ x, s }) => s
    ? `<div class="row sr" style="flex-direction:column;align-items:stretch;gap:8px"><div><div class="t1">${esc(t('isThisSub', { n: s.name }))}</div><div class="t2">${esc(x.note || cn(x.cat))} · <span class="num">${fmt(x.amt)} AZN</span> · ${esc(dayLabel(x.d))}</div></div><div style="display:flex;gap:8px;flex-wrap:wrap"><button class="btn sm" data-act="paylink" data-id="${s.id}" data-x="${x.id}">${t('yesPaid')}</button><button class="btn sm sec" data-act="notsub" data-id="${x.id}">${t('no')}</button></div></div>`
    : `<button class="row" data-act="edit" data-id="${x.id}"><span class="ic w">${svg('alert')}</span><div class="grow"><div class="t1">${esc(t('checkAznT', { n: x.note || cn(x.cat) }))}</div><div class="t2">${esc(t('checkAznH', { o: fmt(x.orig) + ' ' + x.cur, a: fmt(x.amt) + ' AZN' }))}</div></div>${svg('chev', 'chev')}</button>`).join('')}</section>` : '';
  const sug = paybackSug(), ow = owedList(), owTot = r2(ow.reduce((a, o) => a + o.f.a, 0));
  const pbCard = sug ? `<div class="sh"><h2>${t('attention')}</h2></div><section class="card"><div class="row sr" style="flex-direction:column;align-items:stretch;gap:8px"><div><div class="t1">${esc(t('isPayback', { n: frName(sug.o.f, sug.o.i), p: sug.o.x.note || cn(sug.o.x.cat) }))}</div><div class="t2">${esc(t('isPaybackH', { a: fmt(sug.inc.amt) + ' AZN', w: wn(sug.inc.w), f: sug.inc.note || cn(sug.inc.cat) }))}</div></div><div style="display:flex;gap:8px;flex-wrap:wrap"><button class="btn sm" data-act="pblink" data-x="${sug.inc.id}" data-id="${sug.o.x.id}" data-i="${sug.o.i}">${t('yesPayback')}</button><button class="btn sm sec" data-act="pbno" data-x="${sug.inc.id}">${t('noIncome')}</button></div></div></section>` : '';
  const owedCard = ow.length ? `<button class="card pad owedcard" data-act="owed"><span class="ic" style="background:var(--gold)">${svg('users')}</span><span class="grow"><b>${t('owedT')}</b><span class="t2">${esc([...new Set(ow.map(o => frName(o.f, o.i)))].join(', '))}</span></span><b class="num">${fmt(owTot)} AZN</b>${svg('chev', 'chev')}</button>` : '';
  const g = {}; latest.forEach(x => (g[x.d] = g[x.d] || []).push(x));
  const groups = Object.keys(g).map(d => { const sp = sumE(g[d].filter(x => x.type === 'exp')); return `<div class="dayh"><span>${esc(dayLabel(d))}</span><span class="num">${sp ? '−' + fmt(sp) + ' AZN' : ''}</span></div><section class="card">${g[d].map(txRow).join('')}</section>`; }).join('');
  const left = `<div class="date">${esc(cap(fullDate(TODAY)))}</div><h1 class="lt">${t('home')}</h1>
  ${ws.length ? `<div class="wallets" role="group" aria-label="${t('wallets')}">${allCard}${cards.map(wcard).join('')}${ws.filter(w => w.kind !== 'card').map(wcard).join('')}</div>` : ''}
  ${readyMonth() ? `<button class="card pad sumcard" data-act="summary" data-v="${readyMonth()}"><span class="sico">${svg('spark')}</span><b>${t('sumCard', { m: monthName(new Date(+readyMonth().slice(0, 4), +readyMonth().slice(5, 7) - 1, 1)) })}</b>${svg('chev')}</button>` : ''}
  ${hero}${month}
  ${due.length ? `<section class="card">${due.map(subRow).join('')}</section>` : ''}
  ${lookCard}${pbCard}${owedCard}
  ${pick.length ? `<div class="sh"><h2>${t('needsCatTitle')}</h2></div><p class="hint">${t('needsCatHint')}</p><section class="card">${pick.map(txRow).join('')}</section>` : ''}`;
  const right = `<div class="sh"><h2>${t('latest')}</h2>${latest.length ? `<button class="link" data-act="all">${t('seeAll')}</button>` : ''}</div>${latest.length ? groups : `<section class="card"><p class="empty para">${hw ? '—' : t('noEntries')}</p></section>`}`;
  return `${S.sample ? `<div class="card pad wrap" style="margin-top:8px"><div class="t1">${t('sampleOn')}</div><button class="btn" style="margin-top:8px" data-act="startown">${t('startOwn')}</button></div>` : ''}
  ${!storageOK ? `<div class="bad">${t('noStorage')}</div>` : ''}<div class="homegrid"><div>${left}</div><div>${right}</div></div>`;
}
function heroAnimRun() {
  const A = ui.heroAnim; ui.heroAnim = null;
  const n = document.getElementById('hsafe'); if (!A || !n || ui.tab !== 'home' || ui.page) return;
  countTo(n, A.safe, +n.dataset.v, fmt, 900);
  const f = document.getElementById('hfill');
  if (f && !RM()) { f.style.transition = 'none'; f.style.width = Math.min(100, A.used) + '%'; void f.offsetWidth; f.style.transition = ''; f.style.width = f.dataset.w; }
  if (A.delta && Math.abs(A.delta) >= 0.01) {
    const h = document.getElementById('hero');
    h.insertAdjacentHTML('beforeend', `<span class="hdelta num" aria-hidden="true">${A.delta > 0 ? '−' : '+'}${fmt(Math.abs(A.delta))} AZN</span>`);
    setTimeout(() => { const d = h.querySelector('.hdelta'); if (d) d.remove(); }, 2200);
  }
}
function txPage() {
  const sel = ui.sel, vis = sel ? txFiltered().filter(x => sel.includes(x.id)) : [];
  const allOn = sel && txFiltered().length > 0 && txFiltered().every(x => sel.includes(x.id));
  const top = sel
    ? `<div class="selhead"><button class="link" data-act="selall">${allOn ? t('deselAll') : t('selAll')}</button><button class="link" data-act="seldone"><b>${t('doneB')}</b></button></div><h1 class="lt">${vis.length ? t('nSel', { n: vis.length }) : t('selItems')}</h1>`
    : `<div class="selhead"><button class="link" data-act="back">‹ ${t('back')}</button>${txFiltered().length ? `<button class="link" data-act="selstart"><b>${t('selectB')}</b></button>` : ''}</div><h1 class="lt">${t('transactions')}</h1>`;
  const bar = sel ? `<div class="selbar"><span class="t2">${vis.length ? t('selSum', { n: vis.length, s: fmt(sumE(vis.filter(x => x.type === 'exp'))) + ' AZN' }) : t('tapSel')}</span><button class="btn danger" data-act="askdelsel"${vis.length ? '' : ' disabled'}>${vis.length ? t('delN', { n: vis.length }) : t('del')}</button></div>` : '';
  return `${top}${bar}
  ${ui.f.cat && ui.f.d1 ? `<div class="fpill"><span class="dot" style="background:${catCol(ui.f.cat)}"></span><b>${esc(cn(ui.f.cat))}</b><span class="t2 num">${esc(short(ui.f.d1))} – ${esc(short(ui.f.d2))}</span><button class="link" data-act="clrf">${t('clearFilter')}</button></div>` : ''}
  <input class="in search" type="search" id="q" placeholder="${t('search')}" aria-label="${t('search')}" value="${esc(ui.f.q)}">
  <div class="chips" role="group" aria-label="${t('wallet')}" style="margin-bottom:8px">${[['all', t('all')], ...S.wallets.filter(w => !w.hidden || w.id === ui.f.w).map(w => [w.id, wn(w.id)])].map(([v, l]) => `<button class="chip" data-act="fw" data-v="${v}" aria-pressed="${ui.f.w === v}">${esc(l)}</button>`).join('')}</div>
  <div class="segc" role="group" aria-label="${t('type')}">${[['all', t('all')], ['exp', t('expense')], ['inc', t('income')], ['tr', t('transfer')]].map(([v, l]) => `<button data-act="ft" data-v="${v}" aria-pressed="${ui.f.type === v}">${l}</button>`).join('')}</div>
  <label class="catf"><span class="vh">${t('category')}</span><select class="in" id="fcat">${[['', t('allCats')], ...S.cats.filter(c => (ui.f.type === 'all' || ui.f.type === 'tr' || c.inc === (ui.f.type === 'inc')) && (!c.hidden || c.id === ui.f.cat)).map(c => [c.id, cn(c.id)])].map(([v, l]) => `<option value="${esc(v)}"${(ui.f.cat || '') === v ? ' selected' : ''}>${esc(l)}</option>`).join('')}</select></label>
  <div id="txl">${txList()}</div>`;
}
function txFiltered() {
  const q = ui.f.q.trim().toLowerCase(), f = ui.f;
  return sorted().filter(x => (f.w === 'all' || x.w === f.w || x.to === f.w) && (f.type === 'all' || x.type === f.type) && (!f.cat || x.cat === f.cat) && (!f.d1 || (x.d >= f.d1 && x.d <= f.d2)) && (!q || [x.note, x.friend, x.cat && cn(x.cat), wn(x.w), x.to && wn(x.to), fmt(x.amt)].join(' ').toLowerCase().includes(q)));
}
function txList() {
  const L = txFiltered();
  if (!L.length) return `<p class="empty">—</p>`;
  const g = {}; L.slice(0, 600).forEach(x => (g[x.d] = g[x.d] || []).push(x));
  return Object.keys(g).map(d => { const sp = sumE(g[d].filter(x => x.type === 'exp')); return `<div class="dayh"><span>${esc(dayLabel(d))}</span><span class="num">${sp ? '−' + fmt(sp) : ''}</span></div><section class="card">${g[d].map(txRow).join('')}</section>`; }).join('');
}

function range(mode, a) {
  const d = parse(a);
  if (mode === 'day') return [d, d];
  if (mode === 'week') { const s = addDays(d, -((d.getDay() + 6) % 7)); return [s, addDays(s, 6)]; }
  return [new Date(d.getFullYear(), d.getMonth(), 1), new Date(d.getFullYear(), d.getMonth() + 1, 0)];
}
const shift = (mode, a, n) => { const d = parse(a); if (mode === 'day') return iso(addDays(d, n)); if (mode === 'week') return iso(addDays(d, 7 * n)); return iso(new Date(d.getFullYear(), d.getMonth() + n, 1)); };
const within = (s, e) => x => x.d >= iso(s) && x.d <= iso(e);
const fmtRange = dateRange;
function periodName(mode, s, e) {
  if (mode === 'day') return dayLabel(iso(s));
  if (mode === 'month') return monthYear(s);
  return fmtRange(s, e);
}
// The history covers a comparison window when it starts no later than a quarter of the way in.
// "+4175% vs October" after a few days of October says nothing, so such comparisons are left out.
function histCovers(ws, we, first) {
  if (!first) return false;
  const f = parse(first); if (f <= ws) return true; if (f > we) return false;
  return (daysBetween(first, iso(we)) + 1) / (daysBetween(iso(ws), iso(we)) + 1) >= 0.75;
}
function reports() {
  const { mode, a } = ui.rep, [s, e] = range(mode, a);
  const effE = e > TODAY ? TODAY : e;
  const inP = S.tx.filter(within(s, effE));
  const exp = inP.filter(x => x.type === 'exp'), spent = sumE(exp), inc = sumE(inP.filter(x => x.type === 'inc'));
  const [ps, pEnd] = range(mode, shift(mode, a, -1));
  const span = Math.round((effE - s) / 864e5);
  let pe = addDays(ps, span); if (pe > pEnd) pe = pEnd;
  const pexp = S.tx.filter(x => x.type === 'exp' && within(ps, pe)(x));
  const first = S.tx.reduce((m, x) => !m || x.d < m ? x.d : m, '');
  const fair = histCovers(ps, pe, first);
  const canNext = range(mode, shift(mode, a, 1))[0] <= TODAY;
  const bc = {}; exp.forEach(x => bc[x.cat] = (bc[x.cat] || 0) + x.amt);
  const pc = {}; pexp.forEach(x => pc[x.cat] = (pc[x.cat] || 0) + x.amt);
  const cats = Object.entries(bc).sort((x, y) => y[1] - x[1]);
  const cols = chartCols(cats.map(c => c[0]));
  if (ui.rep.sel && !bc[ui.rep.sel]) ui.rep.sel = null;
  if (ui.rep.day && (ui.rep.day < iso(s) || ui.rep.day > iso(effE))) ui.rep.day = null;
  ui.repData = { exp, inP, bc, cols, spent };
  let chart = '';
  if (mode !== 'day') {
    const days = []; for (let d = new Date(s); d <= e; d = addDays(d, 1)) days.push(iso(d));
    const v = days.map(d => sumE(exp.filter(x => x.d === d)));
    // A dashed line at the daily budget (the monthly budget spread over the month) when one is set.
    const dBud = S.budget > 0 ? S.budget / dim(s) : 0;
    const mx = Math.max(...v, dBud * 1.15, 1);
    const lab = (d, i) => mode === 'week' ? cap(dn().ws[parse(d).getDay()]).replace(/\.$/, '') : ((i % 7 === 0) ? String(parse(d).getDate()) : '');
    chart = `<div class="bchart"><div class="bars" id="bars" role="group" aria-label="${t('totalSpent')}">${days.map((d, i) => `<button class="bar${d === TD ? ' on' : ''}${dBud && v[i] > dBud ? ' over' : ''}${d === ui.rep.day ? ' sel' : ''}" data-act="rpick" data-v="${d}" ${d > TD ? 'disabled' : ''} aria-label="${esc(dayLabel(d))}: ${fmt(v[i])} AZN"><i data-h="${v[i] / mx * 100}%" style="height:${v[i] / mx * 100}%"></i></button>`).join('')}</div>
    ${dBud ? `<div class="bline" style="bottom:${dBud / mx * 100}%" aria-hidden="true"></div>` : ''}</div>
    <div class="blab" aria-hidden="true">${days.map((d, i) => `<span>${lab(d, i)}</span>`).join('')}</div>
    ${dBud ? `<div class="blegend"><i aria-hidden="true"></i>${t('dayBudget', { a: fmt(dBud) })}</div>` : ''}
    <div class="scrub${ui.rep.day ? ' on' : ''}" id="scrub" aria-live="polite">${scrubHTML()}</div>`;
  }
  const pname = mode === 'day' ? dayLabel(iso(ps)) : (iso(pe) === iso(pEnd) ? periodName(mode, ps, pe) : fmtRange(ps, pe));
  const chg = c => { const p = pc[c]; if (!p || !fair) return ''; const r = Math.round((bc[c] - p) / p * 100); return `<span class="${r > 0 ? 'warnt' : 'pos'}" style="font-weight:600">${r > 0 ? '+' : ''}${r}%</span>`; };
  ui.repRange = [iso(s), iso(effE)];
  const ndays = span + 1;
  const pspent = sumE(pexp), pchg = pspent > 0 ? Math.round((spent - pspent) / pspent * 100) : 0;
  const cmp = fair && pspent > 0;
  const sel = ui.rep.sel;
  ui.repData.M = { mode, spent, inc, cmp, fair, pchg, pname, pspent, ndays };
  if (ui.rep.place && !exp.some(x => x.note === ui.rep.place && (!sel || x.cat === sel))) ui.rep.place = null;
  return `<h1 class="lt" style="margin-top:12px">${t('reports')}</h1>
  <button class="card pad sumcard" data-act="stats"><span class="sico">${svg('chart')}</span><span class="grow"><b style="display:block">${t('stats')}</b><span class="t2 para">${t('statsOpen')}</span></span>${svg('chev')}</button>
  <div class="segc" role="group" aria-label="${t('reports')}">${['day', 'week', 'month'].map(m => `<button data-act="rmode" data-v="${m}" aria-pressed="${mode === m}">${t(m)}</button>`).join('')}</div>
  <div class="pnav"><button class="icb" data-act="rnav" data-v="-1" aria-label="${t('back')}">${svg('left', 'ico')}</button><b id="rtitle">${esc(periodName(mode, s, e))}</b><button class="icb" data-act="rnav" data-v="1" ${canNext ? '' : 'disabled'} aria-label="${t('more')}">${svg('chev', 'ico')}</button></div>
  <div id="repbody">
  <section class="card pad" id="repcard"><div id="repsum">${sumHTML()}</div>${chart}</section>
  <div class="sh"><h2>${t('byCat')}</h2></div>
  <section class="card${cats.length ? ' pad' : ''}" id="catcard">${cats.length ? donut(cats, spent, cols, sel) + `<p class="hint" style="margin:10px 0 0">${fair && pspent > 0 ? t('vsWhat', { p: esc(pname) }) + '<br>' : ''}${t('tapSlice')}</p>` + cats.map(([c, v]) => `<div class="lgrp" data-c="${esc(c)}"><button class="row lrow${sel === c ? ' on' : ''}" data-act="rsel" data-v="${esc(c)}" aria-expanded="${sel === c}"><span class="dot" style="background:${cols[c]}"></span><span class="grow t1">${esc(cn(c))}</span><span class="t2 num">${Math.round(v / spent * 100)}%</span>${chg(c)}<span class="num amt">${fmt(v)}</span>${svg('chev', 'chev')}</button>${sel === c ? catPanel(c) : ''}</div>`).join('') : `<p class="empty">${t('noSpend')}</p>`}</section>
  ${mode === 'day' ? `<section class="card">${inP.length ? sorted().filter(within(s, e)).map(txRow).join('') : `<p class="empty">${t('noSpend')}</p>`}</section>` : `<div id="places">${placesHTML()}</div>`}
  </div>`;
}
// The top of the totals card: the whole period, or the day picked on the bars.
function sumHTML() {
  const M = ui.repData.M, d = ui.rep.day;
  if (d && M.mode !== 'day') {
    const dx = ui.repData.exp.filter(x => x.d === d), sp = sumE(dx), inc = sumE(ui.repData.inP.filter(x => x.type === 'inc' && x.d === d));
    const avg = M.spent / M.ndays, r = avg > 0 ? Math.round((sp - avg) / avg * 100) : 0;
    const dBud = S.budget > 0 ? S.budget / dim(parse(d)) : 0;
    return `<div class="lab sumday"><span>${t('totalSpent')} · ${esc(dayLabel(d))}</span><button class="link mini" data-act="rdayclr">${t('wholePeriod')} ✕</button></div>
    <div class="sumrow"><div class="rhuge num"><span id="repspent" data-v="${sp}">${fmt(sp)}</span> <small>AZN</small></div>${avg > 0 && sp > 0 ? `<span class="pill ${r > 0 ? 'warn' : 'pos'}">${svg(r > 0 ? 'arrup' : 'arrdn')}${Math.abs(r)}% ${t('vsDayAvg')}</span>` : ''}</div>
    <div class="t2 para">${tn('pays', dx.length)}${dBud ? ' · ' + (sp > dBud ? t('overDayBud', { a: fmt(sp - dBud) }) : t('underDayBud', { a: fmt(dBud - sp) })) : ''}</div>
    <div class="minifigs"><span>${t('income')} <b class="num pos">+<span data-cnt="${inc}">${fmt(inc)}</span></b></span><span>${t('saved')} <b class="num">${inc - sp < 0 ? '−' : ''}<span data-cnt="${Math.abs(inc - sp)}">${fmt(Math.abs(inc - sp))}</span></b></span></div>
    <div class="t2">${t('dailyAvg', { a: fmt(avg) })}</div>`;
  }
  const { spent, inc, cmp, fair, pchg, pname, pspent, ndays, mode } = M;
  return `<div class="lab">${t('totalSpent')}</div><div class="sumrow"><div class="rhuge num"><span id="repspent" data-v="${spent}">${fmt(spent)}</span> <small>AZN</small></div>${cmp ? `<span class="pill ${pchg > 0 ? 'warn' : 'pos'}">${svg(pchg > 0 ? 'arrup' : 'arrdn')}${Math.abs(pchg)}% ${t('vsPrevPill', { p: esc(pname) })}</span>` : ''}</div>
  ${cmp ? `<div class="t2 para">${t('sameDaysP', { p: esc(pname), a: fmt(pspent) })}</div>` : !fair && spent > 0 && pspent > 0 ? `<div class="t2 para">${t('cmpFew', { p: esc(pname) })}</div>` : ''}
  <div class="minifigs"><span>${t('income')} <b class="num pos">+<span data-cnt="${inc}">${fmt(inc)}</span></b></span><span>${t('saved')} <b class="num">${inc - spent < 0 ? '−' : ''}<span data-cnt="${Math.abs(inc - spent)}">${fmt(Math.abs(inc - spent))}</span></b></span></div>
  ${mode !== 'day' ? `<div class="t2">${t('dailyAvg', { a: fmt(spent / ndays) })}</div>` : ''}`;
}
// Redraws the top of the totals card; the numbers count from what was there.
function updateSum() {
  const box = document.getElementById('repsum'); if (!box) return;
  const old = document.getElementById('repspent'), from = old ? +old.dataset.v : 0, cnt = [...box.querySelectorAll('[data-cnt]')].map(el => +el.dataset.cnt);
  box.innerHTML = sumHTML();
  const sp = document.getElementById('repspent'); if (sp) countTo(sp, from, +sp.dataset.v, fmt, 400);
  box.querySelectorAll('[data-cnt]').forEach((el, i) => countTo(el, cnt[i] || 0, +el.dataset.cnt, fmt, 400));
}
// Top places: for the picked category only, when one is picked. Tapping a place lists its payments.
function placesHTML() {
  const sel = ui.rep.sel, L = ui.repData.exp.filter(x => x.note && !x.settle && (!sel || x.cat === sel));
  const merch = {}, visits = {}; L.forEach(x => { merch[x.note] = (merch[x.note] || 0) + x.amt; visits[x.note] = (visits[x.note] || 0) + 1; });
  const tops = Object.entries(merch).sort((x, y) => y[1] - x[1]).slice(0, sel ? 8 : 5);
  if (!tops.length) return sel ? `<div class="sh"><h2>${t('topMerch')}</h2></div><section class="card"><p class="empty">${t('noPlaces', { c: esc(cn(sel)) })}</p></section>` : '';
  const pl = ui.rep.place, col = sel ? ui.repData.cols[sel] : '';
  return `<div class="sh"><h2>${t('topMerch')}${sel ? ` <span class="shsub"><span class="dot" style="background:${col}"></span>${esc(cn(sel))}</span>` : ''}</h2></div><section class="card">${tops.map(([m, v], i) => `<div class="pgrp"><button class="row place lrow${pl === m ? ' on' : ''}" data-act="rplace" data-v="${esc(m)}" aria-expanded="${pl === m}"><span class="rk${i === 0 ? ' r1' : ''}">${i + 1}</span><div class="grow"><div class="t1">${esc(m)}</div><div class="t2">${tn('visits', visits[m])}</div><div class="minibar"><i style="width:${v / tops[0][1] * 100}%${col ? ';background:' + col : ''}"></i></div></div><div class="num amt">${fmt(v)}</div>${svg('chev', 'chev')}</button>${pl === m ? `<div class="catpay">${L.filter(x => x.note === m).sort((a, b) => (b.d + b.t).localeCompare(a.d + a.t) || b.id - a.id).map(txRow).join('')}</div>` : ''}</div>`).join('')}</section>`;
}
function updatePlaces() { const b = document.getElementById('places'); if (b) b.innerHTML = placesHTML(); }
// Spending by category as a ring (inner radius 62%). Tapping a slice picks that category, as its row does.
function donut(cats, total, cols, sel) {
  const C = 2 * Math.PI * 40; let acc = 0;
  const arcs = cats.map(([c, v]) => { const len = v / total * C; const a = `<circle class="sl${sel ? (sel === c ? ' on' : ' dim') : ''}" r="40" cx="60" cy="60" fill="none" stroke="${cols[c]}" stroke-width="18" stroke-dasharray="${Math.max(len - (cats.length > 1 ? 1.5 : 0), 0.5)} ${C}" stroke-dashoffset="${-acc}" transform="rotate(-90 60 60)" data-act="rsel" data-v="${esc(c)}"><title>${esc(cn(c))}: ${fmt(v)} AZN</title></circle>`; acc += len; return a; }).join('');
  return `<div class="donut"><svg viewBox="0 0 120 120" role="img" aria-label="${t('byCat')}">${arcs}${donutMid(sel)}</svg></div>`;
}
const clip = (s, n) => s.length > n ? s.slice(0, n - 1) + '…' : s;
function donutMid(sel) {
  const { bc, spent } = ui.repData;
  return sel && bc[sel]
    ? `<g class="mid"><text x="60" y="52" text-anchor="middle" class="dl">${esc(clip(cn(sel), 16))}</text><text x="60" y="67" text-anchor="middle" class="dv">${fmt0(bc[sel])}</text><text x="60" y="79" text-anchor="middle" class="dl">${Math.round(bc[sel] / spent * 100)}%</text></g>`
    : `<g class="mid"><text x="60" y="57" text-anchor="middle" class="dl">${t('totalSpent')}</text><text x="60" y="73" text-anchor="middle" class="dv">${fmt0(spent)}</text></g>`;
}
// A picked category's payments in the period, biggest day last-first, under its row.
function catPanel(c) {
  const L = ui.repData.exp.filter(x => x.cat === c).sort((a, b) => (b.d + b.t).localeCompare(a.d + a.t) || b.id - a.id);
  return `<div class="catpay">${L.slice(0, 5).map(txRow).join('')}<button class="link" data-act="rcat" data-v="${esc(c)}">${t('seeAllN', { n: L.length })} ›</button></div>`;
}
function selectCat(c, fromRing) {
  const sel = ui.rep.sel = ui.rep.sel === c ? null : c;
  ui.rep.place = null; updatePlaces();
  const card = document.getElementById('catcard'); if (!card) return;
  card.querySelectorAll('circle.sl').forEach(el => { el.classList.toggle('on', el.dataset.v === sel); el.classList.toggle('dim', !!sel && el.dataset.v !== sel); });
  const mid = card.querySelector('.mid'); if (mid) mid.outerHTML = donutMid(sel);
  card.querySelectorAll('.catpay').forEach(el => el.remove());
  card.querySelectorAll('.lgrp').forEach(g => {
    const on = g.dataset.c === sel, b = g.querySelector('.lrow');
    b.classList.toggle('on', on); b.setAttribute('aria-expanded', on);
    if (on) { b.insertAdjacentHTML('afterend', catPanel(sel)); if (fromRing) b.scrollIntoView({ block: 'nearest', behavior: RM() ? 'auto' : 'smooth' }); }
  });
}
// The bar chart's read-out: the picked day's total and its biggest payments.
function scrubHTML() {
  const d = ui.rep.day;
  if (!d) return `<p class="hint">${t('scrubHint')}</p>`;
  const L = ui.repData.exp.filter(x => x.d === d).sort((a, b) => b.amt - a.amt), tot = sumE(L);
  return `<div class="scrubh"><b>${esc(dayLabel(d))}</b><span class="num">${tot ? '−' + fmt(tot) + ' AZN' : t('dayNone')}</span></div>
  ${L.slice(0, 3).map(x => `<div class="scrubr"><span class="dot" style="background:${ui.repData.cols[x.cat] || catCol(x.cat)}"></span><span class="grow">${esc(x.settle ? t('friendTo', { n: x.friend }) : (x.note || cn(x.cat)))}</span><span class="num">${fmt(x.amt)}</span></div>`).join('')}
  <div class="scrubf"><span class="t2">${L.length > 3 ? t('morePays', { n: L.length - 3 }) : ''}</span><button class="link mini" data-act="rday" data-v="${d}">${t('openDay')} ›</button></div>`;
}
function pickDay(d) {
  if (!d || d > TD || d === ui.rep.day) return;
  ui.rep.day = d;
  document.querySelectorAll('#bars .bar').forEach(b => b.classList.toggle('sel', b.dataset.v === d));
  const sc = document.getElementById('scrub'); if (sc) { sc.innerHTML = scrubHTML(); sc.classList.add('on'); }
  updateSum();
  if (navigator.vibrate) try { navigator.vibrate(4); } catch (e) {}
}
/* ---------- small animations: numbers that count, bars that grow, a card that slides in ---------- */
const RM = () => !!(window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);
function countTo(el, from, to, f = fmt, ms = 650) {
  if (!el) return;
  if (RM() || from === to) { el.textContent = f(to); return; }
  const t0 = performance.now();
  const step = now => { const k = Math.min(1, (now - t0) / ms), q = 1 - Math.pow(1 - k, 3); el.textContent = f(from + (to - from) * q); if (k < 1) requestAnimationFrame(step); };
  el.textContent = f(from); requestAnimationFrame(step);
}
// Before Reports moves to another period: remember what is on screen, so the new numbers can move from it.
function repAnimFrom(dir) {
  const sp = document.getElementById('repspent');
  ui.repAnim = { dir, spent: sp ? +sp.dataset.v : 0, cnt: [...document.querySelectorAll('#repcard [data-cnt]')].map(el => +el.dataset.cnt), h: [...document.querySelectorAll('#bars .bar i')].map(i => i.style.height) };
}
function repAnimRun() {
  const A = ui.repAnim; ui.repAnim = null;
  if (!A || ui.tab !== 'reports' || ui.page) return;
  const sp = document.getElementById('repspent'); if (sp) countTo(sp, A.spent, +sp.dataset.v);
  document.querySelectorAll('#repcard [data-cnt]').forEach((el, i) => countTo(el, A.cnt[i] || 0, +el.dataset.cnt));
  if (RM()) return;
  const body = document.getElementById('repbody');
  if (body && A.dir) { body.classList.add(A.dir > 0 ? 'slin-r' : 'slin-l'); setTimeout(() => body.classList.remove('slin-r', 'slin-l'), 400); }
  const bars = [...document.querySelectorAll('#bars .bar i')];
  bars.forEach((el, i) => { el.style.transition = 'none'; el.style.height = A.h[i] || '0%'; });
  if (bars.length) void bars[0].offsetHeight;
  bars.forEach(el => { el.style.transition = ''; el.style.height = el.dataset.h; });
  const ring = document.querySelector('#catcard .donut svg'); if (ring) ring.classList.add('spin');
}
/* ---------- statistics (opened from Reports; nothing here shows until someone taps it) ----------
   Works with a short history: every figure says what it is based on, comparisons use days
   that have entries, and charts show only the weeks or months that exist. */
const daysBetween = (a, b) => Math.round((parse(b) - parse(a)) / 864e5); // b − a, in days
function subTxIds() { const ids = new Set(); for (const s of S.subs) for (const k in (s.paidTx || {})) ids.add(s.paidTx[k]); return ids; }
// Subscription payments are left out of "per day" figures, so a 50 AZN gym fee does not look like a daily habit.
function isSubPay(x, ids) { return ids.has(x.id) || S.subs.some(s => s.name && x.note === s.name && x.cat === s.cat); }
function statsData() {
  const exp = S.tx.filter(x => x.type === 'exp' && x.d <= TD), ids = subTxIds();
  const first = S.tx.filter(x => x.d <= TD).reduce((m, x) => !m || x.d < m ? x.d : m, null);
  if (!first) return null;
  const hist = daysBetween(first, TD) + 1;
  const sumIn = (a, b, f) => sumE(exp.filter(x => x.d >= a && x.d <= b && (!f || f(x))));
  const everyday = x => !isSubPay(x, ids);
  // 1. This month so far against the same days of last month. When the history starts inside
  //    that stretch, both sides are compared per day, using only the days that have entries.
  const mStart = YM + '-01', day = TODAY.getDate();
  const lmStart = new Date(TODAY.getFullYear(), TODAY.getMonth() - 1, 1);
  const lmEnd = iso(new Date(TODAY.getFullYear(), TODAY.getMonth(), 0));
  // When the history starts after those same days, the rest of last month that has entries is used instead.
  let pEnd = iso(addDays(lmStart, Math.min(day, dim(lmStart)) - 1));
  if (first > pEnd && first <= lmEnd) pEnd = lmEnd;
  const pFrom = first > iso(lmStart) ? first : iso(lmStart);
  const cover = first > pEnd ? 'none' : first > iso(lmStart) ? 'partial' : 'full';
  const pDays = cover === 'none' ? 0 : daysBetween(pFrom, pEnd) + 1;
  const spent = sumIn(mStart, TD), pSpent = cover === 'none' ? 0 : sumIn(pFrom, pEnd);
  const perDay = spent / day, pPerDay = pDays ? pSpent / pDays : 0;
  const cats = {}; exp.filter(x => x.d >= mStart).forEach(x => { cats[x.cat] = cats[x.cat] || [0, 0]; cats[x.cat][0] += x.amt; });
  if (pDays) exp.filter(x => x.d >= pFrom && x.d <= pEnd).forEach(x => { cats[x.cat] = cats[x.cat] || [0, 0]; cats[x.cat][1] += x.amt * day / pDays; });
  const moves = Object.entries(cats).map(([c, [a, b]]) => [c, a, b, a - b]).filter(m => Math.abs(m[3]) >= 1).sort((a, b) => Math.abs(b[3]) - Math.abs(a[3])).slice(0, 4);
  const cmp = { cover, pFrom, pEnd, spent, pSpent, day, pDays, perDay, pPerDay, change: pPerDay > 0 ? (perDay - pPerDay) / pPerDay : null, moves,
    lastFull: first <= iso(lmStart) ? sumIn(iso(lmStart), lmEnd) : null };
  // 2. Daily average and forecast: the last 30 days (or all of them, when fewer), without subscriptions,
  //    then that pace for the days left, plus subscriptions not yet paid this month.
  const basis = Math.min(30, hist), bFrom = iso(addDays(TODAY, -(basis - 1)));
  const daily = sumIn(bFrom, TD, everyday) / basis;
  const left = dim(TODAY) - day;
  const subsLeft = S.subs.filter(s => subState(s) !== 'paid').reduce((a, s) => a + subAzn(s), 0);
  const fc = { spent, daily, basis, left, subsLeft, total: spent + daily * left + subsLeft, rough: hist < 14, end: new Date(TODAY.getFullYear(), TODAY.getMonth(), dim(TODAY)) };
  // 3. Trends: weeks (Monday to Sunday) or months, only those that overlap the history.
  const weeks = [], months = [];
  const wk0 = addDays(TODAY, -((TODAY.getDay() + 6) % 7));
  for (let i = 7; i >= 0; i--) {
    const s = iso(addDays(wk0, -7 * i)), e = iso(addDays(wk0, -7 * i + 6));
    if (e < first) continue;
    weeks.push({ s, e, label: shortDate(parse(s)), spent: sumIn(s, e), inc: 0, partial: s < first || e > TD });
  }
  for (let i = 11; i >= 0; i--) {
    const ms = new Date(TODAY.getFullYear(), TODAY.getMonth() - i, 1), s = iso(ms), e = iso(new Date(ms.getFullYear(), ms.getMonth() + 1, 0));
    if (e < first) continue;
    const inc = sumE(S.tx.filter(x => x.type === 'inc' && x.d >= s && x.d <= e));
    months.push({ s, e, label: cap(dn().ms[ms.getMonth()]).replace(/\.$/, ''), name: monthYear(ms), spent: sumIn(s, e), inc, partial: s < first || e > TD });
  }
  // 4. Top spending over the same 30 days.
  const inB = exp.filter(x => x.d >= bFrom);
  const bc = {}; inB.forEach(x => bc[x.cat] = (bc[x.cat] || 0) + x.amt);
  const topCats = Object.entries(bc).sort((a, b) => b[1] - a[1]).slice(0, 5);
  const bigPays = [...inB].sort((a, b) => b.amt - a.amt).slice(0, 5);
  const pl = {}; inB.filter(x => x.note && !x.settle).forEach(x => { const k = mkey(x.note) || x.note.toLowerCase(); pl[k] = pl[k] || { n: x.note, c: 0, a: 0 }; pl[k].c++; pl[k].a += x.amt; });
  const often = Object.values(pl).filter(p => p.c > 1).sort((a, b) => b.c - a.c || b.a - a.a).slice(0, 5);
  // 5. Weekdays: finished days only (not today), up to the last 12 weeks, without subscriptions.
  const wdFrom = first > iso(addDays(TODAY, -84)) ? first : iso(addDays(TODAY, -84)), wdTo = iso(addDays(TODAY, -1));
  const wdDays = wdTo >= wdFrom ? daysBetween(wdFrom, wdTo) + 1 : 0;
  const wd = [1, 2, 3, 4, 5, 6, 0].map(w => ({ w, n: 0, a: 0 }));
  for (let d = parse(wdFrom), i = 0; i < wdDays; i++, d = addDays(d, 1)) wd.find(o => o.w === d.getDay()).n++;
  exp.filter(x => x.d >= wdFrom && x.d <= wdTo && everyday(x)).forEach(x => wd.find(o => o.w === parse(x.d).getDay()).a += x.amt);
  wd.forEach(o => o.avg = o.n ? o.a / o.n : 0);
  // 6. Subscriptions: what they cost each month and each year.
  const subs = S.subs.map(s => ({ s, azn: subAzn(s) })).sort((a, b) => b.azn - a.azn);
  const subMonth = subs.reduce((a, x) => a + x.azn, 0);
  return { first, hist, cmp, fc, weeks, months, bFrom, topCats, bigPays, often, wd, wdDays, wdFrom, subs, subMonth };
}
function statsPage() {
  const z = statsData();
  const head = `<button class="link" data-act="back" style="margin-top:6px">‹ ${t('reports')}</button><h1 class="lt">${t('stats')}</h1>`;
  if (!z) return head + `<section class="card"><p class="empty para">${t('statsEmpty')}</p></section>`;
  const sign = n => n > 0 ? '+' : n < 0 ? '−' : '';
  const pct = r => Math.abs(Math.round(r * 100));
  const { cmp, fc } = z;
  const intro = `<p class="t2 para stint">${t('statsBasis', { n: tn('days', z.hist), d: esc(shortDate(parse(z.first))) })}${z.hist < 60 ? ' ' + t('statsShort') : ''}</p>`;

  // 1. Month vs last month
  const thisName = dateRange(parse(YM + '-01'), TODAY);
  let c1;
  if (cmp.cover === 'none') {
    c1 = `<p class="empty para">${t('cmpNone')}</p>`;
  } else {
    const ch = cmp.change, r = ch === null ? 0 : Math.round(ch * 100);
    const head1 = ch === null ? '' : Math.abs(r) < 3 ? `<span class="pill mute">${t('cmpSameP')}</span>` : `<span class="pill ${r > 0 ? 'warn' : 'pos'}">${svg(r > 0 ? 'arrup' : 'arrdn')}${t(r > 0 ? 'cmpMore' : 'cmpLess', { p: Math.abs(r) })}</span>`;
    const pName = dateRange(parse(cmp.pFrom), parse(cmp.pEnd));
    const mx = Math.max(cmp.perDay, cmp.pPerDay, 0.01);
    c1 = `<div class="sumrow"><div><div class="lab">${t('perDayNow')}</div><div class="rhuge num">${fmt(cmp.perDay)} <small>AZN</small></div></div>${head1}</div>
    <div class="cmpbars stbars"><div><span>${esc(pName)}</span><span class="tr"><i style="width:${cmp.pPerDay / mx * 100}%;background:var(--acct)"></i></span><span class="num">${fmt(cmp.pPerDay)}</span></div>
    <div><span>${esc(thisName)}</span><span class="tr"><i style="width:${cmp.perDay / mx * 100}%;background:var(--accf)"></i></span><span class="num">${fmt(cmp.perDay)}</span></div></div>
    <div class="minifigs"><span>${esc(thisName)} <b class="num">${fmt(cmp.spent)}</b></span><span>${esc(pName)} <b class="num">${fmt(cmp.pSpent)}</b></span>${cmp.lastFull !== null ? `<span>${t('lastMonthAll', { m: esc(monthName(new Date(TODAY.getFullYear(), TODAY.getMonth() - 1, 1))) })} <b class="num">${fmt(cmp.lastFull)}</b></span>` : ''}</div>
    ${cmp.cover === 'partial' ? `<p class="hint">${t('cmpPartial', { d: esc(shortDate(parse(cmp.pFrom))) })}</p>` : `<p class="hint">${t('cmpFull')}</p>`}${cmp.day < 7 ? `<p class="hint">${t('cmpEarly')}</p>` : ''}
    ${cmp.moves.length ? `<div class="lab" style="margin-top:14px">${t('cmpCats')}</div>` + cmp.moves.map(([c, a, b, d]) => `<button class="row lrow" data-act="rcatm" data-v="${esc(c)}"><span class="ic sm" style="background:${catCol(c)}">${svg(catById(c) ? catById(c).ic : 'ph-tag')}</span><span class="grow"><span class="t1" style="display:block">${esc(cn(c))}</span><span class="t2">${fmt(a)} · ${b >= 0.5 ? t('wasAbout', { a: fmt(b) }) : t('cmpNew')}</span></span><span class="num amt ${d > 0 ? 'warnt' : 'pos'}">${sign(d)}${fmt(Math.abs(d))}</span></button>`).join('') : ''}`;
  }

  // 2. Daily average and forecast
  const budgetLine = S.budget > 0 ? (fc.total <= S.budget ? `<span class="pill pos">${t('fcUnder', { a: fmt0(S.budget - fc.total) })}</span>` : `<span class="pill warn">${t('fcOver', { a: fmt0(fc.total - S.budget) })}</span>`) : '';
  const spentW = fc.total > 0 ? fc.spent / Math.max(fc.total, S.budget || 0) * 100 : 0, restW = fc.total > 0 ? (fc.total - fc.spent) / Math.max(fc.total, S.budget || 0) * 100 : 0;
  const c2 = `<div class="figrow2"><div><div class="lab">${t('fcDaily')}</div><div class="rhuge num">${fmt(fc.daily)} <small>AZN</small></div></div>
  <div><div class="lab">${t('fcEnd', { d: esc(shortDate(fc.end)) })}</div><div class="rhuge num">≈ ${fmt0(fc.total)} <small>AZN</small></div></div></div>
  <div class="fcbar" aria-hidden="true"><i style="width:${spentW}%"></i><i class="rest" style="width:${restW}%"></i>${S.budget > 0 ? `<b style="left:${Math.min(100, S.budget / Math.max(fc.total, S.budget) * 100)}%"></b>` : ''}</div>
  <div class="minifigs"><span><span class="key k1"></span>${t('fcSoFar')} <b class="num">${fmt(fc.spent)}</b></span><span><span class="key k2"></span>${t('fcStill')} <b class="num">${fmt(fc.total - fc.spent)}</b></span>${S.budget > 0 ? `<span><span class="key k3"></span>${t('budget')} <b class="num">${fmt0(S.budget)}</b></span>` : ''}</div>
  ${budgetLine ? `<div style="margin:6px 0 2px">${budgetLine}</div>` : ''}
  <p class="hint">${tn('fcBasis', fc.basis)}${fc.subsLeft > 0 ? ' ' + t('fcSubs', { a: fmt(fc.subsLeft) }) : ''}${fc.rough ? ' ' + t('fcRough') : ''}</p>`;

  // 3. Trends
  const tk = ui.stTrend || (z.months.length >= 4 ? 'months' : 'weeks');
  const pts = tk === 'weeks' ? z.weeks : z.months;
  const tmx = Math.max(...pts.map(p => Math.max(p.spent, tk === 'months' ? p.inc : 0)), 1);
  const full = pts.filter(p => !p.partial), avg = full.length ? sumE(full.map(p => ({ amt: p.spent }))) / full.length : null;
  const c3 = `<div class="segc" role="group" aria-label="${t('trT')}">${[['weeks', t('trWeeks')], ['months', t('trMonths')]].map(([v, l]) => `<button data-act="sttrend" data-v="${v}" aria-pressed="${tk === v}">${l}</button>`).join('')}</div>
  <div class="tbars${tk === 'months' ? ' two' : ''}" role="img" aria-label="${esc(pts.map(p => `${p.name || p.label}: ${fmt(p.spent)} AZN`).join(', '))}">${pts.map(p => `<div class="tb${p.partial ? ' part' : ''}"><span class="tv num">${fmt0(p.spent)}</span><div class="tcol"><i class="sp" style="height:${p.spent / tmx * 100}%"></i>${tk === 'months' ? `<i class="in" style="height:${p.inc / tmx * 100}%"></i>` : ''}</div><span class="tl">${esc(p.label)}</span></div>`).join('')}</div>
  <div class="minifigs"><span><span class="key k1"></span>${t('totalSpent')}</span>${tk === 'months' ? `<span><span class="key k4"></span>${t('income')}</span>` : ''}${pts.some(p => p.partial) ? `<span><span class="key k2"></span>${t('trPartial')}</span>` : ''}</div>
  ${avg !== null && full.length >= 2 ? `<p class="t2 para">${t(tk === 'weeks' ? 'trAvgW' : 'trAvgM', { a: fmt0(avg) })}</p>` : ''}
  ${tk === 'months' ? z.months.slice().reverse().map(m => { const sr = m.inc > 0 ? (m.inc - m.spent) / m.inc : null; return `<div class="row"><div class="grow"><div class="t1">${esc(m.name)}${m.partial ? ` <span class="pill mute">${t('trPartialS')}</span>` : ''}</div><div class="t2 num">${t('totalSpent')} ${fmt0(m.spent)} · ${t('income')} ${fmt0(m.inc)}</div></div><div class="amt">${sr === null ? '<span class="t2">—</span>' : `<span class="num" style="font-weight:600;color:var(${sr < 0 ? '--neg' : '--pos'})">${sign(sr)}${pct(sr)}%</span><div class="t2">${t('trSavedS')}</div>`}</div></div>`; }).join('') : ''}
  ${pts.length < (tk === 'weeks' ? 8 : 6) ? `<p class="hint">${t('trGrow')}</p>` : ''}`;

  // 4. Top spending
  const top0 = z.topCats.length ? z.topCats[0][1] : 1, topTotal = z.topCats.reduce((a, c) => a + c[1], 0) || 1;
  const c4 = !z.topCats.length ? `<p class="empty">${t('noSpend')}</p>` : `<div class="lab">${t('categories')}</div>${z.topCats.map(([c, v]) => `<button class="row lrow" data-act="rcatb" data-v="${esc(c)}"><span class="ic sm" style="background:${catCol(c)}">${svg(catById(c) ? catById(c).ic : 'ph-tag')}</span><span class="grow"><span class="t1" style="display:block">${esc(cn(c))}</span><span class="minibar"><i style="width:${v / top0 * 100}%;background:${catCol(c)}"></i></span></span><span class="num amt">${fmt(v)}</span></button>`).join('')}
  <div class="lab" style="margin-top:14px">${t('topPay')}</div>${z.bigPays.map(x => `<button class="row lrow" data-act="edit" data-id="${x.id}"><span class="ic sm" style="background:${catCol(x.cat)}">${svg(catById(x.cat) ? catById(x.cat).ic : 'ph-tag')}</span><span class="grow"><span class="t1" style="display:block">${esc(x.settle ? (x.friend || cn(x.cat)) : (x.note || cn(x.cat)))}</span><span class="t2">${esc(short(x.d))} · ${esc(cn(x.cat))}</span></span><span class="num amt">${fmt(x.amt)}</span></button>`).join('')}
  ${z.often.length ? `<div class="lab" style="margin-top:14px">${t('topOften')}</div>${z.often.map((p, i) => `<div class="row place"><span class="rk${i === 0 ? ' r1' : ''}">${i + 1}</span><div class="grow"><div class="t1">${esc(p.n)}</div><div class="t2">${tn('visits', p.c)} · ${t('avgEach', { a: fmt(p.a / p.c) })}</div></div><div class="num amt">${fmt(p.a)}</div></div>`).join('')}` : ''}`;

  // 5. Weekdays
  let c5;
  if (z.wdDays < 14) c5 = `<p class="empty para">${t('wdNeed')}</p>`;
  else {
    const wmx = Math.max(...z.wd.map(o => o.avg), 1), best = z.wd.reduce((a, o) => o.avg > a.avg ? o : a, z.wd[0]);
    c5 = `<p class="t1 para" style="margin:4px 0 8px">${t('wdTop', { w: esc(cap(dn().w[best.w])), a: fmt(best.avg) })}</p>
    <div class="wdays">${z.wd.map(o => `<div class="wd${o === best ? ' on' : ''}"><span class="wv num">${fmt0(o.avg)}</span><div class="wcol"><i style="height:${o.avg / wmx * 100}%"></i></div><span class="wl">${esc(cap(dn().ws[o.w]).replace(/\.$/, ''))}</span></div>`).join('')}</div>
    <p class="hint">${t('wdBasis', { d: esc(shortDate(parse(z.wdFrom))) })}${z.wdDays < 28 ? ' ' + t('wdFew') : ''}</p>`;
  }

  // 6. Subscriptions
  const c6 = !z.subs.length ? `<p class="empty">${t('subNone')}</p>` : `<div class="figrow2"><div><div class="lab">${t('subMonth')}</div><div class="rhuge num">${fmt(z.subMonth)} <small>AZN</small></div></div><div><div class="lab">${t('subYear')}</div><div class="rhuge num">${fmt0(z.subMonth * 12)} <small>AZN</small></div></div></div>
  ${z.subs.map(({ s, azn }) => `<div class="row"><span class="ic sm" style="background:${catCol(s.cat)}">${svg(catById(s.cat) ? catById(s.cat).ic : 'ph-tag')}</span><div class="grow"><div class="t1">${esc(s.name)}</div><div class="t2">${t('subYearEach', { a: fmt0(azn * 12) })}</div></div><div class="amt"><span class="num">${fmt(azn)}</span><div class="t2">${Math.round(azn / z.subMonth * 100)}%</div></div></div>`).join('')}
  ${z.subs.some(x => x.s.cur !== 'AZN') ? `<p class="hint">${t('subRates')}</p>` : ''}`;

  const sec = (id, ic, title, sub, body) => `<div class="sh sth" id="st-${id}"><span class="sico">${svg(ic)}</span><div class="grow"><h2>${title}</h2>${sub ? `<div class="t2">${sub}</div>` : ''}</div></div><section class="card pad">${body}</section>`;
  return head + intro +
    sec('cmp', 'arrup', t('cmpT'), esc(thisName), c1) +
    sec('fc', 'cal', t('fcT'), esc(monthYear(TODAY)), c2) +
    sec('tr', 'chart', t('trT'), '', c3) +
    sec('top', 'trophy', t('topT'), esc(dateRange(parse(z.bFrom), TODAY)), c4) +
    sec('wd', 'cal', t('wdT'), '', c5) +
    sec('sub', 'rep', t('subs'), '', c6);
}
function subsScr() {
  const g = { overdue: [], upcoming: [], paid: [] }; S.subs.forEach(s => g[subState(s)].push(s));
  g.upcoming.sort((a, b) => a.day - b.day);
  const tot = S.subs.reduce((a, s) => a + subAzn(s), 0);
  const sec = (k, l, cls) => l.length ? `<div class="dayh${cls ? ' ' + cls : ''}"><span>${t(k)}</span></div><section class="card">${l.map(subRow).join('')}</section>` : '';
  return `<h1 class="lt" style="margin-top:12px">${t('subs')}</h1>
  ${S.subs.length ? `<section class="card pad"><div class="rbig num">${t('perMonth', { a: fmt(tot) })}</div><div class="t2 para lockl">${svg('lock', 'ico')}<span>${t('subsNote')}</span></div></section>` : `<p class="t2 para">${t('subsNote')}</p><section class="card"><p class="empty">${t('noSubs')}</p></section>`}
  ${sec('overdue', g.overdue, 'negh')}${sec('upcoming', g.upcoming)}
  ${g.paid.length ? `<details class="fold"><summary class="dayh"><span>${t('paidMonth')} · ${g.paid.length}</span>${svg('chev', 'chev')}</summary><section class="card">${g.paid.map(subRow).join('')}</section></details>` : ''}
  <button class="btn sec wide" data-act="newsub" style="margin-top:14px">+ ${t('addSub')}</button>`;
}
function planScr() {
  const spentM = c => sumE(S.tx.filter(x => x.type === 'exp' && x.d.startsWith(YM) && (!c || x.cat === c)));
  const sp = spentM(), dl = dim(TODAY) - TODAY.getDate() + 1;
  // Limits: burgundy while healthy, amber from 80%, red when over.
  const lim = (l, i) => {
    const s = spentM(l.cat), r = s / l.amt, cls = r >= 1 ? 'over' : r >= .8 ? 'warn' : '';
    const tag = r >= 1 ? `<span class="pill neg">${t('over', { a: fmt(s - l.amt) })}</span>` : r >= .8 ? `<span class="pill warn">${svg('alert')}${t('near')}</span>` : '';
    return `<div class="row lim">${catIc(l.cat)}<div class="grow"><div class="hrow"><span class="t1">${esc(cn(l.cat))}</span>${tag}</div><div class="meter ${cls}" aria-hidden="true"><i style="width:${Math.min(100, r * 100)}%"></i></div><div class="hrow t2"><span class="num">${t('spentOf', { s: fmt(s), l: fmt0(l.amt) })}</span><span><span class="num">${Math.round(r * 100)}%</span><button class="link mini" data-act="rmlimit" data-v="${i}">${t('remove')}</button></span></div></div></div>`;
  };
  // Savings goals are always gold. A reached goal offers "Use or archive" instead of "Put money aside".
  const goal = (g, i) => {
    const pc = g.target ? g.saved / g.target * 100 : 0, done = pc >= 100;
    return `<div class="row goal"><div class="grow"><div class="hrow"><span class="t1">${esc(g.name)}</span><span>${done ? `<span class="pill gold">${svg('check')}${t('reached')}</span>` : `<span class="num t2">${Math.round(pc)}%</span>`}<button class="link" data-act="rmgoal" data-v="${i}" aria-label="${t('remove')}: ${esc(g.name)}">${t('remove')}</button></span></div><div class="meter gold thick" aria-hidden="true"><i style="width:${Math.max(0, Math.min(100, pc))}%"></i></div>
    <div class="hrow"><span class="t2 num">${t('spentOf', { s: fmt0(g.saved), l: fmt0(g.target) })}</span>${done ? `<button class="btn sec sm" data-act="sheet" data-v="goaldone" data-i="${i}">${t('useArchive')}</button>` : `<button class="btn gold sm" data-act="sheet" data-v="goaladd" data-i="${i}">+ ${t('addMoney')}</button>`}</div>
    </div></div>`;
  };
  const goals = S.goals.map((g, i) => [g, i]), active = goals.filter(([g]) => !g.archived), old = goals.filter(([g]) => g.archived);
  return `<h1 class="lt" style="margin-top:12px">${t('plan')}</h1><p class="t2 para" style="margin:-8px 0 12px">${t('planIntro')}</p>
  <section class="card pad"><div class="hrow"><span class="lab">${t('budget')}</span>${S.budget ? `<span><button class="link" data-act="sheet" data-v="budget">${t('edit').split(' ')[0]}</button><button class="link" data-act="rmbudget">${t('remove')}</button></span>` : ''}</div>
  ${S.budget ? `<div class="rbig num">${fmt(S.budget)} <small>AZN</small></div><div class="meter thick ${sp >= S.budget ? 'over' : sp / S.budget >= .8 ? 'warn' : ''}" aria-hidden="true"><i style="width:${Math.min(100, sp / S.budget * 100)}%"></i></div><div class="t2 num">${sp > S.budget ? t('overBy', { a: fmt(sp - S.budget) }) : t('leftDays', { a: fmt(S.budget - sp), d: dl })}</div><p class="hint">${t('budgetHint')}</p>` : `<p class="t2 para">${t('budgetHint')}</p><button class="btn sec" data-act="sheet" data-v="budget">+ ${t('setBudget')}</button>`}</section>
  <div class="sh"><h2>${t('limits')}</h2><button class="link" data-act="sheet" data-v="limit">+ ${t('addLimit')}</button></div>
  ${S.limits.length ? `<section class="card">${S.limits.map(lim).join('')}</section>` : ''}<p class="hint iconl">${svg('bell', 'ico')}<span>${t('limitHint')}</span></p>
  <div class="sh"><h2>${t('goals')}</h2><button class="link" data-act="sheet" data-v="goal">+ ${t('addGoal')}</button></div>
  ${active.length ? `<section class="card">${active.map(([g, i]) => goal(g, i)).join('')}</section>` : ''}
  ${old.length ? `<details class="fold"><summary class="dayh"><span>${t('archived')} · ${old.length}</span>${svg('chev', 'chev')}</summary><section class="card">${old.map(([g, i]) => `<div class="row"><div class="grow"><div class="t1">${esc(g.name)}</div><div class="t2 num">${fmt0(g.saved)} / ${fmt0(g.target)} AZN</div></div><button class="link" data-act="rmgoal" data-v="${i}">${t('remove')}</button></div>`).join('')}</section></details>` : ''}`;
}
const sw = (k, on, label) => `<button class="sw" role="switch" aria-checked="${!!on}" aria-label="${esc(label)}" data-act="sw" data-v="${k}"></button>`;
let installEvt = null;
window.addEventListener('beforeinstallprompt', e => { e.preventDefault(); installEvt = e; if (ui.tab === 'settings') render(); });
const standalone = () => window.matchMedia('(display-mode: standalone)').matches || navigator.standalone === true;
function setScr() {
  const tr = (k, on, l, h) => `<div class="togrow"><div class="grow"><div class="t1 para">${l}</div>${h ? `<div class="t2 para">${h}</div>` : ''}</div>${sw(k, on, l)}</div>`;
  // Grouped rows with a coloured icon tile, like the iPhone app's Settings.
  const gi = (act, v, col, ic, l, sub) => `<button class="row" data-act="${act}"${v ? ` data-v="${v}"` : ''}><span class="ic" style="background:${col}">${svg(ic)}</span><div class="grow"><div class="t1">${l}</div>${sub ? `<div class="t2">${esc(sub)}</div>` : ''}</div>${svg('chev', 'chev')}</button>`;
  const seg = (act, items, cur, label) => `<div class="segc" role="group" aria-label="${esc(label)}" style="margin:6px 0 4px">${items.map(([v, l, lang, al]) => `<button data-act="${act}" data-v="${v}" aria-pressed="${cur === v}"${lang ? ` lang="${lang}"` : ''}${al ? ` aria-label="${al}"` : ''}>${l}</button>`).join('')}</div>`;
  const grp = l => `<div class="dayh"><span>${l}</span></div>`;
  return `<h1 class="lt" style="margin-top:12px">${t('settings')}</h1>
  <section class="card pad apcard"><div class="aprow"><span class="ic aptile">${svg('layers')}</span><div class="grow"><div class="t1 para">${t('apT')}</div><div class="t2 para">${t('apWeb')}</div></div></div></section>
  ${Sync ? Sync.section() : ''}
  ${grp(t('data'))}<section class="card">${gi('sheet', 'import', '#2F8A4E', 'up', t('import'), 'Spendee · CSV')}${gi('sheet', 'export', '#1F6FB2', 't_rep', t('export'), t('exportSub'))}${gi('backup', '', '#8A6A3A', 'dl', t('backup'), t('lastBackup', { d: S.lastBackup ? short(S.lastBackup) : t('never') }))}${gi('askrestore', '', '#7A7274', 'rep', t('restore'))}</section>
  <p class="hint para" style="margin:-6px 6px 0">${t(Sync && Sync.signedIn() ? 'dataHintSync' : 'dataHint')}</p>
  ${grp(t('display'))}<section class="card pad"><div class="hrow"><span class="t1">${t('language')}</span><div style="width:160px">${seg('lang', [['az', 'AZ', 'az', 'Azərbaycan'], ['en', 'EN', 'en', 'English'], ['ru', 'RU', 'ru', 'Русский']], S.lang, t('language'))}</div></div>
  <div class="t1" style="margin-top:8px">${t('appearance')}</div>${seg('theme', [['auto', t('auto')], ['light', t('light')], ['dark', t('dark')]], S.theme, t('appearance'))}
  ${tr('large', S.large, t('large'), t('largeHint'))}</section>
  ${grp(t('moreS'))}<section class="card">${gi('sheet', 'wallets', '#7E1E2B', 'wallets', t('walletsCats'), S.wallets.filter(w => !w.hidden).map(w => wn(w.id)).join(', '))}${gi('rules', '', '#2F6FD0', 'bag', t('shopRules'), t('shopRulesSub'))}${gi('sheet', 'rates', '#4F5BD5', 'globe', t('rates'), Object.entries(S.rates).slice(0, 2).map(([c, r]) => `${c} ${nf(r, 2)}`).join(' · '))}</section>
  ${standalone() ? '' : `<section class="card pad" style="margin-top:14px"><h2 class="h" style="margin-top:0">${t('install')}</h2><p class="t2 para" style="margin:0">${t('installHint')}</p>${installEvt ? `<button class="btn" style="margin-top:10px" data-act="install">${t('installBtn')}</button>` : ''}</section>`}
  <button class="btn danger wide" data-act="askerase" style="margin-top:6px">${t('erase')}</button>
  <p class="hint" style="text-align:center">Qəpik-quruş · web</p>`;
}
/* ---------- first run ---------- */
function onboarding() {
  const o = ui.onb || (ui.onb = { cards: [{ name: 'Kapital Bank', bal: '' }, { name: 'ABB', bal: '' }], cash: '' });
  return `<div class="onb"><img class="logo" src="icons/icon-192.png" alt=""><h1 class="lt">${t('welcome')}</h1><p class="para">${t('onbIntro')}</p>
  <div class="segc" role="group" aria-label="${t('language')}">${[['az', 'Azərbaycan'], ['en', 'English'], ['ru', 'Русский']].map(([v, l]) => `<button data-act="lang" data-v="${v}" aria-pressed="${S.lang === v}" lang="${v}">${l}</button>`).join('')}</div>
  <h2 class="h" style="margin-top:20px">${t('onbWallets')}</h2><p class="t2 para" style="margin:0 0 8px">${t('onbWalletsHint')}</p>
  <section class="card pad">${o.cards.map((c, i) => `<div class="two"><input class="in" data-ob="name" data-i="${i}" value="${esc(c.name)}" placeholder="${t('cardName')}" aria-label="${t('cardName')} ${i + 1}"><input class="in num" data-ob="bal" data-i="${i}" value="${esc(c.bal)}" inputmode="decimal" placeholder="${t('balToday')}" aria-label="${t('balToday')}"></div>`).join('')}
  <button class="link" data-act="onbcard">+ ${t('addCard')}</button>
  <div class="two"><div class="t1" style="padding-left:4px">${t('cash')}</div><input class="in num" data-ob="cash" value="${esc(o.cash)}" inputmode="decimal" placeholder="${t('balToday')}" aria-label="${t('cash')}, ${t('balToday')}"></div></section>
  <button class="btn wide" data-act="onbstart">${t('start')}</button>
  <div class="btns" style="justify-content:center;margin-top:12px"><button class="link" data-act="sample">${t('trySample')}</button><button class="link" data-act="restore">${t('restore')}</button>${Sync ? Sync.onboardingButton() : ''}</div></div>`;
}
function finishOnboarding() {
  const o = ui.onb; S.wallets = [];
  o.cards.filter(c => c.name.trim()).forEach((c, i) => S.wallets.push({ id: 'w' + Date.now().toString(36) + i, name: c.name.trim(), kind: 'card', open: r2(num(c.bal)), hidden: false }));
  S.wallets.push({ id: 'cash', name: '', kind: 'cash', open: r2(num(o.cash)), hidden: false });
  S.onboarded = true; S.sample = false; ui.onb = null; ui.tab = 'home';
}

/* ---------- sample data, dated around today ---------- */
function sampleState() {
  let seed = 20261217; const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647; const pick = a => a[Math.floor(rnd() * a.length)];
  const st = blank(S.lang); st.onboarded = true; st.sample = true;
  st.wallets = [{ id: 'k', name: 'Kapital Bank', kind: 'card', open: 0, hidden: false }, { id: 'a', name: 'ABB', kind: 'card', open: 0, hidden: false }, { id: 'c', name: '', kind: 'cash', open: 0, hidden: false }];
  const T = []; let id = 1;
  const A = (d, o) => { if (d > TD) return; T.push({ id: id++, d, t: o.t || pad(8 + Math.floor(rnd() * 13)) + ':' + pad(Math.floor(rnd() * 60)), src: 'ap', cur: 'AZN', note: '', ...o }); };
  const start = new Date(TODAY.getFullYear(), TODAY.getMonth() - 1, 1);
  for (let d = new Date(start); d <= TODAY; d = addDays(d, 1)) {
    const s = iso(d), wd = d.getDay();
    if (rnd() < .55) A(s, { type: 'exp', cat: 'groceries', amt: r2(5 + rnd() * 30), w: pick(['k', 'k', 'a', 'c']), note: pick(['Bravo', 'Bravo', 'Araz Market', 'Bazarstore']) });
    if (wd > 0 && wd < 6 && rnd() < .45) A(s, { type: 'exp', cat: 'transport', amt: pick([2, 4, 6, 10]), w: 'c', note: 'BakuCard', src: 'man' });
    if (rnd() < .45) { const m = pick([['Wolt', 12, 24, 'k'], ['Coffee Moffie', 4, 6, 'k'], ['Mado', 22, 35, 'a'], ['Wolt', 12, 24, 'k']]); A(s, { type: 'exp', cat: 'restaurant', amt: r2(m[1] + rnd() * m[2]), w: m[3], note: m[0] }); }
    if (rnd() < .11) A(s, { type: 'exp', cat: 'car', amt: r2(25 + rnd() * 20), w: 'a', note: 'Azpetrol' });
    if (rnd() < .08) A(s, { type: 'exp', cat: 'shopping', amt: r2(20 + rnd() * 70), w: 'k', note: pick(['Trendyol', 'Kontakt Home', 'LC Waikiki']) });
    if (rnd() < .05) A(s, { type: 'exp', cat: 'fun', amt: r2(10 + rnd() * 10), w: 'k', note: 'Park Cinema' });
  }
  const M = 'man';
  const subs = [{ id: 1, name: 'Netflix', price: 9.99, cur: 'USD', day: 14, w: 'a', cat: 'fun', paid: {} }, { id: 2, name: 'Claude', price: 20, cur: 'USD', day: 18, w: 'k', cat: 'subs', paid: {} }, { id: 3, name: 'Azercell', price: 15, cur: 'AZN', day: 22, w: 'k', cat: 'bills', paid: {} }, { id: 4, name: 'Fit Club', price: 50, cur: 'AZN', day: 1, w: 'c', cat: 'health', paid: {} }];
  for (let m = 0; m < 2; m++) {
    const base = new Date(TODAY.getFullYear(), TODAY.getMonth() - 1 + m, 1), ym = iso(base).slice(0, 7), on = dd => ym + '-' + pad(dd);
    A(on(1), { type: 'inc', cat: 'salary', amt: 1500, w: 'k', src: M, t: '10:05' });
    A(on(5), { type: 'tr', amt: 200, w: 'a', to: 'c', note: 'ATM', src: M, t: '18:10' }); A(on(5), { type: 'exp', cat: 'fees', amt: 1, w: 'a', src: M, t: '18:10' });
    A(on(10), { type: 'exp', cat: 'bills', amt: r2(25 + rnd() * 8), w: 'k', note: 'Azərişıq', src: M }); A(on(10), { type: 'exp', cat: 'bills', amt: r2(18 + rnd() * 8), w: 'k', note: 'Azəriqaz', src: M });
    A(on(13), { type: 'exp', cat: 'restaurant', amt: 30, w: 'a', settle: true, friend: 'Rashad', src: M, t: '22:40' });
    if (m === 0) A(on(27), { type: 'inc', cat: 'refunds', amt: 18, w: 'k', note: 'Trendyol', src: M });
    for (const s of subs) {
      const dd = on(Math.min(s.day, dim(base)));
      if (m === 1 && s.id !== 4) continue; // this month: only Fit Club is paid, so the others show as due
      if (dd > TD) continue;
      A(dd, { type: 'exp', cat: s.cat, amt: subAznOf(s), cur: s.cur, orig: s.cur === 'AZN' ? undefined : s.price, w: s.w, note: s.name, src: M });
      s.paid[ym] = dd;
    }
  }
  st.tx = T; st.subs = subs; st.nextId = id + 10;
  const net = (() => { const n = { k: 0, a: 0, c: 0 }; for (const x of T) { if (x.type === 'inc') n[x.w] += x.amt; else if (x.type === 'exp') n[x.w] -= x.amt; else { n[x.w] -= x.amt; n[x.to] += x.amt; } } return n; })();
  const target = { k: 820, a: 420.5, c: 85 };
  for (const w of st.wallets) w.open = r2(target[w.id] - net[w.id]);
  st.goals = [{ id: 1, name: 'MacBook', target: 2500, saved: 600 }];
  return st;
  function subAznOf(s) { return s.cur === 'AZN' ? s.price : r2(s.price * RATES0[s.cur]); }
}

/* ---------- sheets ---------- */
const chips = (act, items, cur, label) => `<div class="chips" role="group" aria-label="${esc(label || '')}">${items.map(([v, l, col]) => `<button class="chip" data-act="${act}" data-v="${esc(v)}" aria-pressed="${String(cur) === String(v)}">${col ? `<span class="dot" style="background:${col}"></span>` : ''}${esc(l)}</button>`).join('')}</div>`;
const wChips = (act, cur, label) => chips(act, S.wallets.filter(w => !w.hidden || w.id === cur).map(w => [w.id, wn(w.id)]), cur, label);
const curChips = (cur) => chips('scur', currencies().map(c => [c, c]), cur, t('currency'));
const head = title => `<div class="grab"></div><div class="shd"><h3 id="sh-t">${title}</h3><button class="link" data-act="close">${t('cancel')}</button></div>`;
function catChips(q, type) {
  const list = visCats(type === 'inc'); const u = usage(type);
  const top = list.slice().sort((a, b) => (u[b.id] || 0) - (u[a.id] || 0)).slice(0, 6);
  if (q.cat && !top.find(c => c.id === q.cat) && catById(q.cat)) top.push(catById(q.cat));
  const show = q.more ? list : top;
  // When the category came from the place name, say so above the chips; that chip gets a gold outline.
  let html = (q.autoCat && q.cat && q.note.trim() ? `<p class="guess">${svg('spark', 'ico')}<span>${t(q.aiCat ? 'aiGuessed' : 'guessed', { m: esc(q.note.trim()) })}</span></p>` : '') + chips('scat', show.map(c => [c.id, cn(c.id), c.col]), q.cat, t('category'));
  if (q.autoCat && q.cat) html = html.replace(`class="chip" data-act="scat" data-v="${esc(q.cat)}"`, `class="chip auto" data-act="scat" data-v="${esc(q.cat)}"`);
  return html + (list.length > top.length || q.more ? `<button class="link" data-act="more">${q.more ? t('less') : t('more') + ' (' + list.length + ')'}</button>` : '');
}
function dateField(q) {
  const yd = iso(addDays(TODAY, -1)), mode = q.d === TD ? 0 : q.d === yd ? 1 : 2;
  return `<div class="field"><span class="lab">${t('date')}</span>${chips('sday', [[TD, t('today')], [yd, t('yesterday')]], q.d, t('date'))}
  <div class="two" style="grid-template-columns:minmax(0,1fr) minmax(0,1fr)"><input class="in" type="date" data-in="d" value="${q.d}" max="${TD}" aria-label="${t('otherDate')}" style="${mode === 2 ? 'border-color:var(--acc)' : ''}"><input class="in" type="time" data-in="t" value="${esc(q.t || '')}" aria-label="${t('time')}"></div></div>`;
}
// The amount as typed, with the decimal sign of the app's language: "12,50" in AZ and RU, "12.50" in EN.
const decSep = () => { try { return new Intl.NumberFormat(loc()).formatToParts(1.5).find(x => x.type === 'decimal').value; } catch (e) { return S.lang === 'en' ? '.' : ','; } };
const typedAmt = s => { if (!s) return '0'; const [i, f] = s.split('.'); const w = nf(+i || 0, 0); return f === undefined ? w : w + decSep() + f; };
function sheetAdd(q) {
  const n = q.amt || '', val = num(n), cur = q.type === 'exp' ? q.cur : 'AZN';
  const ty = `<div class="segc" role="group" aria-label="${t('type')}" style="margin:4px 0 0">${[['exp', t('expense')], ['inc', t('income')], ['tr', t('transfer')]].map(([v, l]) => `<button data-act="stype" data-v="${v}" aria-pressed="${q.type === v}">${l}</button>`).join('')}</div>`;
  // AZN, USD and EUR are always there; other currencies with a saved rate sit behind "…".
  const cl = currencies(), main = cl.filter((c, i) => i < 3 || q.moreCur || c === q.cur);
  const curs = q.type === 'exp' ? `<div class="curs" role="group" aria-label="${t('currency')}">${main.map(c => `<button data-act="scur" data-v="${c}" aria-pressed="${q.cur === c}">${c}</button>`).join('')}${main.length < cl.length ? `<button data-act="morecur" aria-label="${t('more')}">…</button>` : ''}</div>` : '';
  let body = '';
  if (q.type === 'tr') {
    body = `<div class="field"><span class="lab">${t('from')}</span>${wChips('sw1', q.w, t('from'))}</div><div class="field"><span class="lab">${t('to')}</span>${wChips('sto', q.to, t('to'))}</div>${q.w === q.to ? `<p class="negt hint">${t('sameWallet')}</p>` : ''}
    <div class="field"><label class="lab" for="f-fee">${t('fee')}</label><input class="in" id="f-fee" inputmode="decimal" data-in="fee" value="${esc(q.fee)}" placeholder="0.00"><p class="hint">${t('feeHint')}</p></div>`;
  } else {
    // Paid in another currency: the AZN the bank took starts as an estimate (≈) until the person types the real figure.
    const fx = q.type === 'exp' && q.cur !== 'AZN';
    const aznLine = fx ? `<div class="field"><label class="lab" for="f-azn">${t('aznCharged')}</label><div class="aznrow"><input class="in num" id="f-azn" inputmode="decimal" data-in="azn" value="${esc(q.azn)}" placeholder="≈ ${val ? fmt(conv(val, q.cur)) : '0' + decSep() + '00'}">${q.azn ? '' : `<span class="pill warn">${t('estimate')}</span>`}</div></div>` : '';
    body = `${aznLine}<div class="field"><label class="lab" for="f-note">${t('note')}</label><input class="in" id="f-note" data-in="note" value="${esc(q.note)}" autocomplete="off"></div>
    <div class="field"><span class="lab">${t('category')}</span><div id="catwrap">${catChips(q, q.type)}</div></div><div class="field"><span class="lab">${t('wallet')}</span>${wChips('sw1', q.w, t('wallet'))}</div>
    ${q.type === 'exp' ? `<div class="togrow"><div class="grow"><div class="t1 para">${t('settle')}</div><div class="t2 para">${t('settleHint')}</div></div>${sw('settle', q.settle, t('settle'))}</div>${q.settle ? `<div class="field"><label class="lab" for="f-fr">${t('friend')}</label><input class="in" id="f-fr" data-in="friend" value="${esc(q.friend)}"></div>` : ''}
    <div class="togrow"><div class="grow"><div class="t1 para">${t('spToggle')}</div><div class="t2 para">${t('spToggleH')}</div></div>${sw('split', q.split, t('spToggle'))}</div>${q.split ? spEditor(q, false) : ''}` : ''}`;
  }
  const ok = val > 0 && !(q.type === 'tr' && q.w === q.to) && !(q.type === 'exp' && q.split && !spRowsOk(q.sp, spTotal(q)));
  return head(t('add')) + ty + `<div class="amtwrap"><div class="amtbox num ${val ? '' : 'empty'}" aria-live="polite">${typedAmt(n)} <small>${cur}</small></div>${curs}</div>
  ${body}${dateField(q)}
  <div class="kpfoot"><button class="btn wide num" data-act="saveadd" ${ok ? '' : 'disabled'}>${val > 0 ? t('saveAmt', { a: fmt(val) + ' ' + cur }) : t('save')}</button>
  <div class="kp" role="group" aria-label="${t('amount')}">${['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', 'del'].map(k => `<button data-act="key" data-v="${k}"${k === 'del' ? ' data-lp="clear"' : ''} aria-label="${k === 'del' ? '⌫' : k === '.' ? decSep() : k}">${k === 'del' ? '⌫' : k === '.' ? decSep() : k}</button>`).join('')}</div></div>`;
}
function sheetEdit(q) {
  const x = S.tx.find(y => y.id === q.id); if (!x) return '';
  const fx = x.cur && x.cur !== 'AZN' && x.orig;
  const body = x.type === 'tr'
    ? `<div class="field"><span class="lab">${t('from')}</span>${wChips('sw1', q.w, t('from'))}</div><div class="field"><span class="lab">${t('to')}</span>${wChips('sto', q.to, t('to'))}</div>${q.w === q.to ? `<p class="negt hint">${t('sameWallet')}</p>` : ''}`
    : `${x.settle || q.split ? '' : `<div class="field"><span class="lab">${t('type')}</span>${chips('etype', [['exp', t('expense')], ['inc', t('income')]], q.type, t('type'))}</div>`}
      <div class="field"><label class="lab" for="f-note">${t('place')}</label><input class="in" id="f-note" data-in="note" value="${esc(q.note)}" autocomplete="off"></div>
      <div class="field"><label class="lab" for="f-memo">${t('memo')}</label><input class="in" id="f-memo" data-in="memo" value="${esc(q.memo)}" autocomplete="off"></div>
      <div class="field"><label class="lab" for="f-tags">${t('tags')}</label><input class="in" id="f-tags" data-in="tags" value="${esc(q.tags)}" placeholder="${t('tagsHint')}" autocomplete="off"></div>
      <div class="field"><span class="lab">${t('category')}</span>${chips('scat', S.cats.filter(c => c.inc === (q.type === 'inc') && (!c.hidden || c.id === q.cat)).map(c => [c.id, cn(c.id), c.col]), q.cat, t('category'))}</div>
      <div class="field"><span class="lab">${t('wallet')}</span>${wChips('sw1', q.w, t('wallet'))}</div>
      ${x.settle ? `<div class="field"><label class="lab" for="f-fr">${t('friend')}</label><input class="in" id="f-fr" data-in="friend" value="${esc(q.friend)}"></div>` : ''}
      ${!x.settle && q.type === 'exp' ? `<div class="togrow"><div class="grow"><div class="t1 para">${t('spToggle')}</div><div class="t2 para">${t('spToggleH')}</div></div>${x.split && x.split.f.some(f => f.s !== 'o') ? '' : sw('split', q.split, t('spToggle'))}</div>${q.split ? spEditor(q, true) : ''}` : ''}`;
  const spBad = x.type === 'exp' && q.type === 'exp' && q.split && !spRowsOk(q.sp, num(q.amt));
  return head(t('edit')) + `<p class="t2 para">${x.type === 'exp' ? t('expense') : x.type === 'inc' ? t('income') : t('transfer')} · ${x.src === 'ap' ? t('src_ap') : x.src === 'sp' ? t('src_sp') : t('manual')}${fx ? ` · ${fmt(x.orig)} ${x.cur}` : ''}</p>
  <div class="field"><label class="lab" for="f-amt">${q.split && q.type === 'exp' ? t('spTotal') : t('amount') + ', AZN'}</label><input class="in num" id="f-amt" inputmode="decimal" data-in="amt" value="${esc(q.amt)}">${x.est ? `<p class="hint"><span class="pill warn">${svg('alert')}${t('checkAZN')}</span> ${t('aznCharged')}</p>` : ''}</div>${body}${dateField(q)}
  <button class="btn wide" data-act="saveedit" ${(x.type === 'tr' && q.w === q.to) || spBad ? 'disabled' : ''}>${t('save')}</button><div style="height:10px"></div><button class="btn danger wide" data-act="deltx">${t('del')}</button>`;
}
function sheetOwed() {
  const L = owedList(), tot = r2(L.reduce((a, o) => a + o.f.a, 0));
  return head(t('owedT')) + `<div class="card pad" style="margin-bottom:12px"><div class="lab">${t('owedTot')}</div><div class="amtbox num" style="text-align:left">${fmt(tot)} <small>AZN</small></div><p class="hint">${t('owedH')}</p></div>
  ${L.length ? `<section class="card">${L.map(o => `<div class="row sr" style="flex-direction:column;align-items:stretch;gap:8px"><div style="display:flex;gap:12px;align-items:baseline"><div class="grow"><div class="t1">${esc(frName(o.f, o.i))}</div><div class="t2">${esc(o.x.note || cn(o.x.cat))} · ${esc(dayLabel(o.x.d))}</div></div><b class="num">${fmt(o.f.a)}</b></div><div style="display:flex;gap:8px;flex-wrap:wrap"><button class="btn sm" data-act="pbopen" data-id="${o.x.id}" data-i="${o.i}">${t('spGot')}</button><button class="btn sm sec" data-act="forgive" data-id="${o.x.id}" data-i="${o.i}">${t('spForgive')}</button></div></div>`).join('')}</section>` : `<section class="card"><p class="empty para">${t('owedNone')}</p></section>`}`;
}
function sheetPayback(q) {
  const x = S.tx.find(y => y.id === q.id); if (!x || !x.split) return ''; const f = x.split.f[q.i];
  return head(esc(t('paybackTr', { n: frName(f, q.i) }))) + `<p class="t2 para"><span class="num">${fmt(f.a)} AZN</span> · ${esc(x.note || cn(x.cat))}</p>
  <div class="field"><span class="lab">${t('spInto')}</span>${wChips('sw1', q.w, t('spInto'))}</div><p class="hint">${t('owedH')}</p>
  <div style="height:10px"></div><button class="btn wide" data-act="dopb">${t('spGot')}</button>`;
}
function sheetPay(q) {
  const s = S.subs.find(y => y.id === q.id);
  return head(esc(s.name) + ': ' + t('markPaid')) + `<p class="t2 para">${subWhen(s)} · <span class="num">${fmt(s.price)} ${s.cur}</span></p>
  <div class="field"><span class="lab">${t('payFrom')}</span>${wChips('sw1', q.w, t('payFrom'))}</div>
  ${s.cur !== 'AZN' && !q.x ? `<div class="field"><label class="lab" for="f-azn">${t('aznCharged')}</label><input class="in num" id="f-azn" inputmode="decimal" data-in="azn" value="${esc(q.azn)}"></div>` : ''}
  ${q.x ? (() => { const x = S.tx.find(y => y.id === q.x); return x ? `<p class="hint para">${esc(t('useExisting', { n: x.note || s.name, a: fmt(x.amt) + ' AZN' }))}</p>` : ''; })() : payDateField(q, s)}
  <button class="btn wide" data-act="savepay">${t('markPaid')}</button>`;
}
function sheetSub(q) {
  return head(q.id ? t('editSub') : t('addSub')) + `<div class="field"><label class="lab" for="f-n">${t('name')}</label><input class="in" id="f-n" data-in="name" value="${esc(q.name)}" placeholder="Spotify"></div>
  <div class="field"><label class="lab" for="f-p">${t('price')}</label><input class="in" id="f-p" inputmode="decimal" data-in="price" value="${esc(q.price)}" placeholder="0.00"></div>
  <div class="field"><span class="lab">${t('currency')}</span>${curChips(q.cur)}</div>
  <div class="field"><label class="lab" for="f-d">${t('billDay')}</label><select class="in" id="f-d" data-in="day">${Array.from({ length: 31 }, (_, i) => `<option ${+q.day === i + 1 ? 'selected' : ''}>${i + 1}</option>`).join('')}</select></div>
  <div class="field"><span class="lab">${t('wallet')}</span>${wChips('sw1', q.w, t('wallet'))}</div>
  <div class="field"><span class="lab">${t('category')}</span>${chips('scat', visCats(false).map(c => [c.id, cn(c.id), c.col]), q.cat, t('category'))}</div>
  ${q.err ? `<p class="negt hint">${q.err}</p>` : ''}
  <button class="btn wide" data-act="savesub">${t('save')}</button>${q.id ? `<div style="height:10px"></div><button class="btn danger wide" data-act="delsub">${t('del')}</button>` : ''}`;
}
const shopName = k => k.replace(/(^| )(\S)/g, (m, a, b) => a + b.toUpperCase());
function ruleRows(rq) {
  const k = mkey(rq), keys = Object.keys(S.rules).filter(r => !k || r.includes(k)).sort();
  if (!keys.length) return `<p class="empty">${t(rq ? 'rulesNoMatch' : 'rulesEmpty')}</p>`;
  return `<section class="card">${keys.map(r => { const c = S.rules[r], ask = c === ASK; return `<button class="row" data-act="editrule" data-v="${esc(r)}">${ask ? `<span class="ic w">?</span>` : catIc(c)}<div class="grow"><div class="t1">${esc(shopName(r))}</div><div class="t2">${esc(ask ? t('alwaysAsk') : cn(c))}</div></div>${svg('chev', 'chev')}</button>`; }).join('')}</section>`;
}
function sheetRules(q) {
  const G = guessedTx().length;
  return head(t('shopRules')) + `<section class="card"><button class="row" data-act="ai"><span class="ic w">${svg('spark')}</span><div class="grow"><div class="t1">${t('aiTitle')}</div><div class="t2">${t(aiKey() ? 'aiOn' : 'aiNoKey')}</div></div>${svg('chev', 'chev')}</button></section>` + (G ? `<section class="card"><button class="row" data-act="guesses"><span class="ic w">${svg('check')}</span><div class="grow"><div class="t1">${t('checkGuesses')}</div><div class="t2">${esc(t('checkGuessesSub', { n: G }))}</div></div>${svg('chev', 'chev')}</button></section>` : '')
    + `<input class="in search" type="search" id="rq" placeholder="${t('rulesSearch')}" aria-label="${t('rulesSearch')}" value="${esc(q.rq)}"><div id="rl">${ruleRows(q.rq)}</div><p class="hint para">${t('rulesHint')}</p>`;
}
function sheetWallets() {
  const b = bal();
  const grip = (kind, id, name) => `<span class="grip" data-drag="${kind}" data-v="${id}" role="button" tabindex="0" aria-label="${esc(t('moveH', { n: name }))}">⠿</span>`;
  return head(t('walletsCats')) + `<p class="hint">${t('dragHint')}</p><h2 class="h">${t('wallets')}</h2><section class="card" data-list="w">${S.wallets.map(w => `<div class="drow" data-id="${w.id}">${grip('w', w.id, wn(w.id))}<button class="row" data-act="editwallet" data-v="${w.id}"><span class="ic w">${svg(w.kind === 'card' ? 'card' : 'cash')}</span><div class="grow"><div class="t1">${esc(wn(w.id))}</div>${w.hidden ? `<div class="t2">${t('hidden')}</div>` : ''}</div><div class="num amt">${fmt(b[w.id])} AZN</div>${svg('chev', 'chev')}</button></div>`).join('')}</section>
  <button class="btn sec" data-act="editwallet" data-v="">+ ${t('addWallet')}</button>
  ${[[false, t('expense')], [true, t('income')]].map(([inc, l]) => `<h2 class="h" style="margin-top:18px">${l}</h2><section class="card" data-list="c">${S.cats.filter(c => c.inc === inc).map(c => `<div class="drow" data-id="${c.id}">${grip('c', c.id, cn(c.id))}<button class="row" data-act="editcat" data-v="${c.id}">${catIc(c.id)}<div class="grow"><div class="t1">${esc(cn(c.id))}</div>${c.hidden ? `<div class="t2">${t('hidden')}</div>` : ''}</div>${svg('chev', 'chev')}</button></div>`).join('')}</section><button class="btn sec" data-act="editcat" data-v="" data-inc="${inc ? 1 : ''}">+ ${t('addCat')}</button>`).join('')}`;
}
function sheetWallet(q) {
  const w = q.id && walletById(q.id);
  return head(w ? t('editWallet') : t('addWallet')) + `<button class="link" data-act="sheet" data-v="wallets">‹ ${t('back')}</button>
  <div class="field"><label class="lab" for="f-wn">${t('name')}</label><input class="in" id="f-wn" data-in="name" value="${esc(q.name)}" placeholder="${w && w.kind === 'cash' ? t('cash') : 'Kapital Bank'}"></div>
  <div class="field"><span class="lab">${t('type')}</span>${chips('wkind', [['card', t('kindCard')], ['cash', t('kindCash')]], q.kindW, t('type'))}</div>
  <div class="field"><label class="lab" for="f-wb">${t('startBal')}</label><input class="in num" id="f-wb" inputmode="decimal" data-in="open" value="${esc(q.open)}"><p class="hint">${t('startBalHint')}</p></div>
  ${q.err ? `<p class="negt hint">${q.err}</p>` : ''}
  <button class="btn wide" data-act="savewallet">${t('save')}</button>
  ${w ? `<div style="height:10px"></div>${w.hidden ? `<button class="btn sec wide" data-act="unhidewallet">${t('showAgain')}</button>` : `<button class="btn danger wide" data-act="delwallet">${S.tx.some(x => x.w === w.id || x.to === w.id) ? t('hideWallet') : t('del')}</button>`}` : ''}`;
}
function sheetCat(q) {
  const c = q.id && catById(q.id);
  return head(c ? t('editCat') : t('addCat')) + `<button class="link" data-act="sheet" data-v="wallets">‹ ${t('back')}</button>
  <div class="field"><label class="lab" for="f-cn">${t('name')}</label><input class="in" id="f-cn" data-in="name" value="${esc(q.name)}" placeholder="${c && D['cat_' + c.id] ? esc(t('cat_' + c.id)) : ''}"></div>
  <div class="field"><span class="lab">${t('color')}</span><div class="swatches" role="group" aria-label="${t('color')}">${COLOR_CHOICES.map(col => `<button class="swatch" style="background:${col}" data-act="ccol" data-v="${col}" aria-pressed="${q.col === col}" aria-label="${col}"></button>`).join('')}</div></div>
  <div class="field"><span class="lab">${t('icon')}</span><input class="in search" type="search" id="f-icq" placeholder="${t('iconSearch')}" aria-label="${t('iconSearch')}" autocomplete="off" value="${esc(q.icq || '')}">
  ${CI.groups.map(([gn, names]) => `<div class="icg"><div class="icgh">${esc(gn[LI[S.lang]] || gn[0])}</div><div class="icons" role="group" aria-label="${esc(gn[LI[S.lang]] || gn[0])}">${names.map(n => `<button data-act="cic" data-v="ph-${n}" data-k="${esc((n.replace(/-/g, ' ') + ' ' + (CI.words[n] || '')).toLowerCase())}" aria-pressed="${q.ic === 'ph-' + n}" aria-label="${esc(n.replace(/-/g, ' '))}" title="${esc(n.replace(/-/g, ' '))}">${svg('ph-' + n)}</button>`).join('')}</div></div>`).join('')}
  <p class="hint" id="f-icnone" hidden>${t('iconNone')}</p></div>
  ${q.err ? `<p class="negt hint">${q.err}</p>` : ''}
  <button class="btn wide" data-act="savecat">${t('save')}</button>
  ${c ? `<div style="height:10px"></div>${c.hidden ? `<button class="btn sec wide" data-act="unhidecat">${t('showAgain')}</button>` : `<button class="btn danger wide" data-act="hidecat">${t('hideCat')}</button><p class="hint">${t('catHint')}</p>`}` : ''}`;
}
function sheetPayDate(q) {
  const s = S.subs.find(y => y.id === q.id);
  return head(esc(s.name) + ': ' + t('changeDate')) + `<p class="t2 para">${cap(subWhen(s))} · <span class="num">${fmt(s.price)} ${s.cur}</span></p>
  ${payDateField(q, s)}
  <button class="btn wide" data-act="savepaydate">${t('save')}</button>`;
}
function sheetSimple(q) {
  if (q.kind === 'budget') return head(t('budget')) + `<div class="field"><label class="lab" for="f-b">AZN</label><input class="in num" id="f-b" inputmode="decimal" data-in="amt" value="${esc(q.amt)}" placeholder="1200"></div><p class="hint">${t('budgetHint')}</p><div style="height:12px"></div><button class="btn wide" data-act="savebudget">${t('save')}</button>`;
  if (q.kind === 'limit') return head(t('addLimit')) + `<div class="field"><span class="lab">${t('category')}</span>${chips('scat', visCats(false).map(c => [c.id, cn(c.id), c.col]), q.cat, t('category'))}</div><div class="field"><label class="lab" for="f-l">AZN</label><input class="in num" id="f-l" inputmode="decimal" data-in="amt" value="${esc(q.amt)}" placeholder="200"></div><p class="hint">${t('limitHint')}</p><div style="height:12px"></div><button class="btn wide" data-act="savelimit">${t('save')}</button>`;
  if (q.kind === 'goal') return head(t('addGoal')) + `<div class="field"><label class="lab" for="f-g">${t('goalName')}</label><input class="in" id="f-g" data-in="name" value="${esc(q.name)}"></div><div class="field"><label class="lab" for="f-gt">${t('target')}</label><input class="in num" id="f-gt" inputmode="decimal" data-in="amt" value="${esc(q.amt)}" placeholder="1500"></div>${q.err ? `<p class="negt hint">${q.err}</p>` : ''}<button class="btn wide" data-act="savegoal">${t('save')}</button>`;
  if (q.kind === 'goaladd') { const g = S.goals[q.i]; return head(esc(g.name) + ': ' + t('addMoney')) + `<p class="t2 num">${fmt0(g.saved)} / ${fmt0(g.target)} AZN</p><div class="field"><label class="lab" for="f-ga">AZN</label><input class="in num" id="f-ga" inputmode="decimal" data-in="amt" value="${esc(q.amt)}" placeholder="50"></div><button class="btn wide" data-act="savegoaladd">${t('save')}</button><div style="height:10px"></div><button class="btn danger wide" data-act="rmgoal" data-v="${q.i}">${t('remove')}</button>`; }
  if (q.kind === 'confirm') return head(esc(q.label)) + `<p class="para">${esc(q.msg)}</p><button class="btn danger wide" data-act="${q.act}">${esc(q.label)}</button><div style="height:10px"></div><button class="btn sec wide" data-act="close">${t('cancel')}</button>`;
  if (q.kind === 'goaldone') { const g = S.goals[q.i]; return head(esc(g.name)) + `<p class="t2 para">${t('archiveHint', { g: esc(g.name) })}</p><p class="num"><b>${fmt0(g.saved)} / ${fmt0(g.target)} AZN</b></p><button class="btn wide" data-act="archgoal">${t('archiveGoal')}</button><div style="height:10px"></div><button class="btn sec wide" data-act="sheet" data-v="goaladd" data-i="${q.i}">+ ${t('addMoney')}</button><div style="height:10px"></div><button class="btn danger wide" data-act="rmgoal" data-v="${q.i}">${t('remove')}</button>`; }
  if (q.kind === 'wallets') return sheetWallets();
  if (q.kind === 'rules') return sheetRules(q);
  if (q.kind === 'ai') return sheetAI(q);
  if (q.kind === 'rule') return head(esc(shopName(q.key))) + `<div class="togrow"><div class="grow"><div class="t1 para">${t('alwaysAsk')}</div><div class="t2 para">${t('alwaysAskHint')}</div></div><button class="sw" role="switch" aria-checked="${!!q.ask}" aria-label="${esc(t('alwaysAsk'))}" data-act="rask"></button></div>${q.ask ? '' : `<div class="field"><span class="lab">${t('category')}</span>${chips('scat', visCats(q.inc).map(c => [c.id, cn(c.id), c.col]), q.cat, t('category'))}</div>`}<div style="height:12px"></div><button class="btn wide" data-act="saverule">${t('save')}</button><div style="height:10px"></div><button class="btn danger wide" data-act="delrule">${t('delRule')}</button>`;
  if (q.kind === 'guesses') { const G = guessedTx(); return head(t('guessTitle')) + `<p class="hint para">${t('guessHint')}</p>${G.length ? `<section class="card">${G.map(x => `<div class="drow">${txRow(x)}<button class="link okb" data-act="guessok" data-v="${x.id}" aria-label="${esc(t('guessOk') + ': ' + (x.note || cn(x.cat)))}">${svg('check')}</button></div>`).join('')}</section>${G.length > 1 ? `<button class="btn sec wide" data-act="guessok" data-v="all">${t('guessAllOk')}</button>` : ''}` : `<p class="empty">${t('guessNone')}</p>`}`; }
  if (q.kind === 'moveq') return head(esc(q.m)) + `<p class="para">${esc(t('moveQ', { m: q.m, n: q.ids.length, c: cn(q.cat) }))}</p><button class="btn wide" data-act="moveall">${t('moveAll')}</button><div style="height:10px"></div><button class="btn sec wide" data-act="moveone">${t('moveOne')}</button>`;
  if (q.kind === 'wallet') return sheetWallet(q);
  if (q.kind === 'cat') return sheetCat(q);
  if (q.kind === 'rates') return head(t('rates')) + `<p class="t2 para">${t('ratesHint')}</p><section class="card pad">${Object.keys(S.rates).map(c => `<div class="two"><label class="t1" for="f-r${c}">1 ${c} =</label><input class="in num" id="f-r${c}" inputmode="decimal" data-rate="${c}" value="${esc(q.r[c])}" aria-label="1 ${c} in AZN"></div>`).join('')}</section><button class="btn wide" data-act="saverates">${t('save')}</button>`;
  if (q.kind === 'export') {
    const lm = iso(new Date(TODAY.getFullYear(), TODAY.getMonth() - 1, 1)).slice(0, 7);
    const R = { thisMonth: x => x.d.startsWith(YM), lastMonth: x => x.d.startsWith(lm), allTime: () => true };
    const rows = sorted().filter(R[q.r]);
    return head(t('export')) + chips('exr', [['thisMonth', t('thisMonth')], ['lastMonth', t('lastMonth')], ['allTime', t('allTime')]], q.r) + `<p class="t2" style="margin:10px 0 6px">${t('rows', { n: rows.length })}</p>
    <div class="scroll card" style="padding:6px 10px"><table class="prev"><thead><tr><th>${t('date')}</th><th>${t('type')}</th><th>${t('category')}</th><th>${t('wallet')}</th><th>AZN</th></tr></thead><tbody>${rows.slice(0, 5).map(x => `<tr><td>${x.d}</td><td>${typeName(x)}</td><td>${x.type === 'tr' ? esc(wn(x.w) + ' → ' + wn(x.to)) : esc(cn(x.cat))}</td><td>${esc(wn(x.w))}</td><td class="n num">${x.type === 'exp' ? '−' : ''}${fmt(x.amt)}</td></tr>`).join('')}</tbody></table></div>
    <div class="field"><span class="lab">${t('format')}</span>${chips('exf', [['xlsx', 'Excel (.xlsx)'], ['csv', 'CSV']], q.f)}</div>
    <button class="btn wide" data-act="exportgo" ${rows.length ? '' : 'disabled'}>${svg('dl', 'ico')} ${t('download', { f: '.' + q.f })}</button>${q.done ? `<div class="ok" role="status">${t('exportDone', { f: esc(q.done) })}</div>` : ''}`;
  }
  if (q.kind === 'import') return sheetImport(q);
  return '';
}
function sheetImport(q) {
  let out = head(t('import')) + `<p class="t2 para">${t('spendeeHint')}</p><button class="btn sec" data-act="pickcsv">${svg('up', 'ico')} ${t('chooseFile')}</button>`;
  if (q.err) out += `<div class="bad" role="alert">${esc(q.err)}</div>`;
  if (q.done) out += `<div class="ok" role="status">${t('importedN', { n: q.done })}</div>`;
  const p = q.p; if (!p || q.done) return out;
  const fresh = p.rows.filter(r => !r.dupe);
  const ds = p.rows.map(r => r.d).sort();
  out += `<div class="ok"><b>${esc(q.file)}</b><br>${t('found', { n: p.rows.length, a: ds.length ? short(ds[0]) + ' ' + ds[0].slice(0, 4) : '', b: ds.length ? short(ds[ds.length - 1]) + ' ' + ds[ds.length - 1].slice(0, 4) : '' })}${p.problems ? '<br>' + t('skipped', { n: p.problems }) : ''}${p.rows.length - fresh.length ? '<br>' + t('dupes', { n: p.rows.length - fresh.length }) : ''}</div>`;
  out += p.wallets.map(sw => `<div class="field"><span class="lab">${t('importInto', { w: esc(sw || 'Spendee') })}</span>${chips('impw', S.wallets.filter(w => !w.hidden).map(w => [sw + '\u0001' + w.id, wn(w.id)]), sw + '\u0001' + q.wmap[sw], '')}</div>`).join('');
  out += `<h2 class="h">${t('match')}</h2><section class="card">${p.cats.map(c => `<div class="row"><div class="grow"><div class="t1">${esc(c.name)}</div><div class="t2">${c.type === 'inc' ? t('income') : t('expense')} · ${c.count}</div></div><select class="in inl" data-impcat="${esc(c.key)}" aria-label="${esc(c.name)}">${S.cats.filter(x => x.inc === (c.type === 'inc') && !x.hidden).map(x => `<option value="${x.id}" ${x.id === q.cmap[c.key] ? 'selected' : ''}>${esc(cn(x.id))}</option>`).join('')}</select></div>`).join('')}</section>
  <button class="btn wide" data-act="importgo" ${fresh.length ? '' : 'disabled'}>${t('doImportN', { n: fresh.length })}</button>`;
  return out;
}
const typeName = x => x.type === 'exp' ? t('expense') : x.type === 'inc' ? t('income') : t('transfer');

/* ---------- Spendee CSV ---------- */
function parseCSV(text) {
  text = text.replace(/^﻿/, '');
  const first = text.split(/\r?\n/, 1)[0];
  const delim = first.split(';').length > first.split(',').length ? ';' : ',';
  const rows = []; let row = [], f = '', q = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (q) { if (c === '"') { if (text[i + 1] === '"') { f += '"'; i++; } else q = false; } else f += c; }
    else if (c === '"') q = true;
    else if (c === delim) { row.push(f); f = ''; }
    else if (c === '\n' || c === '\r') { if (c === '\r' && text[i + 1] === '\n') i++; row.push(f); f = ''; rows.push(row); row = []; }
    else f += c;
  }
  if (f || row.length) { row.push(f); rows.push(row); }
  return rows.filter(r => r.some(x => x.trim()));
}
function parseAmount(s) {
  s = String(s || '').trim(); if (!s) return null;
  const neg = /^[-−(]/.test(s) || /[-−]\s*[\d]/.test(s) || /-$/.test(s);
  let x = s.replace(/[^\d.,]/g, '');
  const lc = x.lastIndexOf(','), ld = x.lastIndexOf('.');
  if (lc > -1 && ld > -1) x = lc > ld ? x.replace(/\./g, '').replace(',', '.') : x.replace(/,/g, '');
  else if (lc > -1) x = (x.length - lc - 1 <= 2 && x.indexOf(',') === lc) ? x.replace(',', '.') : x.replace(/,/g, '');
  const v = parseFloat(x); if (!isFinite(v)) return null;
  return { v: Math.abs(v), neg };
}
function parseWhen(s) {
  s = String(s || '').trim(); let m;
  if ((m = s.match(/^(\d{4})-(\d{1,2})-(\d{1,2})(?:[ T](\d{1,2}):(\d{2})(?::\d{2}(?:\.\d+)?)?)?\s*(Z|[+-]\d{2}:?\d{2}|UTC|GMT)?/i))) {
    if (m[6] && m[4]) { const d = new Date(s.replace(' ', 'T').replace(/\s*(UTC|GMT)$/i, 'Z')); if (!isNaN(d)) return { d: iso(d), t: pad(d.getHours()) + ':' + pad(d.getMinutes()) }; }
    return { d: m[1] + '-' + pad(m[2]) + '-' + pad(m[3]), t: m[4] ? pad(m[4]) + ':' + m[5] : '12:00' };
  }
  if ((m = s.match(/^(\d{1,2})\.(\d{1,2})\.(\d{4})(?:[ ,]+(\d{1,2}):(\d{2}))?/))) return { d: m[3] + '-' + pad(m[2]) + '-' + pad(m[1]), t: m[4] ? pad(m[4]) + ':' + m[5] : '12:00' };
  if ((m = s.match(/^(\d{1,2})\/(\d{1,2})\/(\d{4})(?:[ ,]+(\d{1,2}):(\d{2}))?/))) return { d: m[3] + '-' + pad(m[1]) + '-' + pad(m[2]), t: m[4] ? pad(m[4]) + ':' + m[5] : '12:00' };
  const d = new Date(s); if (!isNaN(d)) return { d: iso(d), t: pad(d.getHours()) + ':' + pad(d.getMinutes()) };
  return null;
}
const SYM = { '₼': 'AZN', 'man': 'AZN', 'manat': 'AZN', '$': 'USD', '€': 'EUR', '£': 'GBP', '₽': 'RUB', 'руб': 'RUB', '₺': 'TRY', '₾': 'GEL' };
const curCode = s => { s = String(s || '').trim(); if (!s) return ''; const l = s.toLowerCase(); return SYM[s] || SYM[l] || (/^[a-z]{3}$/i.test(s) ? s.toUpperCase() : ''); };
function spendeeMatch(name, inc) {
  const n = name.toLowerCase(), has = w => w.some(x => n.includes(x));
  if (inc) { if (has(['salary', 'wage', 'maaş', 'зарплат'])) return 'salary'; if (has(['gift', 'hədiyyə', 'подар'])) return 'giftsIn'; if (has(['refund', 'return', 'cashback', 'возврат', 'geri'])) return 'refunds'; return 'otherIn'; }
  if (has(['grocer', 'supermarket', 'ərzaq', 'продукт', 'market'])) return 'groceries';
  if (has(['food', 'drink', 'restaurant', 'cafe', 'café', 'coffee', 'restoran', 'ресторан', 'кафе', 'dining'])) return 'restaurant';
  if (has(['health', 'pharm', 'doctor', 'medic', 'beauty', 'sağlam', 'аптек', 'здоров', 'красот'])) return 'health';
  if (n === 'car' || n.startsWith('car ') || has(['fuel', 'petrol', 'parking', 'avtomobil', 'машин', 'бензин'])) return 'car';
  if (has(['transport', 'taxi', 'bus', 'metro', 'nəqliyyat', 'транспорт', 'такси'])) return 'transport';
  if (has(['fee', 'bank', 'commission', 'komissiya', 'комисс'])) return 'fees';
  if (has(['bill', 'utilit', 'phone', 'internet', 'kommunal', 'коммун', 'связь'])) return 'bills';
  if (has(['subscription', 'abunə', 'подпис'])) return 'subs';
  if (has(['shop', 'cloth', 'alış', 'покуп', 'одежд'])) return 'shopping';
  if (n === 'ev' || has(['home', 'house', 'rent', 'дом', 'аренд'])) return 'home';
  if (has(['entertain', 'fun', 'game', 'cinema', 'əyləncə', 'развлеч', 'кино'])) return 'fun';
  if (has(['travel', 'trip', 'hotel', 'flight', 'səyahət', 'путеш', 'отел'])) return 'travel';
  if (has(['educat', 'course', 'book', 'təhsil', 'образов', 'курс'])) return 'edu';
  if (has(['gift', 'hədiyyə', 'подар'])) return 'gifts';
  return 'other';
}
function parseSpendee(text) {
  const table = parseCSV(text); if (!table.length) throw new Error(t('badFile'));
  const names = table[0].map(h => h.trim().toLowerCase());
  const col = (...n) => { for (const x of n) { const i = names.indexOf(x); if (i > -1) return i; } return -1; };
  const iDate = col('date', 'datum', 'tarix', 'дата');
  const iAmt = names.findIndex(n => n === 'amount' || n.startsWith('amount ') || n.startsWith('amount('));
  if (iDate < 0) throw new Error(t('missingCols', { c: 'Date' }));
  if (iAmt < 0) throw new Error(t('missingCols', { c: 'Amount' }));
  const iType = col('type'), iWallet = col('wallet', 'account/label', 'account', 'account / label'), iCat = col('category'), iCur = col('currency'), iNote = col('note', 'notes');
  let hc = 'AZN'; const an = names[iAmt], o = an.indexOf('('), c = an.lastIndexOf(')');
  if (o > -1 && c > o) hc = curCode(an.slice(o + 1, c)) || hc;
  const rows = []; let problems = 0;
  const seen = new Set(S.tx.filter(x => x.src === 'sp').map(x => [x.d, x.t, x.type, x.amt, x.note].join('|')));
  for (const f of table.slice(1)) {
    const g = i => i > -1 && i < f.length ? f[i].trim() : '';
    const when = parseWhen(g(iDate)); const am = parseAmount(g(iAmt));
    if (!when || !am || !(am.v > 0)) { problems++; continue; }
    const cur = curCode(g(iCur)) || hc;
    const tr = g(iType).toLowerCase();
    let type;
    if (tr.startsWith('inc') || tr === 'доход' || tr === 'gəlir') type = 'inc';
    else if (tr.startsWith('exp') || tr === 'расход' || tr === 'xərc') type = 'exp';
    else if (!tr) type = am.neg ? 'exp' : 'inc';
    else { problems++; continue; }
    const cat = g(iCat) || 'Other';
    const r = { d: when.d, t: when.t, type, cat, amt: am.v, cur, note: g(iNote), wallet: g(iWallet) };
    const azn = cur === 'AZN' ? r2(r.amt) : (rate(cur) ? conv(r.amt, cur) : r2(r.amt));
    r.azn = azn;
    r.dupe = seen.has([r.d, r.t, r.type, azn, r.note].join('|'));
    rows.push(r);
  }
  const cm = {}; for (const r of rows) { const k = r.type + '|' + r.cat; cm[k] = cm[k] || { key: k, name: r.cat, type: r.type, count: 0 }; cm[k].count++; }
  const cats = Object.values(cm).sort((a, b) => b.count - a.count || a.name.localeCompare(b.name));
  const wallets = [...new Set(rows.map(r => r.wallet))].sort();
  return { rows, problems, cats, wallets };
}
function doImport(q) {
  const p = q.p; let n = 0; const learn = {};
  for (const r of p.rows) {
    if (r.dupe) continue;
    const cat = q.cmap[r.type + '|' + r.cat];
    S.tx.push({ id: S.nextId++, d: r.d, t: r.t, type: r.type, cat, amt: r.azn, cur: r.cur, orig: r.cur === 'AZN' ? undefined : r.amt, w: q.wmap[r.wallet], note: r.note, src: 'sp' });
    if (r.note) { const k = mkey(r.note); if (k) { learn[k] = learn[k] || {}; learn[k][cat] = (learn[k][cat] || 0) + 1; } }
    n++;
  }
  // A place that appears at least twice with the same category teaches auto-categorisation.
  for (const k in learn) { const [cat, cnt] = Object.entries(learn[k]).sort((a, b) => b[1] - a[1])[0]; if (cnt >= 2 && !S.rules[k]) S.rules[k] = cat; }
  return n;
}

/* ---------- export: CSV and a small .xlsx writer ---------- */
function exportRows(r) {
  const lm = iso(new Date(TODAY.getFullYear(), TODAY.getMonth() - 1, 1)).slice(0, 7);
  const R = { thisMonth: x => x.d.startsWith(YM), lastMonth: x => x.d.startsWith(lm), allTime: () => true };
  const head = ['col_date', 'col_time', 'col_type', 'col_cat', 'col_wallet', 'col_to', 'col_amt', 'col_orig', 'col_cur', 'col_note', 'col_src'].map(k => t(k));
  const body = S.tx.filter(R[r]).sort((a, b) => (a.d + a.t).localeCompare(b.d + b.t) || a.id - b.id).map(x => [
    x.d, x.t, typeName(x), x.type === 'tr' ? '' : cn(x.cat), wn(x.w), x.type === 'tr' ? wn(x.to) : '', x.type === 'exp' ? -x.amt : x.amt,
    x.cur && x.cur !== 'AZN' && x.orig ? x.orig : '', x.cur && x.cur !== 'AZN' ? x.cur : '', x.settle ? t('friendTo', { n: x.friend }) : (x.note || ''),
    x.src === 'ap' ? t('src_ap') : x.src === 'sp' ? t('src_sp') : t('manual')]);
  const name = 'qepik-qurus-' + (r === 'thisMonth' ? YM : r === 'lastMonth' ? lm : 'all');
  return { head, body, name };
}
function csvOf(head, body) {
  const cell = v => { const s = typeof v === 'number' ? v.toFixed(2) : String(v); return /[",\n\r]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s; };
  return '﻿' + [head, ...body].map(r => r.map(cell).join(',')).join('\r\n');
}
const CRC = (() => { const tb = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; tb[n] = c >>> 0; } return tb; })();
const crc32 = b => { let c = 0xFFFFFFFF; for (let i = 0; i < b.length; i++) c = CRC[(c ^ b[i]) & 255] ^ (c >>> 8); return (c ^ 0xFFFFFFFF) >>> 0; };
function zip(files) {
  const enc = new TextEncoder(), parts = [], central = []; let off = 0;
  for (const f of files) {
    const name = enc.encode(f.name), data = enc.encode(f.text), crc = crc32(data);
    const lh = new DataView(new ArrayBuffer(30));
    lh.setUint32(0, 0x04034b50, true); lh.setUint16(4, 20, true); lh.setUint16(6, 0x0800, true); lh.setUint16(8, 0, true);
    lh.setUint16(10, 0, true); lh.setUint16(12, 33, true); lh.setUint32(14, crc, true); lh.setUint32(18, data.length, true); lh.setUint32(22, data.length, true);
    lh.setUint16(26, name.length, true); lh.setUint16(28, 0, true);
    parts.push(new Uint8Array(lh.buffer), name, data);
    const ch = new DataView(new ArrayBuffer(46));
    ch.setUint32(0, 0x02014b50, true); ch.setUint16(4, 20, true); ch.setUint16(6, 20, true); ch.setUint16(8, 0x0800, true); ch.setUint16(10, 0, true);
    ch.setUint16(12, 0, true); ch.setUint16(14, 33, true); ch.setUint32(16, crc, true); ch.setUint32(20, data.length, true); ch.setUint32(24, data.length, true);
    ch.setUint16(28, name.length, true); ch.setUint32(42, off, true);
    central.push(new Uint8Array(ch.buffer), name);
    off += 30 + name.length + data.length;
  }
  const cdSize = central.reduce((a, b) => a + b.length, 0);
  const end = new DataView(new ArrayBuffer(22));
  end.setUint32(0, 0x06054b50, true); end.setUint16(8, files.length, true); end.setUint16(10, files.length, true); end.setUint32(12, cdSize, true); end.setUint32(16, off, true);
  return new Blob([...parts, ...central, new Uint8Array(end.buffer)], { type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' });
}
function xlsxOf(head, body, sheetName) {
  const x = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c])).replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g, '');
  const colName = i => { let s = ''; i++; while (i) { const m = (i - 1) % 26; s = String.fromCharCode(65 + m) + s; i = Math.floor((i - 1) / 26); } return s; };
  const cell = (v, r, c, bold) => { const ref = colName(c) + r; if (typeof v === 'number') return `<c r="${ref}" s="1"><v>${v}</v></c>`; if (v === '') return ''; return `<c r="${ref}" t="inlineStr"${bold ? ' s="2"' : ''}><is><t xml:space="preserve">${x(v)}</t></is></c>`; };
  const rows = [head, ...body].map((row, ri) => `<row r="${ri + 1}">${row.map((v, ci) => cell(v, ri + 1, ci, ri === 0)).join('')}</row>`).join('');
  const widths = [12, 7, 11, 18, 16, 16, 13, 13, 9, 28, 11];
  const sheet = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews><cols>${widths.map((w, i) => `<col min="${i + 1}" max="${i + 1}" width="${w}" customWidth="1"/>`).join('')}</cols><sheetData>${rows}</sheetData></worksheet>`;
  const name = x(String(sheetName).replace(/[[\]:*?/\\]/g, ' ').slice(0, 31));
  return zip([
    { name: '[Content_Types].xml', text: '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>' },
    { name: '_rels/.rels', text: '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>' },
    { name: 'xl/workbook.xml', text: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="${name}" sheetId="1" r:id="rId1"/></sheets></workbook>` },
    { name: 'xl/_rels/workbook.xml.rels', text: '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>' },
    { name: 'xl/styles.xml', text: '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts><fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="3"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="4" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/><xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/></cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>' },
    { name: 'xl/worksheets/sheet1.xml', text: sheet }
  ]);
}
function download(blob, name) {
  const a = document.createElement('a'); a.href = URL.createObjectURL(blob); a.download = name;
  document.body.appendChild(a); a.click(); setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 2000);
}
function pickFile(accept, cb) {
  const i = document.createElement('input'); i.type = 'file'; i.accept = accept; i.style.display = 'none';
  i.addEventListener('change', () => { const f = i.files && i.files[0]; if (f) { const r = new FileReader(); r.onload = () => cb(String(r.result), f.name); r.onerror = () => cb(null, f.name); r.readAsText(f); } i.remove(); });
  document.body.appendChild(i); i.click();
}

/* ---------- rendering ---------- */
const ov = document.createElement('div'); ov.id = 'ov'; document.body.appendChild(ov);
const app = document.getElementById('app');
// Icon picker search: matches the English name and the Azerbaijani and Russian words.
function filterIcons() {
  const box = document.getElementById('f-icq'); if (!box) return;
  const words = box.value.trim().toLowerCase().split(/\s+/).filter(Boolean);
  let any = false;
  ov.querySelectorAll('.icg').forEach(g => {
    let shown = 0;
    g.querySelectorAll('button[data-k]').forEach(b => { const ok = words.every(w => b.dataset.k.includes(w)); b.hidden = !ok; if (ok) shown++; });
    g.hidden = !shown; if (shown) any = true;
  });
  const none = document.getElementById('f-icnone'); if (none) none.hidden = any;
}
function renderSheet() {
  const q = ui.sheet;
  document.body.classList.toggle('locked', !!q);
  if (!q) { ov.innerHTML = ''; return; }
  const inner = q.kind === 'add' ? sheetAdd(q) : q.kind === 'edit' ? sheetEdit(q) : q.kind === 'pay' ? sheetPay(q) : q.kind === 'owed' ? sheetOwed() : q.kind === 'payback' ? sheetPayback(q) : q.kind === 'paydate' ? sheetPayDate(q) : q.kind === 'sub' ? sheetSub(q) : q.kind === 'summary' ? sheetSummary(q) : sheetSimple(q);
  const old = ov.querySelector('.sheet'), st = old ? old.scrollTop : 0, same = old && old.dataset.kind === q.kind;
  ov.innerHTML = `<div class="scrim" data-act="close"></div><div class="sheet" role="dialog" aria-modal="true" aria-labelledby="sh-t" data-kind="${q.kind}" style="${old ? 'animation:none' : ''}">${inner}</div>`;
  ov.querySelector('.sheet').scrollTop = same ? st : 0;
  if (q.kind === 'cat') filterIcons();
}
function renderToast() {
  let el = document.getElementById('toast');
  if (!ui.toast) { if (el) el.remove(); return; }
  if (!el) { el = document.createElement('div'); el.id = 'toast'; el.className = 'toast'; el.setAttribute('role', 'status'); document.body.appendChild(el); }
  el.innerHTML = `<span>${esc(ui.toast.msg)}</span>${ui.toast.undo ? `<button data-act="undo">${t('undo')}</button>` : ''}`;
}
const TABS = [['home', 't_home'], ['subs', 't_subs'], ['reports', 't_rep'], ['plan', 't_plan'], ['settings', 't_set']];
// A subscription's "paid {date}" comes from the entry that Mark as paid wrote, so editing that
// entry's date (or deleting it) changes the Subscriptions screen too. Entries made before the
// link existed are found by the subscription's name in the same month.
function syncSubs(s) {
  for (const sub of s.subs || []) {
    if (!sub.paid) sub.paid = {};
    const links = sub.paidTx || {};
    const out = {}, outTx = {}, moved = [];
    for (const ym of Object.keys(sub.paid)) {
      const day = sub.paid[ym];
      let x = links[ym] && s.tx.find(y => y.id === links[ym]);
      if (!x) {
        const same = s.tx.filter(y => y.type === 'exp' && y.note === sub.name && y.d.slice(0, 7) === ym);
        x = same.find(y => y.d === day) || (same.length === 1 ? same[0] : null);
      }
      if (x && x.d.slice(0, 7) === ym) { out[ym] = x.d; outTx[ym] = x.id; }
      else if (x) moved.push(x); // the date was moved into another month
      else if (!links[ym]) out[ym] = day; // nothing to go by: keep as it was
      // a linked entry that no longer exists means the payment was deleted: no longer paid
    }
    for (const x of moved) { const m = x.d.slice(0, 7); if (!out[m]) { out[m] = x.d; outTx[m] = x.id; } }
    sub.paid = out; sub.paidTx = outTx;
  }
  return s;
}
function render() {
  refreshToday();
  syncSubs(S);
  const root = document.documentElement;
  root.lang = S.lang; root.classList.toggle('large', !!S.large);
  if (S.theme === 'auto') delete root.dataset.theme; else root.dataset.theme = S.theme;
  if (!S.onboarded) { app.innerHTML = onboarding(); renderSheet(); renderToast(); persist(); return; }
  const scr = ui.page === 'tx' ? txPage() : ui.page === 'stats' ? statsPage() : { home, subs: subsScr, reports, plan: planScr, settings: setScr }[ui.tab]();
  app.innerHTML = `<nav class="tabs" aria-label="Qəpik-quruş"><div class="brand"><img src="icons/icon-192.png" alt="">Qəpik-quruş</div>${TABS.map(([k, ic]) => `<button class="tab" data-act="tab" data-v="${k}" ${ui.tab === k && !ui.page ? 'aria-current="page"' : ''}>${svg(ic)}<span>${t(k)}</span></button>`).join('')}</nav>
  <div class="topbar" aria-hidden="true">${ui.page === 'tx' ? t('transactions') : ui.page === 'stats' ? t('stats') : t(ui.tab)}</div>
  <main class="scr${ui.tab === 'home' && !ui.page ? ' wide' : ''}" id="scr">${scr}</main>
  <button class="fab" data-act="add" data-lp="menu" aria-haspopup="menu"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 5v14M5 12h14"/></svg><span>${t('add')}</span></button>
  ${ui.txMenu ? `<div class="mscrim" data-act="closetxmenu"></div><div class="addmenu txmenu" role="menu" style="top:${ui.txMenu.top}px;left:${ui.txMenu.left}px;right:auto;bottom:auto">${[['edit', t('edit'), 'chev'], ['sel', t('selectB'), 'check'], ['del', t('del'), 'x']].map(([v, l, ic]) => `<button role="menuitem" data-act="txmenu" data-v="${v}" data-id="${ui.txMenu.id}"${v === 'del' ? ' style="color:var(--neg)"' : ''}>${svg(ic, 'ico')}${l}</button>`).join('')}</div>` : ''}
  ${ui.addMenu ? `<div class="mscrim" data-act="closemenu"></div><div class="addmenu" role="menu" aria-label="${t('add')}">${[['exp', t('expense'), 'arrup'], ['inc', t('income'), 'arrdn'], ['tr', t('transfer'), 'tr']].map(([v, l, ic]) => `<button role="menuitem" data-act="addtype" data-v="${v}">${svg(ic, 'ico')}${l}</button>`).join('')}</div>` : ''}`;
  document.body.classList.toggle('selmode', !!(ui.sel && ui.page === 'tx'));
  renderSheet(); renderToast(); persist();
  repAnimRun(); heroAnimRun();
}
function commit(msg, before) { toast(msg, before); ui.sheet = null; render(); }
function openAdd() {
  const u = usage('exp'); const top = Object.keys(u).filter(c => catById(c) && !catById(c).hidden).sort((a, b) => u[b] - u[a])[0];
  const w = (S.lastW && walletById(S.lastW) && !walletById(S.lastW).hidden) ? S.lastW : (visWallets()[0] || {}).id;
  const other = visWallets().find(x => x.id !== w);
  ui.sheet = { kind: 'add', type: 'exp', amt: '', cur: 'AZN', azn: '', cat: top || 'other', catPicked: false, autoCat: false, w, to: other ? other.id : w, note: '', d: TD, t: '', settle: false, friend: '', fee: '', more: false, split: false, sp: [{ n: '', a: '', s: 'o' }] };
}
function setType(q, v) {
  q.type = v; q.more = false; q.autoCat = false; q.catPicked = false;
  if (v !== 'tr') { const u = usage(v); q.cat = Object.keys(u).filter(c => catById(c) && !catById(c).hidden).sort((x, y) => u[y] - u[x])[0] || (v === 'inc' ? 'salary' : 'other'); q.aiCat = false; const s = suggestCat(q.note, v === 'inc'); if (s) { q.cat = s; q.autoCat = true; } else { q.autoCat = false; aiAddGuess(q); } }
  if (v === 'tr' && q.to === q.w) { const o = visWallets().find(x => x.id !== q.w); if (o) q.to = o.id; }
}
const scrollTop = () => window.scrollTo(0, 0);

/* ---------- long press (Add button menu, ⌫ clears) ---------- */
let lpTimer = 0, lpDone = null, lpAt = 0;
function longPress(el) {
  lpDone = el; lpAt = Date.now();
  if (el.dataset.lp === 'clear' && ui.sheet) { ui.sheet.amt = ''; ui.sheet.azn = ''; renderSheet(); }
  if (el.dataset.lp === 'menu') { ui.addMenu = true; render(); }
  if (el.dataset.lp === 'txmenu') { const r = el.getBoundingClientRect(); ui.txMenu = { id: +el.dataset.id, top: Math.min(r.bottom - 6, innerHeight - 180), left: Math.min(Math.max(12, (lpX || r.left + 40) - 20), innerWidth - 220) }; render(); }
}
let lpX = 0;
document.addEventListener('pointerdown', e => {
  const el = e.target.closest('[data-lp]'); clearTimeout(lpTimer); lpDone = null; lpX = e.clientX; if (!el || e.button > 0) return;
  lpTimer = setTimeout(() => longPress(el), 500);
});
['pointerup', 'pointercancel', 'scroll'].forEach(n => document.addEventListener(n, () => clearTimeout(lpTimer), true));
document.addEventListener('contextmenu', e => { lpX = e.clientX; const el = e.target.closest('[data-lp]'); if (el) { e.preventDefault(); clearTimeout(lpTimer); if (!lpDone) { longPress(el); if (e.button === 2) lpDone = null; } } });

/* ---------- drag to reorder wallets and categories (Wallets & categories sheet) ---------- */
let drag = null;
function moveItem(kind, id, toId, after) {
  const arr = kind === 'w' ? S.wallets : S.cats, from = arr.findIndex(x => String(x.id) === String(id));
  if (from < 0 || String(id) === String(toId)) return false;
  const [it] = arr.splice(from, 1); let to = arr.findIndex(x => String(x.id) === String(toId)); if (to < 0) { arr.splice(from, 0, it); return false; }
  arr.splice(after ? to + 1 : to, 0, it); return true;
}
document.addEventListener('pointerdown', e => {
  const g = e.target.closest('[data-drag]'); if (!g) return;
  e.preventDefault(); const row = g.closest('.drow'), list = g.closest('[data-list]');
  drag = { kind: g.dataset.drag, id: g.dataset.v, row, list, y0: e.clientY, before: snap() }; row.classList.add('dragging'); g.setPointerCapture(e.pointerId);
});
document.addEventListener('pointermove', e => {
  if (!drag) return; drag.row.style.transform = `translateY(${e.clientY - drag.y0}px)`;
  const rows = [...drag.list.querySelectorAll('.drow')].filter(r => r !== drag.row);
  rows.forEach(r => r.classList.remove('dropb', 'dropa'));
  const over = rows.find(r => { const b = r.getBoundingClientRect(); return e.clientY >= b.top && e.clientY <= b.bottom; });
  if (over) { const b = over.getBoundingClientRect(); drag.to = over.dataset.id; drag.after = e.clientY > b.top + b.height / 2; over.classList.add(drag.after ? 'dropa' : 'dropb'); } else drag.to = null;
});
['pointerup', 'pointercancel'].forEach(n => document.addEventListener(n, () => {
  if (!drag) return; const d = drag; drag = null;
  if (d.to && moveItem(d.kind, d.id, d.to, d.after)) { toast(t('savedT'), d.before); persist(); }
  renderSheet();
}));
// Keyboard: arrow keys on a grip move the item one place.
document.addEventListener('keydown', e => {
  const g = e.target.closest && e.target.closest('[data-drag]'); if (!g || (e.key !== 'ArrowUp' && e.key !== 'ArrowDown')) return;
  e.preventDefault(); const row = g.closest('.drow'), sib = e.key === 'ArrowUp' ? row.previousElementSibling : row.nextElementSibling; if (!sib) return;
  const before = snap(); if (moveItem(g.dataset.drag, g.dataset.v, sib.dataset.id, e.key === 'ArrowDown')) { toast(t('savedT'), before); persist(); renderSheet(); const n = document.querySelector(`[data-drag="${g.dataset.drag}"][data-v="${g.dataset.v}"]`); if (n) n.focus(); }
}, true);

/* ---------- actions ---------- */
document.addEventListener('click', e => {
  // The click that ends a long press has already done its job.
  if (lpDone) { lpDone = null; if (Date.now() - lpAt < 1200) return; }
  const el = e.target.closest('[data-act]'); if (!el || el.disabled) return;
  const a = el.dataset.act, v = el.dataset.v, q = ui.sheet;
  const fk = a + '|' + (v ?? '');
  let full = true;
  switch (a) {
    case 'tab': ui.tab = v; ui.page = null; ui.sel = null; ui.txMenu = null; scrollTop(); break;
    case 'add': ui.addMenu = false; openAdd(); break;
    case 'wallet': ui.page = 'tx'; ui.f = { w: v, type: 'all', q: '' }; scrollTop(); break;
    case 'all': ui.page = 'tx'; ui.f = { w: ui.tab === 'home' && ui.homeW && walletById(ui.homeW) ? ui.homeW : 'all', type: 'all', q: '' }; scrollTop(); break;
    case 'rcat': ui.page = 'tx'; ui.f = { w: 'all', type: 'exp', q: '', cat: v, d1: ui.repRange[0], d2: ui.repRange[1] }; scrollTop(); break;
    case 'clrf': ui.f = { w: 'all', type: 'all', q: '' }; break;
    case 'summary': ui.sheet = { kind: 'summary', ym: v }; break;
    case 'sumrep': ui.sheet = null; ui.tab = 'reports'; ui.page = null; ui.rep = { mode: 'month', a: v + '-01' }; scrollTop(); break;
    case 'hw': ui.homeW = v === 'all' || ui.homeW === v ? null : v; full = true; break;
    case 'back': ui.sel = null; ui.page = ui.page === 'tx' && ui.from === 'stats' ? 'stats' : null; ui.from = null; break;
    case 'stats': ui.page = 'stats'; ui.from = null; scrollTop(); break;
    case 'sttrend': ui.stTrend = v; break;
    case 'rcatm': ui.page = 'tx'; ui.from = 'stats'; ui.f = { w: 'all', type: 'exp', q: '', cat: v, d1: YM + '-01', d2: TD }; scrollTop(); break;
    case 'rcatb': ui.page = 'tx'; ui.from = 'stats'; ui.f = { w: 'all', type: 'exp', q: '', cat: v, d1: iso(addDays(TODAY, -29)), d2: TD }; scrollTop(); break;
    case 'selstart': ui.sel = []; break;
    case 'seldone': ui.sel = null; break;
    case 'seltx': { const id = +el.dataset.id; ui.sel = ui.sel.includes(id) ? ui.sel.filter(y => y !== id) : [...ui.sel, id]; break; }
    case 'selall': { const ids = txFiltered().map(x => x.id); ui.sel = ids.every(id => ui.sel.includes(id)) ? [] : ids; break; }
    case 'askdelsel': { const n = txFiltered().filter(x => ui.sel.includes(x.id)).length; if (!n) return; ui.sheet = { kind: 'confirm', msg: t('delAsk', { n }), act: 'delsel', label: t('delN', { n }) }; break; }
    case 'delsel': {
      // Only rows the current filters still show are deleted.
      const ids = txFiltered().filter(x => ui.sel && ui.sel.includes(x.id)).map(x => x.id);
      const before = snap(); S.tx = S.tx.filter(y => !ids.includes(y.id)); ui.sel = null; commit(t('deletedN', { n: ids.length }), before); return;
    }
    case 'fw': ui.f.w = v; break;
    case 'ft': ui.f.type = v; break;
    case 'edit': { const x = S.tx.find(y => y.id === +el.dataset.id); if (!x) return; ui.sheet = { kind: 'edit', id: x.id, type: x.type, amt: x.amt.toFixed(2), cat: x.cat, w: x.w, to: x.to, note: x.note || '', memo: x.memo || '', tags: x.tags || '', friend: x.friend || '', d: x.d, t: x.t, split: x.type === 'exp' && !!x.split, sp: x.type === 'exp' && x.split ? x.split.f.map(f => ({ n: f.n || '', a: f.a.toFixed(2), s: f.s })) : [{ n: '', a: '', s: 'o' }] }; if (ui.sheet.split) ui.sheet.amt = x.split.paid.toFixed(2); break; }
    case 'etype': if (q.type !== v) { q.type = v; const c = visCats(v === 'inc'); q.cat = (c.find(y => y.id === (v === 'inc' ? 'otherIn' : 'other')) || c[0] || {}).id; } full = false; break;
    case 'sprow': { const r = q.sp[+el.dataset.i]; if (v === 'o') { r.s = 'o'; r.ch = false; delete r.w; } else { r.s = v; r.ch = true; if (v === 'p') r.w = q.w; } full = false; break; }
    case 'spadd': q.sp.push({ n: '', a: '', s: 'o' }); full = false; break;
    case 'sprm': q.sp.splice(+el.dataset.i, 1); full = false; break;
    case 'speven': { const tot = spTotal(q), open = q.sp.filter(r => r.s === 'o' && !r.ch), each = Math.floor(tot * 100 / (q.sp.length + 1) + 1e-6) / 100; open.forEach(r => r.a = each.toFixed(2)); full = false; break; }
    case 'owed': ui.sheet = { kind: 'owed' }; break;
    case 'pbopen': { const x = S.tx.find(y => y.id === +el.dataset.id); if (!x) return; ui.sheet = { kind: 'payback', id: x.id, i: +el.dataset.i, w: x.w }; break; }
    case 'dopb': { const x = S.tx.find(y => y.id === q.id); if (!x || !x.split) return; const before = snap(); paidBack(x, q.i, q.w); commit(t('paidBackT', { n: frName(x.split.f[q.i], q.i), a: fmt(x.amt) + ' AZN' }), before); return; }
    case 'forgive': { const x = S.tx.find(y => y.id === +el.dataset.id); if (!x || !x.split) return; const before = snap(), f = x.split.f[+el.dataset.i]; f.s = 'f'; toast(t('forgivenT', { a: fmt(f.a) + ' AZN' }), before); if (!owedList().length) ui.sheet = null; render(); return; }
    case 'pblink': { const inc = S.tx.find(y => y.id === +el.dataset.x), x = S.tx.find(y => y.id === +el.dataset.id); if (!inc || !x || !x.split) return; const before = snap(); linkPayback(inc, x, +el.dataset.i); commit(t('linkedT'), before); return; }
    case 'pbno': { const inc = S.tx.find(y => y.id === +el.dataset.x); if (!inc) return; const before = snap(); inc.nopay = true; commit(t('savedT'), before); return; }
    case 'txmenu': ui.txMenu = null; { const id = +el.dataset.id;
      if (v === 'edit') { const b = document.createElement('button'); b.dataset.act = 'edit'; b.dataset.id = id; document.body.appendChild(b); b.click(); b.remove(); return; }
      if (v === 'sel') { if (ui.page !== 'tx') { ui.page = 'tx'; ui.f = { w: 'all', type: 'all', q: '' }; scrollTop(); } ui.sel = [id]; break; }
      if (v === 'del') { const before = snap(); S.tx = S.tx.filter(y => y.id !== id); commit(t('deleted'), before); return; }
      break; }
    case 'closetxmenu': ui.txMenu = null; break;
    case 'pay': {
      const s = S.subs.find(y => y.id === +el.dataset.id), w = walletById(s.w) && !walletById(s.w).hidden ? s.w : (visWallets()[0] || {}).id;
      // An AZN bill is recorded straight away; a bill in another currency asks first what the bank took in AZN.
      const ex = existingPay(s);
      if (ex) { ui.sheet = { kind: 'pay', id: s.id, w: ex.w, x: ex.id }; break; }
      if (s.cur === 'AZN') { const before = snap(); payNow(s, w, s.price); commit(t('markedPaid', { n: s.name }), before); return; }
      ui.sheet = { kind: 'pay', id: s.id, w, azn: subAzn(s).toFixed(2), azn0: subAzn(s).toFixed(2), d: payDay(s) }; break;
    }
    case 'paylink': { const s = S.subs.find(y => y.id === +el.dataset.id); ui.sheet = { kind: 'pay', id: s.id, w: (S.tx.find(y => y.id === +el.dataset.x) || {}).w, x: +el.dataset.x }; break; }
    case 'notsub': { const x = S.tx.find(y => y.id === +el.dataset.id); if (x) { const before = snap(); x.nosub = true; commit(t('savedT'), before); } return; }
    case 'paydate': { const s = S.subs.find(y => y.id === +el.dataset.id); ui.sheet = { kind: 'paydate', id: s.id, d: s.paid[YM] || payDay(s) }; break; }
    case 'savepaydate': {
      // Moves the payment entry; syncSubs then moves the subscription's paid date with it.
      const s = S.subs.find(y => y.id === q.id), before = snap(), d = q.d && q.d <= TD && q.d >= YM + '-01' ? q.d : TD;
      const id = s.paidTx && s.paidTx[YM], x = id && S.tx.find(y => y.id === id);
      if (x) x.d = d; else s.paid[YM] = d;
      commit(t('savedT'), before); return;
    }
    case 'unpay': { const s = S.subs.find(y => y.id === +el.dataset.id), before = snap(); unpay(s); commit(t('unpaid', { n: s.name }), before); return; }
    case 'close': ui.sheet = null; break;
    case 'key': {
      // Up to 7 whole digits and 2 decimals; extra taps do nothing.
      full = false; let s = q.amt; const [wh, fr] = s.split('.');
      if (v === 'del') s = s.slice(0, -1);
      else if (v === '.') { if (!s.includes('.')) s = (s || '0') + '.'; }
      else if (fr !== undefined ? fr.length >= 2 : wh.length >= 7 && wh !== '0') break;
      else s = s === '0' ? v : s + v;
      q.amt = s; q.azn = ''; break;
    }
    case 'stype': setType(q, v); full = false; break;
    case 'addtype': ui.addMenu = false; openAdd(); setType(ui.sheet, v); break;
    case 'closemenu': ui.addMenu = false; break;
    case 'scat': q.cat = v; q.catPicked = true; q.autoCat = false; full = false; break;
    case 'sw1': q.w = v; full = false; break;
    case 'sto': q.to = v; full = false; break;
    case 'scur': q.cur = v; q.azn = ''; full = false; break;
    case 'sday': q.d = v; full = false; break;
    case 'more': q.more = !q.more; full = false; break;
    case 'morecur': q.moreCur = true; full = false; break;
    case 'exr': q.r = v; q.done = false; full = false; break;
    case 'exf': q.f = v; q.done = false; full = false; break;
    case 'wkind': q.kindW = v; full = false; break;
    case 'ccol': q.col = v; full = false; break;
    case 'cic': q.ic = v; full = false; break;
    case 'sw':
      if (v === 'settle') { q.settle = !q.settle; if (q.settle) q.split = false; full = false; }
      else if (v === 'split') { q.split = !q.split; if (q.split) q.settle = false; full = false; }
      else S[v] = !S[v];
      break;
    case 'lang': S.lang = v; break;
    case 'theme': S.theme = v; break;
    case 'saveadd': {
      const n = num(q.amt); if (!(n > 0)) return; const before = snap();
      const d = q.d || TD, tm = q.t || (d === TD ? nowHM() : '12:00'), id = () => S.nextId++;
      if (q.type === 'tr') {
        S.tx.push({ id: id(), d, t: tm, type: 'tr', amt: r2(n), w: q.w, to: q.to, note: walletById(q.to)?.kind === 'cash' && walletById(q.w)?.kind === 'card' ? 'ATM' : '', src: 'man', cur: 'AZN' });
        const f = num(q.fee); if (f > 0) S.tx.push({ id: id(), d, t: tm, type: 'exp', cat: 'fees', amt: r2(f), w: q.w, src: 'man', cur: 'AZN', note: '' });
      } else {
        const fx = q.type === 'exp' && q.cur !== 'AZN'; const amt = fx ? (num(q.azn) || conv(n, q.cur)) : n, est = fx && !num(q.azn);
        const note = q.note.trim();
        const split = q.type === 'exp' && q.split;
        if (split && !spRowsOk(q.sp, amt)) return;
        S.tx.push({ id: id(), d, t: tm, type: q.type, cat: q.cat, amt: r2(amt), split: split ? { paid: r2(amt), f: q.sp.map(r => ({ n: r.n.trim(), a: r2(num(r.a)), s: 'o' })) } : undefined, cur: fx ? q.cur : 'AZN', orig: fx ? n : undefined, est: est || undefined, w: q.w, note, settle: q.type === 'exp' && q.settle, friend: q.friend.trim() || t('friend'), src: 'man' });
        // A category picked by hand, or a Gemini guess saved as it is, teaches the app this place.
        if (note && (q.catPicked || (q.aiCat && q.autoCat)) && suggestCat(note, q.type === 'inc') !== q.cat) learnRule(note, q.cat);
      }
      S.lastW = q.w; commit(t('savedT'), before); return;
    }
    case 'saveedit': {
      const x = S.tx.find(y => y.id === q.id), before = snap(); const n = num(q.amt); if (n > 0) x.amt = r2(n);
      delete x.est; delete x.guess; // saving the entry confirms the AZN amount and the category
      if (x.type !== 'tr' && q.type && q.type !== x.type) x.type = q.type;
      if (x.type !== 'tr') { x.memo = (q.memo || '').trim(); x.tags = (q.tags || '').split(',').map(s => s.trim()).filter(Boolean).join(', '); }
      let msg = t('savedT'), moved = false;
      x.d = q.d || x.d; if (q.t) x.t = q.t;
      if (x.type === 'tr') { x.w = q.w; x.to = q.to; }
      else {
        const note = q.note.trim();
        if (q.cat !== x.cat && note) { if (learnRule(note, q.cat)) msg = t('learn', { m: note, c: cn(q.cat) }); moved = true; }
        x.cat = q.cat; x.w = q.w; x.note = note; if (x.settle) x.friend = q.friend.trim() || x.friend;
      }
      if (x.type === 'exp' && q.split) {
        const paid = r2(n); if (!spRowsOk(q.sp, paid)) return;
        x.split = { paid, f: q.sp.map(r => ({ n: r.n.trim(), a: r2(num(r.a)), s: r.s })) }; x.amt = spCount(x.split);
        // Paid back on this screen into another wallet: the money moved from the wallet that paid.
        q.sp.forEach((r, i) => { if (r.ch && r.s === 'p' && r.w && r.w !== x.w) S.tx.push({ id: S.nextId++, d: TD, t: nowHM(), type: 'tr', amt: r2(num(r.a)), w: x.w, to: r.w, note: t('paybackTr', { n: frName(x.split.f[i], i) }), src: 'man', cur: 'AZN' }); });
      } else delete x.split;
      // Changed the category: offer to move the other payments from the same shop too.
      const others = moved ? samePlace(x, x.cat) : [];
      if (others.length) { ui.sheet = { kind: 'moveq', ids: others.map(y => y.id), cat: x.cat, m: x.note, msg, before }; render(); return; }
      commit(msg, before); return;
    }
    case 'moveone': commit(q.msg, q.before); return;
    case 'moveall': { const before = snap(); for (const y of S.tx) if (q.ids.includes(y.id)) { y.cat = q.cat; delete y.guess; } commit(t('moveDone', { n: q.ids.length, c: cn(q.cat) }), before); return; }
    case 'rules': ui.sheet = { kind: 'rules', rq: '' }; break;
    case 'editrule': { const r = S.rules[v]; if (r == null) return; const c = r === ASK ? null : catById(r) || standIn(r, S.cats); ui.sheet = { kind: 'rule', key: v, ask: r === ASK, cat: c ? c.id : 'other', inc: c ? !!c.inc : false }; break; }
    case 'rask': q.ask = !q.ask; full = false; break;
    case 'saverule': { const before = snap(); S.rules[q.key] = q.ask ? ASK : q.cat; toast(t('savedT'), before); ui.sheet = { kind: 'rules', rq: '' }; break; }
    case 'delrule': { const before = snap(); delete S.rules[q.key]; toast(t('ruleDeleted'), before); ui.sheet = { kind: 'rules', rq: '' }; break; }
    case 'guesses': ui.sheet = { kind: 'guesses' }; break;
    case 'ai': ui.sheet = { kind: 'ai', key: '' }; break;
    case 'aisave': aiSaveKey(q); return;
    case 'aidel': try { localStorage.removeItem(AI_KEY); } catch (e) { } q.msg = ''; full = false; break;
    case 'guessok': { const before = snap(); const ids = v === 'all' ? guessedTx().map(x => x.id) : [+v]; for (const y of S.tx) if (ids.includes(y.id)) delete y.guess; toast(t('guessDone'), before); if (!guessedTx().length) ui.sheet = { kind: 'rules', rq: '' }; break; }
    case 'deltx': { const before = snap(); S.tx = S.tx.filter(y => y.id !== q.id); commit(t('deleted'), before); return; }
    case 'savepay': {
      const s = S.subs.find(y => y.id === q.id), before = snap(); const fx = s.cur !== 'AZN';
      const ex = q.x && S.tx.find(y => y.id === q.x);
      if (ex) { if (q.w) ex.w = q.w; payWith(s, ex); commit(t('markedPaid', { n: s.name }), before); return; }
      payNow(s, q.w, fx ? num(q.azn) || subAzn(s) : s.price, !num(q.azn) || q.azn === q.azn0, q.d && q.d <= TD && q.d >= YM + '-01' ? q.d : payDay(s)); commit(t('markedPaid', { n: s.name }), before); return;
    }
    case 'newsub': ui.sheet = { kind: 'sub', name: '', price: '', cur: 'AZN', day: TODAY.getDate(), w: (visWallets()[0] || {}).id, cat: 'subs' }; break;
    case 'editsub': { const s = S.subs.find(y => y.id === +el.dataset.id); ui.sheet = { kind: 'sub', id: s.id, catPicked: true, name: s.name, price: String(s.price), cur: s.cur, day: s.day, w: s.w, cat: s.cat || 'subs' }; break; }
    case 'savesub': {
      const p = num(q.price); if (!q.name.trim()) { q.err = t('needName'); full = false; break; } if (!(p > 0)) { q.err = t('needAmount'); full = false; break; }
      const before = snap();
      if (q.id) Object.assign(S.subs.find(y => y.id === q.id), { name: q.name.trim(), price: p, cur: q.cur, day: +q.day, w: q.w, cat: q.cat });
      else S.subs.push({ id: Date.now(), name: q.name.trim(), price: p, cur: q.cur, day: +q.day, w: q.w, cat: q.cat, paid: {} });
      commit(t('savedT'), before); return;
    }
    case 'delsub': { const before = snap(); S.subs = S.subs.filter(y => y.id !== q.id); commit(t('deleted'), before); return; }
    case 'sheet': {
      const i = +el.dataset.i;
      if (v === 'wallets') ui.sheet = { kind: 'wallets' };
      else if (v === 'rates') ui.sheet = { kind: 'rates', r: Object.fromEntries(Object.entries(S.rates).map(([c, r]) => [c, String(r)])) };
      else if (v === 'export') ui.sheet = { kind: 'export', r: 'thisMonth', f: 'xlsx', done: '' };
      else if (v === 'import') ui.sheet = { kind: 'import' };
      else if (v === 'budget') ui.sheet = { kind: 'budget', amt: S.budget ? String(S.budget) : '' };
      else if (v === 'limit') ui.sheet = { kind: 'limit', amt: '', cat: 'restaurant' };
      else if (v === 'goal') ui.sheet = { kind: 'goal', amt: '', name: '' };
      else if (v === 'goaladd') ui.sheet = { kind: 'goaladd', i, amt: '' };
      else if (v === 'goaldone') ui.sheet = { kind: 'goaldone', i };
      break;
    }
    case 'editwallet': { const w = v && walletById(v); ui.sheet = { kind: 'wallet', id: v || null, name: w ? w.name : '', open: w ? String(w.open || 0) : '0', kindW: w ? w.kind : 'card' }; break; }
    case 'savewallet': {
      const kind = q.kindW, name = q.name.trim();
      if (!name && kind === 'card') { q.err = t('needName'); full = false; break; }
      const before = snap();
      if (q.id) Object.assign(walletById(q.id), { name, kind, open: r2(num(q.open)) });
      else S.wallets.push({ id: 'w' + Date.now().toString(36), name, kind, open: r2(num(q.open)), hidden: false });
      toast(t('savedT'), before); ui.sheet = { kind: 'wallets' }; break;
    }
    case 'delwallet': {
      const before = snap(), used = S.tx.some(x => x.w === q.id || x.to === q.id) || S.subs.some(s => s.w === q.id);
      if (used) { walletById(q.id).hidden = true; toast(t('walletInUse'), before); }
      else { S.wallets = S.wallets.filter(w => w.id !== q.id); toast(t('deleted'), before); }
      ui.sheet = { kind: 'wallets' }; break;
    }
    case 'unhidewallet': { walletById(q.id).hidden = false; ui.sheet = { kind: 'wallets' }; break; }
    case 'editcat': { const c = v && catById(v); ui.sheet = { kind: 'cat', id: v || null, inc: c ? c.inc : !!el.dataset.inc, name: c ? c.name : '', col: c ? c.col : freeCol(), ic: c ? phOf(c.ic) : 'ph-tag', icq: '' }; break; }
    case 'savecat': {
      const name = q.name.trim(); const c = q.id && catById(q.id);
      if (!name && !(c && D['cat_' + c.id])) { q.err = t('needName'); full = false; break; }
      const before = snap();
      if (c) Object.assign(c, { name, col: q.col, ic: q.ic });
      else S.cats.push({ id: 'c' + Date.now().toString(36), name, col: q.col, ic: q.ic, inc: q.inc, hidden: false });
      toast(t('savedT'), before); ui.sheet = { kind: 'wallets' }; break;
    }
    case 'hidecat': { const before = snap(); catById(q.id).hidden = true; toast(t('savedT'), before); ui.sheet = { kind: 'wallets' }; break; }
    case 'unhidecat': { catById(q.id).hidden = false; ui.sheet = { kind: 'wallets' }; break; }
    case 'saverates': { const before = snap(); for (const c in q.r) { const n = num(q.r[c]); if (n > 0) S.rates[c] = n; } commit(t('savedT'), before); return; }
    case 'savebudget': { const n = num(q.amt); if (!(n > 0)) return; const before = snap(); S.budget = n; commit(t('savedT'), before); return; }
    case 'rmbudget': { const before = snap(); S.budget = 0; commit(t('deleted'), before); return; }
    case 'savelimit': { const n = num(q.amt); if (!(n > 0)) return; const before = snap(); S.limits = S.limits.filter(l => l.cat !== q.cat); S.limits.push({ cat: q.cat, amt: n }); commit(t('savedT'), before); return; }
    case 'rmlimit': { const before = snap(); S.limits.splice(+v, 1); commit(t('deleted'), before); return; }
    case 'savegoal': { const n = num(q.amt); if (!q.name.trim()) { q.err = t('needName'); full = false; break; } if (!(n > 0)) { q.err = t('needAmount'); full = false; break; } const before = snap(); S.goals.push({ id: Date.now(), name: q.name.trim(), target: n, saved: 0 }); commit(t('savedT'), before); return; }
    case 'savegoaladd': { const n = num(q.amt); if (!n) return; const before = snap(); S.goals[q.i].saved = r2(S.goals[q.i].saved + n); commit(t('savedT'), before); return; }
    case 'archgoal': { const before = snap(); S.goals[q.i].archived = true; commit(t('savedT'), before); return; }
    case 'rmgoal': { const before = snap(); S.goals.splice(+v, 1); commit(t('deleted'), before); return; }
    case 'exportgo': {
      const { head, body, name } = exportRows(q.r);
      if (q.f === 'csv') download(new Blob([csvOf(head, body)], { type: 'text/csv;charset=utf-8' }), name + '.csv');
      else download(xlsxOf(head, body, t('sheet')), name + '.xlsx');
      q.done = name + '.' + q.f; full = false; break;
    }
    case 'pickcsv':
      pickFile('.csv,text/csv,text/plain', (text, fname) => {
        const s = ui.sheet; if (!s || s.kind !== 'import') return;
        s.err = ''; s.done = 0; s.p = null; s.file = fname;
        try {
          if (text == null) throw new Error(t('badFile'));
          const p = parseSpendee(text);
          if (!p.rows.length) throw new Error(t('badFile'));
          s.p = p;
          const dw = (visWallets().find(w => w.kind === 'card') || visWallets()[0] || {}).id;
          s.wmap = {}; for (const w of p.wallets) { const m = visWallets().find(x => (x.name || '').toLowerCase() === w.toLowerCase() || (x.kind === 'cash' && /cash|nağd|налич/i.test(w))); s.wmap[w] = m ? m.id : dw; }
          s.cmap = {}; for (const c of p.cats) s.cmap[c.key] = spendeeMatch(c.name, c.type === 'inc');
        } catch (err) { s.err = err.message || t('badFile'); }
        renderSheet();
      });
      return;
    case 'impw': { const [sw2, wid] = v.split('\u0001'); q.wmap[sw2] = wid; full = false; break; }
    case 'importgo': { const before = snap(); const n = doImport(q); toast(t('importedN', { n }), before); q.done = n; q.p = null; render(); return; }
    case 'backup': {
      const d = new Date(); S.lastBackup = TD; persist();
      download(new Blob([JSON.stringify({ app: 'qepik-qurus', saved: d.toISOString(), data: S }, null, 1)], { type: 'application/json' }), `qepik-qurus-backup-${TD}.json`);
      break;
    }
    case 'askrestore': if (S.onboarded && S.tx.length) { ui.sheet = { kind: 'confirm', msg: t('restoreAsk'), act: 'restore', label: t('replace') }; break; }
      // nothing to lose: go straight on to choosing the file
    case 'restore':
      pickFile('.json,application/json', text => {
        try {
          const j = JSON.parse(text); const data = j && j.data ? j.data : j;
          if (!data || !Array.isArray(data.tx) || !Array.isArray(data.wallets)) throw 0;
          const before = snap(); S = upgrade(data); S.onboarded = true; if (Sync) Sync.relink(); ui.sheet = null; ui.page = null; ui.tab = 'home'; toast(t('restored'), before); render();
        } catch (err) { alert(t('badFile')); }
      });
      return;
    case 'erase': if (Sync) Sync.beforeErase(); { const l = S.lang; S = blank(l); ui.sheet = null; ui.page = null; ui.tab = 'home'; ui.toast = null; } break;
    // Restore and Erase replace data, so they ask first, inside the page.
    case 'askerase': ui.sheet = { kind: 'confirm', msg: t('eraseAsk'), act: 'erase', label: t('erase') }; break;
    case 'install': if (installEvt) { installEvt.prompt(); installEvt = null; } break;
    case 'onbcard': ui.onb.cards.push({ name: '', bal: '' }); break;
    case 'onbstart': finishOnboarding(); break;
    case 'sample': { const l = S.lang; S = sampleState(); S.lang = l; ui.tab = 'home'; ui.page = null; ui.rep = { mode: 'month', a: TD }; break; }
    case 'startown': { const l = S.lang; S = blank(l); ui.onb = null; ui.sheet = null; ui.page = null; scrollTop(); break; }
    case 'rmode': if (ui.rep.mode === v) return; repAnimFrom(0); ui.rep.mode = v; ui.rep.day = null; ui.rep.sel = null; break;
    case 'rnav': repAnimFrom(+v); ui.rep.a = shift(ui.rep.mode, ui.rep.a, +v); if (ui.rep.a > TD) ui.rep.a = TD; ui.rep.day = null; ui.rep.sel = null; ui.rep.place = null; break;
    case 'rsel': selectCat(v, !!el.closest('svg')); return;
    case 'rpick': pickDay(v); return;
    case 'rdayclr': { ui.rep.day = null; document.querySelectorAll('#bars .bar.sel').forEach(b => b.classList.remove('sel')); const sc = document.getElementById('scrub'); if (sc) { sc.innerHTML = scrubHTML(); sc.classList.remove('on'); } updateSum(); return; }
    case 'rplace': { ui.rep.place = ui.rep.place === v ? null : v; updatePlaces(); return; }
    case 'rday': ui.rep = { mode: 'day', a: v }; scrollTop(); break;
    case 'undo': if (ui.toast && ui.toast.undo) { S = JSON.parse(ui.toast.undo); ui.toast = null; if (ui.sheet && !['wallets', 'wallet', 'cat'].includes(ui.sheet.kind)) ui.sheet = null; else if (ui.sheet) ui.sheet = { kind: 'wallets' }; } break;
    default: if (Sync) Sync.act(a); return;
  }
  if (full) render(); else renderSheet();
  // Keep keyboard focus on the control that was used.
  const [fa, fv] = fk.split('|');
  const sel = `[data-act="${fa}"]` + (fv ? `[data-v="${CSS.escape(fv)}"]` : '');
  const again = document.querySelector('#ov ' + sel) || (full ? document.querySelector('#app ' + sel) : null);
  if (again && (document.activeElement === document.body || !document.activeElement)) again.focus({ preventScroll: true });
});
document.addEventListener('input', e => {
  const el = e.target;
  if (el.id === 'f-icq' && ui.sheet) { ui.sheet.icq = el.value; filterIcons(); return; }
  if (el.id === 'rq' && ui.sheet) { ui.sheet.rq = el.value; document.getElementById('rl').innerHTML = ruleRows(el.value); return; }
  if (el.id === 'q') { ui.f.q = el.value; document.getElementById('txl').innerHTML = txList(); return; }
  if (el.dataset.ob && ui.onb) { const i = +el.dataset.i; if (el.dataset.ob === 'cash') ui.onb.cash = el.value; else ui.onb.cards[i][el.dataset.ob] = el.value; return; }
  const q = ui.sheet; if (!q) return;
  if (el.dataset.rate) { q.r[el.dataset.rate] = el.value; return; }
  if (el.dataset.sp) { q.sp[+el.dataset.sp][el.dataset.k] = el.value; if (el.dataset.k === 'a') spLive(q); return; }
  if (el.dataset.in) {
    q[el.dataset.in] = el.value;
    // A new subscription takes its category from the name (Azercell → Bills) until one is picked.
    if (q.kind === 'sub' && el.dataset.in === 'name' && !q.catPicked) { const c = suggestCat(el.value, false); if (c && c !== q.cat) { q.cat = c; renderSheet(); const n = document.getElementById('f-n'); if (n) { n.focus(); n.setSelectionRange(n.value.length, n.value.length); } } }
    if (el.dataset.in === 'azn') { const pl = el.parentNode.querySelector('.pill'); if (pl) pl.hidden = !!el.value; }
    if (el.dataset.in === 'azn' || el.dataset.in === 'amt') spLive(q);
    if (q.kind === 'add' && el.dataset.in === 'note' && !q.catPicked && q.type !== 'tr') {
      const s = suggestCat(el.value, q.type === 'inc');
      clearTimeout(aiTimer);
      if (s && (s !== q.cat || q.aiCat)) { q.cat = s; q.autoCat = true; q.aiCat = false; const cw = document.getElementById('catwrap'); if (cw) cw.innerHTML = catChips(q, q.type); }
      else if (!s && q.autoCat) { q.autoCat = false; q.aiCat = false; const cw = document.getElementById('catwrap'); if (cw) cw.innerHTML = catChips(q, q.type); }
      else if (q.autoCat) { const gl = document.querySelector('#catwrap .guess span'); if (gl) gl.textContent = t('guessed', { m: el.value.trim() }); }
      if (!s) aiAddGuess(q);
    }
  }
});
document.addEventListener('change', e => {
  if (e.target.id === 'fcat') { ui.f.cat = e.target.value || undefined; if (!ui.f.cat) { delete ui.f.d1; delete ui.f.d2; } render(); return; }
  const el = e.target, q = ui.sheet; if (!q) return;
  if (el.dataset.spw) { q.sp[+el.dataset.spw].w = el.value; return; }
  if (el.dataset.impcat) { q.cmap[el.dataset.impcat] = el.value; return; }
  if (el.dataset.in) { q[el.dataset.in] = el.value; if (el.dataset.in === 'd' && el.value) { if (el.value > TD) q.d = TD; renderSheet(); } }
});
document.addEventListener('keydown', e => {
  if (!ui.sheet) {
    if (e.key === 'Escape' && ui.addMenu) { ui.addMenu = false; render(); return; }
    if (e.key === 'Escape' && ui.txMenu) { ui.txMenu = null; render(); return; }
    // On a computer, N opens Quick Add (when not typing somewhere).
    if ((e.key === 'n' || e.key === 'N') && S.onboarded && !e.metaKey && !e.ctrlKey && !e.altKey && !/INPUT|SELECT|TEXTAREA/.test(e.target.tagName)) {
      e.preventDefault(); ui.addMenu = false; openAdd(); render();
    }
    return;
  }
  if (e.key === 'Escape') { ui.sheet = null; renderSheet(); return; }
  if (ui.sheet.kind === 'add' && !/INPUT|SELECT|TEXTAREA/.test(e.target.tagName) && !e.metaKey && !e.ctrlKey) {
    const k = e.key === 'Backspace' ? 'del' : e.key === ',' ? '.' : e.key;
    if (/^[0-9.]$/.test(k) || k === 'del') { e.preventDefault(); const b = document.querySelector(`#ov [data-act="key"][data-v="${k}"]`); if (b) b.click(); }
    if (e.key === 'Enter') { const b = document.querySelector('#ov [data-act="saveadd"]'); if (b && !b.disabled) { e.preventDefault(); b.click(); } }
  }
});
// The large title gives way to a small bar at the top once the page scrolls, as on iPhone.
const onScroll = () => document.body.classList.toggle('scrolled', window.scrollY > 44);
window.addEventListener('scroll', onScroll, { passive: true });
// Reports: swipe left or right to move between periods.
// Dragging on the bar chart picks days instead (see below). The page follows the finger a little.
let swX = null, swY = 0, swLock = 0;
const repBody = () => document.getElementById('repbody');
document.addEventListener('touchstart', e => { swX = ui.tab === 'reports' && !ui.page && !ui.sheet && e.touches.length === 1 && !e.target.closest('#bars') ? e.touches[0].clientX : null; swY = e.touches[0].clientY; swLock = 0; }, { passive: true });
document.addEventListener('touchmove', e => {
  if (swX === null || e.touches.length !== 1) return;
  const dx = e.touches[0].clientX - swX, dy = e.touches[0].clientY - swY;
  if (!swLock && (Math.abs(dx) > 10 || Math.abs(dy) > 10)) swLock = Math.abs(dx) > Math.abs(dy) * 1.5 ? 1 : -1;
  const b = repBody(); if (swLock === 1 && b && !RM()) { b.style.transition = 'none'; b.style.transform = `translateX(${dx * 0.35}px)`; b.style.opacity = String(1 - Math.min(0.4, Math.abs(dx) / 600)); }
}, { passive: true });
document.addEventListener('touchend', e => {
  if (swX === null) return; const tc = e.changedTouches[0], dx = tc.clientX - swX, dy = tc.clientY - swY; swX = null;
  const b = repBody(); if (b) { b.style.transition = ''; b.style.transform = ''; b.style.opacity = ''; }
  if (swLock !== 1 || Math.abs(dx) < 60 || Math.abs(dy) > 60) return;
  const nb = document.querySelector(`#app [data-act="rnav"][data-v="${dx < 0 ? 1 : -1}"]`); if (nb && !nb.disabled) nb.click();
}, { passive: true });
// Reports bar chart: press and drag across the bars to read each day; the read-out stays after lifting.
let scrubbing = false;
function scrubAt(x) {
  const b = document.getElementById('bars'); if (!b) return;
  const r = b.getBoundingClientRect(), n = b.children.length; if (!n || !r.width) return;
  const i = Math.max(0, Math.min(n - 1, Math.floor((x - r.left) / r.width * n)));
  pickDay(b.children[i].dataset.v);
}
document.addEventListener('pointerdown', e => { const b = e.target.closest('#bars'); if (!b || e.button > 0) return; scrubbing = true; try { b.setPointerCapture(e.pointerId); } catch (err) {} scrubAt(e.clientX); });
document.addEventListener('pointermove', e => { if (scrubbing) scrubAt(e.clientX); });
['pointerup', 'pointercancel', 'lostpointercapture'].forEach(n => document.addEventListener(n, () => { scrubbing = false; }));
// Arrow keys move along the bars once one has focus.
document.addEventListener('keydown', e => {
  const bar = e.target.closest && e.target.closest('#bars .bar'); if (!bar || (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight')) return;
  let n = e.key === 'ArrowLeft' ? bar.previousElementSibling : bar.nextElementSibling;
  while (n && n.disabled) n = null;
  if (n) { e.preventDefault(); n.focus(); pickDay(n.dataset.v); }
});
// Phones: tapping outside a text field, or scrolling, closes the keyboard.
const typing = () => { const a = document.activeElement; return a && (a.tagName === 'TEXTAREA' || (a.tagName === 'INPUT' && !/^(checkbox|radio|button|range|file)$/.test(a.type))) ? a : null; };
document.addEventListener('click', e => { const a = typing(); if (a && !e.target.closest('input,textarea,select,label')) a.blur(); });
document.addEventListener('touchmove', e => { const a = typing(); if (a && e.touches.length === 1 && Math.abs(e.touches[0].clientY - swY) > 12 && !e.target.closest('input,textarea')) a.blur(); }, { passive: true });
// Coming back to the app on a new day moves "today" forward.
document.addEventListener('visibilitychange', () => { if (!document.hidden) { const before = TD; refreshToday(); if (TD !== before && !ui.sheet) render(); } });
window.addEventListener('storage', e => { if (e.key === KEY && e.newValue) { try { S = upgrade(JSON.parse(e.newValue)); if (!ui.sheet) render(); } catch (err) {} } });

if (window.QQSync) Sync = window.QQSync({
  D, t, esc, loc, BASE_CATS, blank,
  today: () => TD,
  get: () => S,
  set: s => { S = upgrade(s); },
  save: persist,
  toast: msg => toast(msg),
  // After a sync: redraw, unless the person is in the middle of something (an open sheet).
  refresh: soft => { if (soft && ui.tab !== 'settings') return; if (!ui.sheet) render(); },
});
render();
// On the 1st (to the 3rd), the first time the app opens, show last month's summary once.
function offerSummary() {
  const ym = S.onboarded && !ui.sheet ? readyMonth() : null;
  if (!ym || S.sumShown === ym) return;
  S.sumShown = ym; persist(); ui.sheet = { kind: 'summary', ym }; renderSheet();
}
offerSummary();
// The "Add" shortcut on the app icon (Android: touch and hold the icon) opens Quick Add straight away.
if (/[?&]add=1/.test(location.search) && S.onboarded) { history.replaceState(null, '', location.pathname); openAdd(); }
document.addEventListener('visibilitychange', () => { if (!document.hidden) offerSummary(); });
if ('serviceWorker' in navigator && location.protocol === 'https:') navigator.serviceWorker.register('sw.js').catch(() => {});
})();
