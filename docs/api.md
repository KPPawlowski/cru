# Referencja API cru-client

Pakiet: `cru_client` (wersja 1.0.0). Import: `from cru_client import CRU, CRUSearch, Contract, Party, Address` oraz wyjątki z `cru_client` / `cru_client.exceptions`.

## `CRU`

```python
CRU(base_url="https://rejestrumow.gov.pl/api-dp/v1", *, timeout=30.0,
    max_retries=5, backoff_factor=1.0, min_request_interval=0.5,
    user_agent=None, session=None)
```

Klient publicznego API CRU. Wszystkie żądania są tylko-do-odczytu (GET/POST na `/api-dp/v1`).

### `CRU.search(kryteria, *, limit=50, offset=0) -> list[Contract]`

Wyszukuje umowy (jedna strona wyników). `kryteria` to obiekt `CRUSearch` (lub słownik filtrów — pakowany do `menuGlowne`, chyba że zawiera już klucze sekcji). Wykonuje `POST /agreements/search?offset=…&limit=…`. `limit` jest obcinane do maks. 50 (limit serwisu), `offset` to numer pierwszego rekordu — razem służą do **ręcznej paginacji**. Uwaga: serwer zwraca maks. 10 000 rekordów (`offset >= 10000` → pusta strona). Zwraca listę `Contract` zawierających wyłącznie streszczenia — szczegóły pobiera dopiero `Contract.get()`.

### `CRU.search_iter(kryteria, *, page_size=50, max_results=None) -> Iterator[Contract]`

Generator przechodzący **automatycznie** strona po stronie przez wszystkie wyniki wyszukiwania (kolejne żądania `offset += page_size`, aż do pustej strony lub `max_results`). Nie zmienia stanu paginacji `search_next_page`.

### `CRU.search_next_page() -> list[Contract]`

Zwraca kolejną stronę wyników ostatniego wywołania `CRU.search(...)` (klient pamięta kryteria, `limit` i kolejny `offset`). Gdy wyniki się skończą, zwraca `[]`. Rzuca `CRUError`, jeśli nie wykonano jeszcze żadnego `search()`.

### `CRU.reset_pagination() -> None`

Czyści stan paginacji zapamiętany przez `search()`.

### `CRU.count(kryteria) -> int`

Łączna liczba umów spełniających kryteria (`totalMatchingElements`), pobierana jednym lekkim żądaniem (`limit=1`).

### `CRU.contract(id_umowy) -> Contract`

Tworzy „pusty” obiekt `Contract` dla identyfikatora umowy; dane pobiera `Contract.get()`.

### `CRU.close()` / context manager

Zamyka sesję HTTP. `with CRU() as cru:` zamyka sesję automatycznie.

Atrybuty: `base_url`, `timeout`, `max_retries`, `backoff_factor`, `min_request_interval`.

## `CRUSearch` (budowniczy)

```python
CRUSearch().with_regon("000001287").with_wartosc_od(1000).to_dict()
# {'menuGlowne': {'regon': '000001287', 'wartoscOd': 1000}}
```

| Metoda | Sekcja / pole API | Opis |
|---|---|---|
| `with_(pole, wartosc)` | dowolne | ogólna metoda budowniczego (`with` jest słowem kluczowym Pythona); `None` ignorowane. `pole` może być `"sekcja.pole"`, np. `"jsfp.regon"` |
| `with_regon(regon)` | `menuGlowne.regon` | REGON **dowolnej** strony umowy (JSFP lub kontrahent) |
| `with_nip(nip)` | `menuGlowne.nip` | NIP dowolnej strony umowy |
| `with_nazwa(nazwa)` | `menuGlowne.nazwa` | nazwa dowolnej strony (fragment) |
| `with_przedmiot_umowy(tekst)` | `menuGlowne.przedmiotUmowy` | fragment przedmiotu umowy |
| `with_status_umowy(status)` | `menuGlowne.statusUmowy` | np. `"Aktywna"`, `"Nieaktywna"` |
| `with_wartosc_od(kwota)` / `with_wartosc_do(kwota)` | `menuGlowne.wartoscOd/Do` | zakres wartości (PLN) |
| `with_data_zawarcia_od/do(data)` | `menuGlowne.dataZawarciaOd/Do` | zakres dat zawarcia |
| `with_data_zmiany_od/do(data)` | `menuGlowne.dataZmianyOd/Do` | zakres dat zmiany wpisu |
| `with_data_publikacji_od/do(data)` | `menuGlowne.dataPublikacjiOd/Do` | zakres dat publikacji |
| `with_jsfp_regon/nip/nazwa/wojewodztwo/powiat/gmina/miejscowosc/kod_pocztowy(...)` | `jsfp.*` | **tylko jednostka JSFP** (zamawiający); `nazwa`/`powiat`/`gmina`/`miejscowosc` to dopasowanie fragmentu, bez względu na wielkość liter |
| `with_wykonawca_regon/nip/nazwa/rodzaj/imie_nazwisko(...)` | `inneStronyUmowy.*` | **tylko kontrahent** (wykonawca / inne strony) |
| `with_numer_umowy(numer)` | `daneUmowy.numerUmowy` | numer umowy nadany przez jednostkę |
| `with_jsfp(pole, w)` / `with_wykonawca(pole, w)` / `with_dane_umowy(pole, w)` / `with_zmiany_umowy(pole, w)` / `with_inne(pole, w)` | sekcja | dowolne pole danej sekcji |

Wszystkie metody zwracają `self`. Daty: `datetime.date` / `datetime` / string `RRRR-MM-DD` lub `DD.MM.RRRR` (normalizowane do ISO). Kwoty: `int` / `float` / `Decimal` / string.

Pozostałe: `filters` (sekcja `menuGlowne`), `sections` (wszystkie sekcje), `to_dict()` / `build()` → ciało żądania, np. `{"menuGlowne": {...}, "jsfp": {"regon": "000001287"}}`.

**Uwaga:** `menuGlowne.regon/nip/nazwa` dopasowują obie strony umowy; sekcje `jsfp` i `inneStronyUmowy` pozwalają wyszukać tylko jednostkę albo tylko kontrahenta (sekcje łączone AND).

## `Contract`

Tworzony przez `CRU.search` / `CRU.contract`; nie wykonuje sam żądań przy konstruowaniu.

### `Contract.get(refresh=False) -> Contract`

**Leniwe ładowanie:** dopiero to wywołanie wykonuje `GET /api-dp/v1/agreement/{idUmowy}` i wypełnia obiekt wszystkimi dostępnymi danymi umowy. Kolejne wywołanie bez `refresh=True` zwraca cache (nie odpytuje serwera). Zwraca `self`.

Atrybuty dostępne od razu (streszczenie z `search`): `id_umowy`, `nazwa`, `regon`, `data_zawarcia_umowy`, `data_zakonczenia_umowy`, `wartosc_przedmiotu_umowy` (`Decimal`), `przedmiot_umowy`, `status_umowy`.

Atrybuty wypełniane przez `get()`: `numer_umowy`, `brak_numeru_umowy`, `okres_obowiazywania`, `umowa_na_czas_nieoznaczony`, `wartosc_przedmiotu`, `opis_wartosci_przedmiotu`, `niejawnosc_przedmiotu`, `niejawnosc_wartosci_przedmiotu`, `strony_umowy` (`list[Party]`), `finansowana_ze_srodkow_publicznych`, `zmiany_umowy`, `data_publikacji`, `data_publikacji_ostatniej_zmiany`.

Wygodne akcesory stron (dostępne po `get()`; przed `get()` zwracają `None`/`[]`, bo streszczenie wyszukiwania nie zawiera stron umowy): `jednostka` (`Party` z `rodzaj=="JSFP"`), `kontrahent` (pierwszy kontrahent; alias `wykonawca`), `kontrahenci` (`list[Party]`).

Pozostałe: `loaded` (property, bool), `raw` (surowy słownik odpowiedzi), `to_dict(load=False)` — słownik danych; gdy `load=True`, najpierw wykonuje `get()`; po załadowaniu zawiera dodatkowo klucze `jednostka`, `kontrahent`, `kontrahenci`.

## `Party` / `Address`

`Party`: `kraj`, `rodzaj`, `nazwa`, `nip`, `regon`, `imie`, `nazwisko`, `czy_konsorcjum`, `adres` (`Address | None`), `niejawnosc_strony`, `display_name`, `to_dict()`.
`Address`: `ulica`, `numer_nieruchomosci`, `numer_lokalu`, `wojewodztwo`, `powiat`, `gmina_miasto_dzielnica`, `miejscowosc`, `kod_pocztowy`, `to_dict()`.

## Wyjątki (`cru_client.exceptions`)

| Wyjątek | Kiedy |
|---|---|
| `CRUError` | bazowy wyjątek biblioteki |
| `CRUConnectionError` | błąd połączenia (DNS/TCP/TLS) — po wyczerpaniu ponowień |
| `CRUTimeout` | podklasa `CRUConnectionError`; przekroczony `timeout` |
| `CRUHTTPError` | odpowiedź HTTP ≠ 200; atrybuty `status_code`, `message`, `path`, `raw` |
| `CRURateLimitError` | podklasa `CRUHTTPError`; limit żądań po wyczerpaniu `max_retries` |
| `CRUNotFoundError` | HTTP 404 |
| `CRUServerError` | HTTP 5xx po wyczerpaniu ponowień |

## Endpointy używane przez bibliotekę

| Wywołanie | Metoda HTTP | Ścieżka |
|---|---|---|
| `CRU.search`, `CRU.count`, `CRU.search_iter` | `POST` | `/api-dp/v1/agreements/search?offset={offset}&limit={limit}` (ciało: `{"menuGlowne": {...}}`) |
| `Contract.get()` | `GET` | `/api-dp/v1/agreement/{idUmowy}` |

Stała `cru_client.MAX_PAGE_SIZE = 50` — maksymalny rozmiar strony narzucany przez serwis.
