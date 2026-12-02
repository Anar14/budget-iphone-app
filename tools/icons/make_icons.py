"""Builds the category icon set for the website and the iPhone app from the same SVG files.

Icons: Phosphor Icons, "fill" weight (MIT licence, see fill/LICENSE.txt).
Run from the repository root:  python3 tools/icons/make_icons.py
It writes:
  web/category-icons.js                         drawings, groups and search words for the website
  App/Assets.xcassets/CategoryIcons/*.imageset  the same drawings as vector images for the iPhone app
  App/Data/CategoryIcons.swift                  groups and search words for the iPhone app
"""
import json, os, re, shutil

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HERE = os.path.join(ROOT, 'tools', 'icons')

# Group names: (en, az, ru)
GROUPS = {
    'Food & drink': ('Food & drink', 'Yemək və içki', 'Еда и напитки'),
    'Shopping': ('Shopping', 'Alış-veriş', 'Покупки'),
    'Transport': ('Transport', 'Nəqliyyat', 'Транспорт'),
    'Home & bills': ('Home & bills', 'Ev və kommunal', 'Дом и счета'),
    'Health & beauty': ('Health & beauty', 'Sağlamlıq və gözəllik', 'Здоровье и красота'),
    'Fun & hobbies': ('Fun & hobbies', 'Əyləncə və hobbi', 'Досуг и хобби'),
    'Family & life': ('Family & life', 'Ailə və həyat', 'Семья и жизнь'),
    'Money': ('Money', 'Pul', 'Деньги'),
    'Other': ('Other', 'Digər', 'Другое'),
}

# Search words besides the English name: "az words | ru words"
WORDS = {
    'fork-knife': 'restoran yemək nahar şam | ресторан еда обед ужин',
    'coffee': 'qəhvə kafe çay | кофе кафе чай',
    'hamburger': 'burger fastfud | бургер фастфуд',
    'pizza': 'pizza | пицца',
    'wine': 'şərab içki | вино напитки',
    'beer-stein': 'pivə bar | пиво бар',
    'cooking-pot': 'qazan bişirmək mətbəx | кастрюля готовка кухня',
    'bowl-food': 'kasa yemək şorba | тарелка еда суп',
    'ice-cream': 'dondurma şirniyyat | мороженое сладкое',
    'cake': 'tort ad günü şirniyyat | торт день рождения сладкое',
    'carrot': 'tərəvəz bazar ərzaq | овощи рынок продукты',
    'orange-slice': 'meyvə portağal | фрукты апельсин',
    'cookie': 'peçenye şirniyyat | печенье сладкое',
    'champagne': 'şampan bayram | шампанское праздник',
    'martini': 'kokteyl bar | коктейль бар',
    'shopping-cart': 'səbət ərzaq market | корзина продукты магазин',
    'shopping-bag': 'çanta alış-veriş | пакет покупки',
    'basket': 'səbət bazar | корзина рынок',
    'storefront': 'mağaza dükan | магазин лавка',
    'tag': 'etiket endirim | ярлык скидка',
    't-shirt': 'paltar geyim köynək | одежда футболка',
    'dress': 'don geyim | платье одежда',
    'sneaker': 'ayaqqabı idman | обувь кроссовки',
    'handbag': 'çanta aksesuar | сумка аксессуары',
    'eyeglasses': 'eynək optika | очки оптика',
    'watch': 'saat | часы',
    'diamond': 'zinət brilyant | украшения бриллиант',
    'gift': 'hədiyyə | подарок',
    'package': 'bağlama çatdırılma poçt | посылка доставка почта',
    'barcode': 'barkod məhsul | штрихкод товар',
    'bus': 'avtobus ictimai nəqliyyat | автобус общественный транспорт',
    'car': 'avtomobil maşın | машина автомобиль',
    'taxi': 'taksi bolt uber | такси',
    'gas-pump': 'benzin yanacaq | бензин топливо заправка',
    'train': 'qatar metro | поезд метро',
    'airplane': 'təyyarə səyahət uçuş | самолёт путешествие перелёт',
    'bicycle': 'velosiped | велосипед',
    'motorcycle': 'motosiklet | мотоцикл',
    'scooter': 'skuter samokat | самокат',
    'boat': 'gəmi qayıq | лодка корабль',
    'tram': 'tramvay | трамвай',
    'road-horizon': 'yol səfər | дорога поездка',
    'map-pin': 'yer xəritə | место карта',
    'suitcase': 'çamadan səyahət | чемодан путешествие',
    'car-battery': 'avtomobil təmir servis | автосервис ремонт аккумулятор',
    'house': 'ev kirayə mənzil | дом аренда квартира',
    'lightning': 'işıq elektrik kommunal | свет электричество коммунальные',
    'drop': 'su kommunal | вода коммунальные',
    'flame': 'qaz kommunal | газ коммунальные',
    'wifi-high': 'internet wifi | интернет',
    'phone': 'telefon zəng | телефон звонки',
    'device-mobile': 'mobil telefon balans | мобильный телефон баланс',
    'television': 'televizor | телевизор',
    'couch': 'mebel divan | мебель диван',
    'bed': 'çarpayı mebel otel | кровать мебель отель',
    'wrench': 'təmir usta | ремонт мастер',
    'hammer': 'təmir alət | ремонт инструмент',
    'broom': 'təmizlik | уборка',
    'washing-machine': 'paltaryuyan camaşır | стиральная машина стирка',
    'key': 'açar kirayə | ключ аренда',
    'plug': 'elektrik | электричество розетка',
    'thermometer': 'istilik kondisioner | отопление температура',
    'heart': 'sağlamlıq sevgi | здоровье любовь',
    'heartbeat': 'sağlamlıq həkim | здоровье врач',
    'first-aid-kit': 'aptek tibb | аптечка медицина',
    'pill': 'dərman aptek | лекарства аптека',
    'tooth': 'diş həkimi stomatoloq | зубы стоматолог',
    'stethoscope': 'həkim klinika | врач клиника',
    'barbell': 'idman zal | спорт зал фитнес',
    'person-simple-run': 'qaçış idman | бег спорт',
    'sparkle': 'gözəllik kosmetika | красота косметика',
    'scissors': 'bərbər salon | парикмахер салон',
    'eye': 'göz optika | глаза оптика',
    'hand-soap': 'gigiyena təmizlik | гигиена мыло',
    'game-controller': 'oyun | игры',
    'film-slate': 'kino film | кино фильм',
    'music-notes': 'musiqi konsert | музыка концерт',
    'ticket': 'bilet tədbir | билет мероприятие',
    'popcorn': 'kino popkorn | кино попкорн',
    'headphones': 'qulaqlıq musiqi | наушники музыка',
    'book-open': 'kitab təhsil | книги образование',
    'palette': 'rəsm incəsənət | рисование искусство',
    'camera': 'foto kamera | фото камера',
    'guitar': 'gitara musiqi | гитара музыка',
    'soccer-ball': 'futbol idman | футбол спорт',
    'puzzle-piece': 'oyuncaq hobbi | игрушки хобби',
    'confetti': 'bayram şənlik | праздник вечеринка',
    'baby': 'uşaq körpə | ребёнок малыш дети',
    'student': 'tələbə məktəb | ученик школа',
    'graduation-cap': 'təhsil universitet kurs | образование университет курсы',
    'users': 'ailə dostlar | семья друзья',
    'paw-print': 'ev heyvanı | питомцы животные',
    'dog': 'it ev heyvanı | собака питомец',
    'cat': 'pişik ev heyvanı | кошка питомец',
    'flower': 'gül çiçək | цветы',
    'plant': 'bitki bağ | растения сад',
    'tree': 'ağac təbiət | дерево природа',
    'mosque': 'məscid sədəqə | мечеть пожертвование',
    'cigarette': 'siqaret | сигареты',
    'hand-heart': 'xeyriyyə sədəqə | благотворительность пожертвование',
    'money': 'nağd pul | наличные деньги',
    'wallet': 'pul kisəsi | кошелёк',
    'credit-card': 'kart bank | карта банк',
    'bank': 'bank kredit | банк кредит',
    'piggy-bank': 'yığım əmanət | сбережения копилка',
    'coins': 'qəpik pul | монеты деньги',
    'receipt': 'çek qəbz | чек квитанция',
    'percent': 'faiz komissiya | процент комиссия',
    'chart-line-up': 'investisiya | инвестиции',
    'hand-coins': 'borc ödəniş | долг платёж',
    'currency-circle-dollar': 'dollar valyuta | доллар валюта',
    'arrow-down': 'gəlir maaş | доход зарплата',
    'arrows-left-right': 'köçürmə | перевод',
    'repeat': 'abunə | подписка',
    'briefcase': 'iş maaş | работа зарплата',
    'invoice': 'hesab faktura | счёт',
    'scales': 'vergi hüquq | налоги юрист',
    'shield-check': 'sığorta | страховка',
    'dots-three': 'digər | другое',
    'globe': 'dünya səyahət | мир путешествие',
    'laptop': 'kompüter texnika | компьютер техника',
    'cloud': 'bulud xidmət | облако сервис',
    'calendar': 'təqvim | календарь',
    'star': 'ulduz sevimli | звезда избранное',
    'smiley': 'şəxsi | личное',
    'lock': 'kilid təhlükəsizlik | замок безопасность',
}

# Old icon names, from the earlier drawings (website) and SF Symbols (iPhone), and the icon each becomes.
FROM_WEB = {'tag': 'tag', 'rest': 'fork-knife', 'groc': 'shopping-cart', 'bus': 'bus', 'car': 'car', 'bag': 'shopping-bag',
            'home': 'house', 'bolt': 'lightning', 'rep': 'repeat', 'heart': 'heart', 'play': 'film-slate', 'globe': 'globe',
            'book': 'book-open', 'gift': 'gift', 'pct': 'percent', 'cup': 'coffee', 'shirt': 't-shirt', 'plane': 'airplane',
            'dumb': 'barbell', 'paw': 'paw-print', 'kid': 'baby', 'phone': 'device-mobile', 'card': 'credit-card',
            'cash': 'money', 'inc': 'arrow-down', 'dots': 'dots-three'}
FROM_SF = {'tag': 'tag', 'fork.knife': 'fork-knife', 'cart': 'shopping-cart', 'cart.fill': 'shopping-cart', 'bus': 'bus',
           'bus.fill': 'bus', 'car': 'car', 'car.fill': 'car', 'bag': 'shopping-bag', 'bag.fill': 'shopping-bag',
           'house': 'house', 'house.fill': 'house', 'bolt': 'lightning', 'bolt.fill': 'lightning',
           'arrow.triangle.2.circlepath': 'repeat', 'heart': 'heart', 'heart.fill': 'heart', 'play': 'film-slate',
           'play.fill': 'film-slate', 'globe': 'globe', 'airplane': 'airplane', 'book': 'book-open', 'book.fill': 'book-open',
           'gift': 'gift', 'gift.fill': 'gift', 'percent': 'percent', 'ellipsis': 'dots-three', 'pawprint': 'paw-print',
           'figure.and.child.holdinghands': 'baby', 'tshirt': 't-shirt', 'wrench': 'wrench', 'cup.and.saucer': 'coffee',
           'dumbbell': 'barbell', 'graduationcap': 'graduation-cap', 'stethoscope': 'stethoscope', 'creditcard': 'credit-card',
           'arrow.down.to.line': 'arrow-down', 'arrow.uturn.backward': 'arrows-left-right'}


def main():
    groups = json.load(open(os.path.join(HERE, 'groups.json')))
    names = [n for _, ns in groups for n in ns]
    missing = [n for n in names if n not in WORDS]
    assert not missing, missing
    for m in (FROM_WEB, FROM_SF):
        assert all(v in names for v in m.values()), [v for v in m.values() if v not in names]

    # Website
    paths = {}
    for n in names:
        svg = open(os.path.join(HERE, 'fill', n + '.svg')).read()
        inner = re.sub(r'^<svg[^>]*>|</svg>\s*$', '', svg.strip())
        paths[n] = inner.replace('<rect width="256" height="256" fill="none"/>', '')
    data = {
        'paths': paths,
        'groups': [[GROUPS[g], ns] for g, ns in groups],
        'words': {n: WORDS[n] for n in names},
        'fromOld': FROM_WEB,
    }
    with open(os.path.join(ROOT, 'web', 'category-icons.js'), 'w') as f:
        f.write('// Generated by tools/icons/make_icons.py. Phosphor Icons (fill), MIT licence.\n')
        f.write('window.CATICONS = ' + json.dumps(data, ensure_ascii=False, separators=(',', ':')) + ';\n')

    # iPhone: one vector image set per icon, drawn as a template so it takes the tile's colour.
    out = os.path.join(ROOT, 'App', 'Assets.xcassets', 'CategoryIcons')
    if os.path.isdir(out):
        shutil.rmtree(out)
    os.makedirs(out)
    with open(os.path.join(out, 'Contents.json'), 'w') as f:
        json.dump({'info': {'author': 'xcode', 'version': 1}, 'properties': {'provides-namespace': False}}, f, indent=2)
    for n in names:
        d = os.path.join(out, 'ph-' + n + '.imageset')
        os.makedirs(d)
        shutil.copy(os.path.join(HERE, 'fill', n + '.svg'), os.path.join(d, n + '.svg'))
        with open(os.path.join(d, 'Contents.json'), 'w') as f:
            json.dump({'images': [{'filename': n + '.svg', 'idiom': 'universal'}],
                       'info': {'author': 'xcode', 'version': 1},
                       'properties': {'preserves-vector-representation': True, 'template-rendering-intent': 'template'}},
                      f, indent=2)

    def s(x):
        return json.dumps(x, ensure_ascii=False)
    lines = ['// Generated by tools/icons/make_icons.py. Do not edit by hand.',
             '// Phosphor Icons (fill), MIT licence. The drawings are in Assets.xcassets/CategoryIcons as "ph-<name>".',
             '',
             'enum CategoryIcons {',
             '    struct Group {',
             '        let names: (en: String, az: String, ru: String)',
             '        let icons: [String]',
             '    }',
             '',
             '    static let groups: [Group] = [']
    for g, ns in groups:
        en, az, ru = GROUPS[g]
        lines.append(f'        Group(names: ({s(en)}, {s(az)}, {s(ru)}), icons: [{", ".join(s("ph-" + n) for n in ns)}]),')
    lines += ['    ]', '', '    /// Search words besides the English name, in Azerbaijani and Russian.',
              '    static let words: [String: String] = [']
    for n in names:
        lines.append(f'        {s("ph-" + n)}: {s(WORDS[n])},')
    lines += ['    ]', '', '    /// SF Symbols used before, and the icon each becomes.', '    static let fromSymbol: [String: String] = [']
    for k, v in FROM_SF.items():
        lines.append(f'        {s(k)}: {s("ph-" + v)},')
    lines += ['    ]', '}', '']
    with open(os.path.join(ROOT, 'App', 'Data', 'CategoryIcons.swift'), 'w') as f:
        f.write('\n'.join(lines))
    print(len(names), 'icons')


if __name__ == '__main__':
    main()
