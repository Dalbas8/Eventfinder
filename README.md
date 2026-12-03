# Event Finder

Eesti ürituste kaart. Lisa oma pidu kaardile, vaata, mis mujal toimub, ja küsi kohta teiste pidudele.

**Äpp:** <https://dalbas8.github.io/Eventfinder/> (kui GitHub Pages on sisse lülitatud – vt [SEADISTUS.md](SEADISTUS.md))

## Mida saab teha

- **Avasta** – Eesti kaart kõigi tulevate üritustega. Filtreeri aja (täna, 7 päeva, nädalavahetus) ja liigi järgi
  (pidu, kontsert, sport, kultuur, toit ja jook, muu) või otsi nime, koha ja linna järgi.
- **Lisa üritus** – nimi, aeg, koht (nt „Telliskivi Loomelinnak, T3“), asukoht kaardil (otsi aadressi või klõpsa
  kaardile; arvutis ka paremklõps kaardil), maksimaalne inimeste arv, hind ja kirjeldus.
- **Küsi kohta** – vali üritus, mitu inimest sinuga tuleb (1–20), lisa sõnum ja kontakt. Korraldaja näeb soovi.
- **Minu üritused** – sinu peod ja kõik saabunud soovid. Kinnita või keeldu; vabade kohtade arv uueneb ise.
- **Minu soovid** – kuhu oled soovi saatnud ja kas sind kinnitati.
- **Sõbrad** – igal kasutajal on 6-märgiline sõbrakood. Lisa sõber tema koodiga, tema kinnitab kutse.
  Seejärel näed, kuhu sõbrad lähevad ja millest nad huvitatud on; kaardil saab näidata ainult sõprade üritusi (👥 Sõbrad).
- **Huvitab / Lähen** – märgi iga ürituse juures, kas see huvitab sind või lähed sinna.
- **Kes lähevad** – iga ürituse juures on kohe näha, kes lähevad ja kes on huvitatud: sina ja sõbrad nimepidi,
  teised inimesed arvuna (nt „✓ Lähevad: Jaan, Mari +3 · ⭐ Huvitatud: Liis +1“). Võõraste nimesid ei näidata.
- Igal üritusel on jagatav link ja nupp „Juhised Google Mapsis“.

## Failid

| Fail | Mis see on |
| --- | --- |
| `index.html` | Kogu äpp (kaart: Leaflet + OpenStreetMap) |
| `events.json` | Päris üritused Eestis (kogutud internetist, igaühel allika link). Möödunud peidetakse automaatselt |
| `config.js` | Supabase'i aadress ja avalik võti. Tühjana töötab äpp demo-režiimis |
| `supabase.sql` | Andmebaasi tabelid ja turvareeglid |
| `SEADISTUS.md` | Samm-sammuline juhend, et kõik kasutajad näeksid samu üritusi |
