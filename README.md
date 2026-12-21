# cru-client

Biblioteka i aplikacja do przeglądania CRU jest efektem vibecodingu, więc nie jest objęta prawami autorskimi.

Pythonowa biblioteka-klient publicznego API **Centralnego Rejestru Umów JSFP** na [rejestrumow.gov.pl](https://rejestrumow.gov.pl/) — wyszukiwanie umów jednostek sektora finansów publicznych i pobieranie pełnej treści pojedynczej umowy.

Rejestr jest jawny i dostępny bezpłatnie na podstawie **art. 34 ustawy o finansach publicznych**; biblioteka używa wyłącznie publicznego endpointu tylko-do-odczytu i respektuje limity żądań serwisu (zob. [docs/zgodnosc-z-warunkami.md](docs/zgodnosc-z-warunkami.md)).

## Instalacja

```bash
pip install .
# lub tylko zależność:
pip install requests
```

Wymagania: Python ≥ 3.9, `requests` ≥ 2.28.

## Szybki start

```python
from cru_client import CRU, CRUSearch

cru = CRU()

# CRUSearch — wzorzec budowniczy: kolejne with_* dodają kolejne pola wyszukiwania
kryteria = (
    CRUSearch()
    .with_jsfp_regon("000001287")       # TYLKO jednostka JSFP (zamawiający) — sekcja "jsfp"
    # .with_wykonawca_nip("7870001085") # TYLKO kontrahent — sekcja "inneStronyUmowy"
    # .with_regon("000001287")          # menuGlowne: REGON DOWOLNEJ strony (JSFP lub kontrahent)
    .with_przedmiot_umowy("materiały")  # fragment przedmiotu umowy
    .with_wartosc_od(1_000)             # wartość od (PLN)
    .with_data_zawarcia_od("2026-07-01")
)

# search() zwraca listę obiektów Contract — na razie tylko streszczenia z listy wyników
umowy = cru.search(kryteria, limit=10)

for umowa in umowy:
    print(umowa.nazwa, umowa.data_zawarcia_umowy, umowa.wartosc_przedmiotu_umowy)

    # get() — dopiero TERAZ serwer jest odpytywany o pełną treść tej umowy
    umowa.get()
    print(umowa.numer_umowy, umowa.wartosc_przedmiotu, umowa.okres_obowiazywania)
    for strona in umowa.strony_umowy:
        print(" strona:", strona.rodzaj, strona.display_name, strona.nip)
```

Pełne, uruchamialne przykłady: [examples/przyklad.py](examples/przyklad.py) oraz [examples/przyklady_uzycia.py](examples/przyklady_uzycia.py) — 8 scenariuszy: proste wyszukiwanie, złożone kryteria, paginacja, szczegóły umów (`get()`), umowa po ID, obsługa błędów, jednostka vs kontrahent, eksport JSON/CSV. Uruchomienie: `PYTHONPATH=src python3 examples/przyklady_uzycia.py`.

## Główne klasy

| Klasa | Rola |
|---|---|
| `CRU` | klient API; metoda `search(kryteria, limit=…, offset=…)` → `list[Contract]` |
| `CRUSearch` | budowniczy kryteriów wyszukiwania (`with_regon(...)`, `with_nip(...)`, …, ogólne `with_(pole, wartość)`) |
| `Contract` | umowa; `get()` leniwie pobiera pełne dane z serwera i wypełnia obiekt |
| `Party`, `Address` | modele stron umowy i adresów (wypełniane przez `Contract.get()`) |

## Dokumentacja

- [docs/przewodnik.md](docs/przewodnik.md) — przewodnik użycia (filtry, paginacja, leniwe ładowanie, obsługa błędów)
- [docs/api.md](docs/api.md) — referencja API klas i metod
- [docs/zgodnosc-z-warunkami.md](docs/zgodnosc-z-warunkami.md) — zgodność z warunkami użytkowania serwisu, limity, RODO, charakter endpointu

## Testy

```bash
PYTHONPATH=src python3 -m unittest discover -s tests -v          # testy jednostkowe (offline)
PYTHONPATH=src CRU_INTEGRATION=1 python3 -m unittest tests.test_integration -v   # przeciwko żywemu API
```

## Uwaga o źródle danych

Biblioteka korzysta z publicznego, nieoficjalnego endpointu JSON używanego przez interfejs serwisu (`/api-dp/v1/...`). Ministerstwo Finansów nie gwarantuje stabilności tego endpointu — struktura może ulec zmianie. Oficjalne, udokumentowane API integracyjne (z kluczem `X-API-KEY`, do publikacji umów) opisano na [gov.pl/web/finanse/api](https://www.gov.pl/web/finanse/api).
