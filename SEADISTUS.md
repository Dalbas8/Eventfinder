# Event Finder – seadistamine

Äpp töötab kahes režiimis:

- **Demo** (vaikimisi) – kõik töötab kohe, aga üritused ja soovid on ainult sinu brauseris. Teised neid ei näe.
  Sobib proovimiseks: logi sisse erinevate nimedega ja vaata, kuidas soovi saatmine ja kinnitamine käib.
- **Päris** (Supabase) – kõik kasutajad näevad samu üritusi, igaüks loob oma konto, saab pidusid lisada
  ja teiste pidudele soove saata. Seadistus võtab umbes 10 minutit ja on tasuta.

## 1. Pane äpp internetti (GitHub Pages)

1. Ava GitHubis repo **Dalbas8/Eventfinder** → **Settings** → **Pages**.
2. **Source**: *Deploy from a branch*, **Branch**: `main`, kaust `/ (root)` → **Save**.
3. Mõne minuti pärast on äpp aadressil <https://dalbas8.github.io/Eventfinder/>.

## 2. Loo Supabase'i projekt

1. Mine aadressile <https://supabase.com> ja logi sisse (nt GitHubi kontoga).
2. Vajuta **New project**, pane nimeks näiteks `eventfinder`, vali parool ja piirkond *Central EU (Frankfurt)*.
3. Oota, kuni projekt valmib (1–2 minutit).

## 3. Loo andmebaas

Ava vasakult **SQL Editor → New query**, kopeeri sinna kogu faili [`supabase.sql`](supabase.sql) sisu ja vajuta **Run**.
See loob tabelid `events` (üritused), `requests` (osalemissoovid), `profiles`, `friendships` (sõbrad) ja
`interests` (huvitab / lähen) koos turvareeglitega.

> **Kui sa käivitasid `supabase.sql` juba varem:** käivita see uuesti (kogu fail). Nii lisanduvad sõprade tabelid.
> Faili võib käivitada mitu korda, olemasolevad andmed jäävad alles.

## 4. Seadista sisselogimine

Ava **Authentication → Sign In / Providers → Email**:

- **Enable Email provider** peab olema sees.
- **Confirm email**: kui see on sees, peab uus kasutaja enne sisselogimist e-posti kinnitama.
  Kui tahad, et konto töötaks kohe, lülita see välja.

Ava **Authentication → URL Configuration** ja pane **Site URL** väärtuseks
`https://dalbas8.github.io/Eventfinder/`

## 5. Pane võtmed faili `config.js`

Ava Supabase'is **Project Settings → API** (või **Data API**) ja kopeeri **Project URL** ning **anon public** võti.
Ava GitHubis fail `config.js`, vajuta pliiatsi-ikooni ja täida väljad:

```js
window.EVENTFINDER_CONFIG = {
  supabaseUrl: "https://SINU-PROJEKT.supabase.co",
  supabaseAnonKey: "eyJhbGciOi..."
};
```

Vajuta **Commit changes**. Mõne minuti pärast kaob päisest silt „Demo“ ja kõik näevad samu üritusi.

> **Turvalisus:** `anon public` võti on mõeldud avalikuks kasutamiseks. Andmeid kaitsevad `supabase.sql` reeglid:
> - üritusi näevad kõik, aga muuta ja kustutada saab ainult korraldaja ise;
> - soovi näevad ainult selle saatja ja ürituse korraldaja (teised näevad vaid, mitu inimest on kinnitatud);
> - soovi saab kinnitada või tagasi lükata ainult korraldaja ja üle maksimaalse inimeste arvu kinnitada ei saa.
> - sinu „Huvitab“ ja „Lähen“ märkeid näevad ainult sinu kinnitatud sõbrad.
>
> **Ära pane `config.js` faili kunagi `service_role` võtit.**
