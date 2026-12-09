# Przewodnik użycia cru-client

## 1. Tworzenie klienta

```python
from cru_client import CRU

cru = CRU()                                   # domyślny adres https://rejestrumow.gov.pl/api-dp/v1
# lub z własnymi ustawieniami:
cru = CRU(
    timeout=30,                # limit czasu żądania (s)
    max_retries=5,             # ponowienia przy błędach przejściowych
    backoff_factor=1.0,        # wykładnicze opóźnienie między ponowieniami
    min_request_interval=0.5,  # minimalny odstęp między żądaniami (s) — uprzejmość wobec serwisu
    user_agent=" moja-aplikacja/1.0 (kontakt: adres@example.pl)",
)
```

Klient można też użyć jako context manager (`with CRU() as cru:`) — zamknie sesję HTTP.

## 2. Budowanie kryteriów — `CRUSearch` (budowniczy)

Kryteria składa się metodami `with_*`, które zwracają `self` (łańcuchowanie). Każde kolejne wywołanie dodaje kolejne pole; serwis łączy je operatorem AND.

> W Pythonie `with` jest słowem kluczowym, dlatego ogólna metoda nazywa się **`with_`**: `CRUSearch().with_("regon", "000001287")`.

```python
from cru_client import CRUSearch
import datetime as dt

kryteria = (
    CRUSearch()
    .with_regon("000001287")                       # REGON strony umowy
    .with_nip("7240003243")                        # NIP strony umowy
    .with_nazwa("UNIWERSYTET")                     # nazwa strony (fragment tekstu)
    .with_przedmiot_umowy("materiały")             # fragment przedmiotu umowy
    .with_status_umowy("Aktywna")                  # status: "Aktywna" / "Nieaktywna"
    .with_wartosc_od(10_000)                       # wartość przedmiotu umowy od (PLN)
    .with_wartosc_do(500_000)                      # wartość przedmiotu umowy do (PLN)
    .with_data_zawarcia_od("2026-07-01")           # data zawarcia od
    .with_data_zawarcia_do(dt.date(2026, 12, 31))  # data zawarcia do
    .with_data_zmiany_od("01.11.2026")             # data zmiany wpisu od (DD.MM.RRRR lub RRRR-MM-DD)
    .with_data_zmiany_do("2026-11-30")
    .with_("dowolneInnePole", "wartosc")           # ogólny filtr (klucz jak w menuGlowne)
)
kryteria.to_dict()   # {"menuGlowne": {...}} — ciało żądania POST
```

Daty przyjmują `datetime.date`, `datetime.datetime` lub stringi `RRRR-MM-DD` / `DD.MM.RRRR`. Kwoty przyjmują `int`, `float`, `Decimal` lub string (`"1 000,50"`).

**Ważne:** filtry muszą być zagnieżdżone w sekcjach (`menuGlowne`, `jsfp`, …) — pola na najwyższym poziomie żądania są przez serwis ignorowane. `CRUSearch.to_dict()` robi to automatycznie.

### Sekcje wyszukiwania — jednostka JSFP vs kontrahent

Pola `regon` / `nip` / `nazwa` w sekcji domyślnej **`menuGlowne` dopasowują DOWOLNĄ stronę umowy** — zarówno jednostkę JSFP, jak i kontrahenta (sprawdzone na żywym API: dla REGON-u UŁ `menuGlowne` zwraca 4361 umów = 4185 jako jednostka + 176 jako kontrahent).

Aby wyszukać umowy **tylko jednej strony**, użyj osobnych sekcji:

```python
CRUSearch().with_jsfp_regon("000001287")        # TYLKO jednostka JSFP (zamawiający) — sekcja "jsfp"
CRUSearch().with_wykonawca_nip("7870001085")    # TYLKO kontrahent (wykonawca) — sekcja "inneStronyUmowy"
CRUSearch().with_numer_umowy("UZ/306/219/11/2026")  # numer umowy — sekcja "daneUmowy"

# sekcje łączą się AND:
k = CRUSearch().with_jsfp_regon("000001287").with_wykonawca_nip("7870001085")  # umowy UŁ z SARSTEDT

# ogólnie: with_("sekcja.pole", wartość), np. with_("jsfp.wojewodztwo", "ŁÓDZKIE")
```

Dostępne sekcje (jak w interfejsie serwisu): `menuGlowne`, `jsfp` (jednostka: regon/nip/nazwa/wojewodztwo/powiat/gmina/miejscowosc/adres/kodPocztowy), `daneUmowy` (numerUmowy, finansowanaZeSrodkow, okres, dataZakonczeniaUmowy, wyłączenia jawności…), `zmianyUmowy` (rodzajZmiany, komentarz…), `inneStronyUmowy` (kontrahent: regon/nip/nazwa/rodzaj/imie/nazwisko/adres/czyKonsorcjum), `inne` (dataPublikacjiOstatniejZmiany). W `menuGlowne` są też `dataPublikacjiOd/Do`.

Wyszukiwanie po nazwie / lokalizacji jednostki JSFP (sekcja `jsfp`, dopasowanie fragmentu tekstu, bez względu na wielkość liter — sprawdzone na żywym API):

```python
CRUSearch().with_jsfp_nazwa("UNIWERSYTET ŁÓDZKI")   # 4185 umów
CRUSearch().with_jsfp_nazwa("uniwersytet")          # 133828 (fragment, małe litery też działają)
CRUSearch().with_jsfp_powiat("Łódź")                # 43386 umów jednostek z powiatu łódzkiego
CRUSearch().with_jsfp_gmina("Łódź-Śródmieście")     # 19953
CRUSearch().with_jsfp_wojewodztwo("ŁÓDZKIE")        # 93940
CRUSearch().with_jsfp_powiat("Łódź").with_przedmiot_umowy("materiały")  # kombinacja sekcji (AND)
```

## 3. Wyszukiwanie — `CRU.search(...)`

```python
umowy = cru.search(kryteria, limit=50, offset=0)   # -> list[Contract]
```

- `limit` — liczba wyników na stronę; **serwis narzuca maks. 50** (większe wartości są obcinane do 50),
- `offset` — paginacja (od którego rekordu zacząć).

Zwrócona lista zawiera obiekty `Contract` z samymi **streszczeniami** (`nazwa`, `regon`, `data_zawarcia_umowy`, `wartosc_przedmiotu_umowy`, `przedmiot_umowy`, `status_umowy`, `id_umowy`). Żadne szczegóły nie są jeszcze pobierane.

**Ręczna paginacja** (pojedyncze strony):

```python
strona = 1
while True:
    umowy = cru.search(kryteria, limit=50, offset=(strona - 1) * 50)
    if not umowy:
        break
    for u in umowy:
        ...
    strona += 1
```

**Automatyczna paginacja** przez wszystkie wyniki (generator, pobiera kolejne strony leniwie):

```python
for umowa in cru.search_iter(kryteria, page_size=50, max_results=200):
    ...
```

**Kolejne strony przez `search_next_page()`** — po pierwszym `search()` klient pamięta kryteria i następny `offset`:

```python
cru.search(kryteria, limit=50)      # strona 1
strona2 = cru.search_next_page()    # strona 2 (offset=50)
strona3 = cru.search_next_page()    # strona 3 (offset=100) — aż do [] (koniec wyników)
cru.reset_pagination()              # czyści zapamiętany stan
```

Ograniczenia serwisu (sprawdzone na żywym API): maks. **50 rekordów na stronę** i maks. **10 000 rekordów łącznie** — dla `offset >= 10000` serwer zwraca pustą stronę (`totalElements` jest obcinane do 10000).

Liczba wszystkich dopasowań (bez pobierania wyników):

```python
cru.count(kryteria)   # -> int (totalMatchingElements)
```

## 4. Pełne dane umowy — `Contract.get()` (leniwe ładowanie)

```python
umowa = umowy[0]
umowa.loaded          # False — szczegóły niepobrane
umowa.get()           # WYKONUJE odpytanie GET /api-dp/v1/agreement/{idUmowy} i wypełnia obiekt
umowa.loaded          # True
umowa.get()           # drugie wywołanie NIE odpytuje serwera (cache w obiekcie)
umowa.get(refresh=True)  # wymusza ponowne pobranie
```

Po `get()` dostępne są m.in. (kontrahent widoczny jako wygodne akcesory — streszczenie z `search` go nie zawiera, stąd `get()`):

```python
umowa.get()
umowa.jednostka.display_name      # "STAROSTWO POWIATOWE W ZŁOTORYI"
umowa.kontrahent.display_name     # kontrahent (alias: umowa.wykonawca)
umowa.to_dict()["kontrahent"]     # to_dict() po get() zawiera też jednostka/kontrahent/kontrahenci
umowa.to_dict(load=True)          # skrót: samo to_dict(load=True) najpierw robi get()
```

Tabela pól po `get()`:

| Atrybut | Opis |
|---|---|
| `numer_umowy`, `brak_numeru_umowy` | numer umowy nadany przez jednostkę |
| `status_umowy`, `data_zawarcia_umowy`, `data_zakonczenia_umowy` | dane podstawowe (`datetime.date`) |
| `przedmiot_umowy`, `wartosc_przedmiotu` (`Decimal`), `opis_wartosci_przedmiotu` | szczegóły umowy |
| `niejawnosc_przedmiotu`, `niejawnosc_wartosci_przedmiotu` | podstawa utajnienia (jeśli dotyczy) |
| `okres_obowiazywania`, `umowa_na_czas_nieoznaczony` | okres obowiązywania |
| `strony_umowy` | `list[Party]` — strony umowy (JSFP, kontrahent, osoba fizyczna…) |
| `jednostka` | `Party` — strona-rodzaj `JSFP` (zamawiający); `None` przed `get()` |
| `kontrahent` (alias `wykonawca`) | `Party` — pierwszy kontrahent; `None` przed `get()` |
| `kontrahenci` | `list[Party]` — wszyscy kontrahenci; `[]` przed `get()` |
| `finansowana_ze_srodkow_publicznych` | czy finansowana ze środków publicznych |
| `zmiany_umowy` | lista zmian/aneksów (surowa lista ze słownika) |
| `data_publikacji`, `data_publikacji_ostatniej_zmiany` | daty publikacji w rejestrze |
| `raw` | surowa odpowiedź JSON serwera |
| `to_dict()` | słownik ze wszystkimi danymi |

Obiekt umowy można też stworzyć bezpośrednio po identyfikatorze:

```python
kontrakt = cru.contract("0011f69c-04c5-4d58-94a3-b6977bbfab1f")
kontrakt.get()
```

## 5. Strony umowy — `Party` / `Address`

```python
for strona in umowa.strony_umowy:
    strona.rodzaj        # "JSFP", "Przedsiębiorca", "Osoba fizyczna", ...
    strona.display_name  # nazwa albo "imię nazwisko"
    strona.nip, strona.regon, strona.kraj
    strona.czy_konsorcjum
    strona.adres.miejscowosc, strona.adres.kod_pocztowy, ...
```

## 6. Obsługa błędów

```python
from cru_client import CRUError, CRURateLimitError, CRUNotFoundError, CRUConnectionError, CRUTimeout

try:
    umowy = cru.search(kryteria)
except CRURateLimitError as e:     # limit żądań NIE został jeszcze wyczerpany (są automatyczne ponowienia)
    ...                            # e.status_code, e.message
except CRUNotFoundError as e:      # 404
except CRUConnectionError as e:    # problem z siecią (CRUTimeout to podklasa)
except CRUError as e:               # pozostałe błędy (CRUHTTPError, CRUServerError)
```

Klient automatycznie ponawia żądania przy: limicie żądań (HTTP 429 lub komunikat „Przekroczono limit żądań” w ciele odpowiedzi — z poszanowaniem nagłówka `Retry-After`), błędach 5xx, timeoutach i błędach połączenia. Opóźnienie rośnie wykładniczo (`backoff_factor * 2**próba`). Po wyczerpaniu `max_retries` rzucany jest odpowiedni wyjątek.

## 7. Zgodność z warunkami użytkowania

Patrz [docs/zgodnosc-z-warunkami.md](docs/zgodnosc-z-warunkami.md): biblioteka wykonuje wyłącznie odczyt publicznych danych, nie próbuje omijać zabezpieczeń, wysyła identyfikujący `User-Agent`, ogranicza częstotliwość żądań (`min_request_interval`) i nie pobiera masowo danych osobowych.

## 8. Więcej przykładów

[examples/przyklady_uzycia.py](../examples/przyklady_uzycia.py) — 7 uruchomionych scenariuszy (także eksport do JSON/CSV i obsługa wyjątków); [examples/przyklad.py](../examples/przyklad.py) — pojedynczy, zwarty przykład.
