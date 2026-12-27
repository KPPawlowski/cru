# CRU Mobile (Flutter)

Aplikacja mobilna (Android / iOS) we Flutterze do przeglądania wpisów **Centralnego Rejestru Umów JSFP** bezpośrednio przez publiczne API [rejestrumow.gov.pl](https://rejestrumow.gov.pl/) (`/api-dp/v1`).

## Funkcje

- **Wyszukiwanie i paginacja** (`POST /api-dp/v1/agreements/search`) z nieskończonym przewijaniem i licznikiem dopasowań.
- **Zaawansowane filtry** obejmujące sekcje API CRU:
  - `menuGlowne`: przedmiot umowy, status (`Aktywna` / `Nieaktywna`), REGON/NIP/nazwa dowolnej strony, zakres kwot (PLN), zakres dat zawarcia i publikacji;
  - `jsfp`: nazwa, REGON, NIP, województwo, powiat, gmina, miejscowość, kod pocztowy jednostki zamawiającej;
  - `inneStronyUmowy`: nazwa, NIP, REGON, rodzaj (`Przedsiębiorca` / `Osoba fizyczna`), imię i nazwisko kontrahenta;
  - `daneUmowy`: numer umowy.
- **Leniwe ładowanie szczegółów umowy** (`GET /api-dp/v1/agreement/{idUmowy}`): pełne dane, strony umowy (JSFP i kontrahenci z adresami), zmiany umowy oraz podgląd surowego JSON-a.
- **Zapisane umowy i historia wyszukiwań** przechowywane lokalnie (`SharedPreferences`).
- **Ustawienia API**: konfiguracja `baseUrl`, rozmiaru strony (5–50), minimalnego odstępu między żądaniami (domyślnie 500 ms), `User-Agent` oraz bezpośrednie otwieranie umowy po UUID.
- **Zgodność z limitami serwisu**: kolejkowanie z minimalnym odstępem czasowym między żądaniami i automatyczne ponawianie przy HTTP 429 / komunikacie `Przekroczono limit` / błędach 5xx.

## Uruchomienie i testy

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

Budowanie paczki Android APK:

```bash
cd mobile
flutter build apk --release
```
