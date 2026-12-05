#!/usr/bin/env python3
"""Shops and services in Azerbaijan (and common online ones), and the built-in category each goes to.

A payment's shop name ("AZPETROL 123 BAKU", "Bravo Supermarket #12") is matched against these words
when the person hasn't taught the app a rule for that shop yet. Rules the person taught always win.

How matching works (same on iPhone and website):
- The shop name is simplified: lower case, no accents, ə→e, ı→i, digits dropped, words like
  "llc", "mmc", "baku", "market", "store" removed, first three words kept.
- Words match whole words of the name: "metro" matches "Metro" but not "Metropol", "oba" matches "Oba"
  but not "Obama". Two kinds of endings are still allowed: a common Azerbaijani/Russian ending on a word
  of 4+ letters ("aptek" in "aptekler", "bazar" in "bazarliq"), and anything after a word of 7+ letters
  ("azpetrol" in "azpetrolstation"). Longer words are tried first, so "bolt food" beats "bolt".
- Plain "apple" is not in the list: an Apple Store purchase isn't a subscription. Only App Store bills
  ("APPLE.COM/BILL") and named Apple services are.

Run:  python3 tools/merchants.py
Writes BudgetKit/Sources/BudgetKit/MerchantList.generated.swift and web/merchants.js.
"""
import json, os, re, sys, unicodedata

# category key (iPhone) -> words. Keys are the built-in categories.
M = {
"groceries": """
bravo, araz, araz supermarket, bazarstore, bazar store, oba, neptun, rahat, almarket, al market, spar,
grandmart, grand mart, carrefour, favorit, fresco, tamstore, supermarket, supermarketi, hypermarket,
minimarket, erzaq, meyve, terevez, qassab, qessab, et dukani, sud,
bazar, yasil bazar, teze bazar, gross, ekomarket, organic, продукты, супермаркет
""",
"restaurant": """
wolt, bolt food, yango eats, mcdonald, mcdonalds, kfc, burger king, burger, hardee, hardees, popeyes,
starbucks, costa coffee, gloria jeans, coffeemania, coffee moffie, coffee, kofe, cafe, caffe, kafe, café,
restoran, restaurant, ресторан, кафе, bistro, brasserie, pub, lounge, grill, steak, steakhouse, kitchen,
sushi, doner, döner, kebab, kabab, shaurma, sawarma, shawarma, pide, lahmacun, lavash, pizza, pizzeria,
pizza hut, papa john, papa johns, dominos, domino, mado, chayxana, cayxana, çayxana,
teahouse, yemekxana, shirniyyat, sirniyyat, dessert, icecream, dondurma,
baskin robbins, cinnabon, dunkin, cafe city, chocolate, food court, foodcourt
""",
"publicTransport": """
metro, bakikart, bakucard, ayna, bakubus,
baku bus, avtobus, autobus, bus, ady, railway, demiryolu, demir yolu, dəmir yolu, train, qatar, scooter, transport, neqliyyat, nəqliyyat
""",
"car": """
azpetrol, socar, socar petroleum, lukoil, ist petrol, istpetrol, petrol, petroleum, benzin, yanacaq,
fuel, gas station, aqs, azs, азс, бензин, cng, metan, parking, azparking, parkovka, dayanacaq,
avtoyuma, avto yuma, moyka, car wash, carwash, avtoservis, autoservice, auto service, car service,
shinservis, shin servis, teker, ehtiyat hisse, ehtiyat hisseleri, avtozapchast, zapchast, autoparts,
auto parts, yol polisi, dyp, texbaxis, texniki baxis, avto, auto
""",
"subscriptions": """
netflix, spotify, apple bill, apple services, apple music, apple tv, apple one, apple arcade, itunes, icloud, claude, anthropic, openai, chatgpt,
youtube, youtube premium, google, google play, google one, disney, hbo, hbo max, prime video, amazon prime,
megogo, ivi, okko, kinopoisk, yandex plus, microsoft, office, xbox game pass, adobe, canva, notion,
github, dropbox, linkedin, patreon, telegram, telegram premium, zoom, figma, 1password, nordvpn,
expressvpn, vpn, chess com, deezer, tidal, audible, kindle unlimited, playstation plus, ps plus
""",
"bills": """
azerisiq, azerishiq, azeriqaz, azerigaz, azersu, aile,
kommunal, communal, kommunal xidmet, emanat, e manat, million, milli on, millikart, mtk, menzil
""",
"health": """
aptek, apteka, аптека, pharm, pharma, pharmacy, zeytun, zeytun aptek, buta aptek, clinic, klinika,
клиника, medical, medikal, medicus, mediclub, medera, bona dea, referans, lab, laboratoriya, hospital,
xestexana, xəstəxana, stomatologiya, stomatoloq, dental, dent, dis hekimi, optika, optic, optics,
eynek
""",
"shopping": """
trendyol, aliexpress, amazon, temu, shein, ebay, kontakt, kontakt home, irshad, irshad electronics,
baku electronics, optimal, optimal electronics, soliton, umico, birmarket, mall,
park bulvar, deniz mall, ganjlik mall, gencllik mall, sevinc, samsung, xiaomi
""",
"home": """
embawood, ikea, mebel, мебель, furniture, english home, madame coco, karaca, pasabahce, jumbo,
evim, ev esyalari, ev eşyaları, tekstil, home decor, decor, laminat, tikinti, stroy, строй, xozmag,
temir, təmir, boya, santexnika, elektrik mallari, leroy, bauhaus, koctas
""",
"entertainment": """
park cinema, cinemaplus, cinema plus, cinema, kino, kinoteatr, teatr, theatre, theater, filarmoniya,
konsert, concert, iticket, i ticket, tickets, bilet, steam, playstation, xbox, nintendo, epic games,
riot, pubg, bowling, bouling, aquapark, akvapark, attraction, luna park, museum, muzey, sergi,
quest, escape room, karaoke, billiard, bilyard, club, gece klubu, casino, bet, mostbet, topaz, melbet
""",
"travel": """
azal, azerbaijan airlines, buta airways, booking, airbnb, agoda, expedia, hotels com, trip com,
skyscanner, aviasales, hotel, otel, hostel, гостиница, отель, resort, turkish airlines, pegasus,
flydubai, fly dubai, air arabia, airarabia, wizz, wizzair, qatar airways, emirates, aeroflot,
lufthansa, airport, aeroport, duty free, dutyfree, gabala, qabala, tufandag, shahdag, şahdağ, naftalan
""",
"education": """
udemy, coursera, edx, skillshare, duolingo, ali and nino, libraff, kitab, kitabevi, book, bookstore,
books, university, universitet, academy, akademiya, school, mekteb, məktəb, kurs, kurslari, course,
courses, training, telim, təlim, repetitor, ielts, toefl, british council, kanselyariya, dəftərxana,
deftərxana, defterxana
""",
"gifts": """
flower, flowers, florist, gul, gül, guller, cicek, çiçək, gift, hediyye, hədiyyə, souvenir, suvenir
""",
"taxi": """
bolt, uber, yango, taxi, taksi, такси, 189 taxi, ekonom taxi, maxim taxi, ride, cab
""",
"mobileInternet": """
azercell, bakcell, nar mobile, narmobile, naxtel, citynet, aztelekom, baktelekom, baku telecom, katv,
ultel, azeronline, uninet, sazz, internet, telefon balans, mobil balans, mobile balance, wifi, fiber
""",
"clothing": """
lc waikiki, waikiki, zara, mango, bershka, pull bear, stradivarius, massimo dutti, oysho, defacto, koton,
colin, colins, mavi, adidas, nike, puma, new balance, skechers, new yorker, hm, flo, ipekyol, boyner,
beymen, ayaqqabi, geyim, butik, boutique, outlet, tommy hilfiger, calvin klein, lacoste, us polo,
levis, gap, marks spencer, uniqlo, intimissimi, calzedonia, victoria secret, network, ramsey, damat
""",
"beauty": """
sephora, l occitane, gold apple, rive gauche, flormar, golden rose, watsons, kosmetika, parfum,
parfumeriya, spa, massage, masaj, barber, barbershop, berber, bərbər, berberxana, beauty,
beauty salon, gozellik, gözəllik, gozellik salonu, manikur, manikür, nail, nails, kirpik, brow,
kosmetoloq, kosmetologiya, epilyasiya, lazer epilyasiya, solarium, hair, hairdresser, парикмахерская
""",
"sport": """
fitness, gym, sport club, sportclub, idman, idman zali, yoga, pilates, crossfit, boxing, boks, karate,
gures, hovuz, swimming pool, decathlon, sportmaster, sport shop, sportshop, world class, gold gym,
golds gym, fitnes, trener, тренажерный, фитнес
""",
"kids": """
kiddy, mothercare, uşaq, usaq, usaq dunyasi, uşaq dünyası, oyuncaq, toys, toyzz, toys r us, bebek,
baby, babyshop, pampers, bağça, bagca, kindergarten, детский мир, детский, игрушки, kidzania, cocuk
""",
"pets": """
pet shop, petshop, pet, zoo, zoomagazin, zoo magazin, vet, veterinar, baytar, vet klinika, royal canin,
whiskas, pedigree, pet food, зоомагазин, ветеринар
""",
"bakery": """
bakery, pekarnya, пекарня, выпечка, хлеб, patisserie, paul, entree, simit sarayi, simit, chorek, corek,
çörək, cörekxana, çörəkxana, corekxana, tendir, təndir, kulche, kökə, koke, bulochnaya, булочная,
boulangerie, bakehouse, firin, fırın, pide salonu
""",
"bankFees": """
komissiya, commission, bank fee, service fee, kart haqqi, illik xidmet, annual fee
""",
}

STOP = {"llc", "mmc", "ltd", "inc", "ojsc", "asc", "qsc", "co", "the", "baku", "baki", "az", "aze",
        "azerbaijan", "www", "com", "store", "shop", "magaza", "market"}

def mkey(s: str) -> str:
    """Same as MerchantNormalizer.key (Swift) and mkey (web)."""
    f = s.lower().replace("ə", "e").replace("ı", "i")
    f = unicodedata.normalize("NFD", f)
    f = "".join(ch for ch in f if unicodedata.category(ch) != "Mn")
    f = re.sub(r"\d", "", f)
    f = "".join(ch if (ch.isalpha() or ch == " ") else " " for ch in f)
    words = [w for w in f.split(" ") if w and w not in STOP]
    return " ".join(words[:3])

WEB_KEYS = {"publicTransport": "transport", "subscriptions": "subs", "entertainment": "fun",
            "education": "edu", "bankFees": "fees"}

def build():
    seen, errors = {}, []
    for cat, text in M.items():
        for raw in text.replace("\n", " ").split(","):
            raw = raw.strip()
            if not raw:
                continue
            k = mkey(raw)
            if len(k) < 2:
                errors.append(f"'{raw}' ({cat}) is empty or too short after simplifying: '{k}'")
                continue
            if k in seen and seen[k] != cat:
                errors.append(f"'{raw}' is in both {seen[k]} and {cat}")
            seen[k] = cat
    # Longer words first, so "bolt food" is tried before "bolt" and "amazon prime" before "amazon".
    pairs = sorted(seen.items(), key=lambda kv: (-len(kv[0]), kv[0]))
    return pairs, errors

def main():
    pairs, errors = build()
    if errors:
        print("\n".join(errors)); sys.exit(1)
    root = os.path.join(os.path.dirname(__file__), "..")
    lines = ["// Generated by tools/merchants.py. Edit that file and run it again.", "",
             "extension MerchantCategorizer {",
             "    /// Simplified shop word → built-in category key, longest first.",
             "    public static let builtIn: [(keyword: String, category: String)] = ["]
    lines += [f"        ({json.dumps(k, ensure_ascii=False)}, {json.dumps(c)})," for k, c in pairs]
    lines += ["    ]", "}", ""]
    with open(os.path.join(root, "BudgetKit/Sources/BudgetKit/MerchantList.generated.swift"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    web = [[k, WEB_KEYS.get(c, c)] for k, c in pairs]
    with open(os.path.join(root, "web/merchants.js"), "w", encoding="utf-8") as f:
        f.write("// Generated by tools/merchants.py. Edit that file and run it again.\n")
        f.write("const BUILTIN = " + json.dumps(web, ensure_ascii=False, separators=(",", ":")) + ";\n")
    from collections import Counter
    print(len(pairs), "shop words:", dict(Counter(c for _, c in pairs)))

if __name__ == "__main__":
    main()
