"""Przykładowe użycia biblioteki cru-client (Centralny Rejestr Umów, rejestrumow.gov.pl).

Uruchomienie z katalogu projektu::

    PYTHONPATH=src python3 examples/przyklady_uzycia.py

Każdy przykład to osobna funkcja (8 scenariuszy); main() uruchamia je kolejno przeciwko żywemu API.
"""

import csv
import json
import os
import tempfile

from cru_client import (
    CRU,
    CRUError,
    CRUNotFoundError,
    CRURateLimitError,
    CRUServerError,
    CRUSearch,
)


def przyklad_1_proste_wyszukiwanie(cru: CRU) -> None:
    """Wyszukanie umów jednej jednostki po REGON-ie."""
    print("== 1. Proste wyszukiwanie po REGON ==")
    kryteria = CRUSearch().with_regon("000001287")  # Uniwersytet Łódzki
    print("liczba wszystkich umów jednostki:", cru.count(kryteria))
    umowy = cru.search(kryteria, limit=5)
    for u in umowy:
        print(f"  {u.data_zawarcia_umowy} | {u.wartosc_przedmiotu_umowy} PLN | {u.status_umowy} | {u.przedmiot_umowy[:60]}")
    print()


def przyklad_2_zlozone_kryteria(cru: CRU) -> None:
    """Łączenie filtrów (AND): kontrahent + przedmiot + zakres wartości i dat."""
    print("== 2. Złożone kryteria (NIP + przedmiot + wartość + data) ==")
    kryteria = (
        CRUSearch()
        .with_nip("7240003243")              # NIP strony umowy
        .with_przedmiot_umowy("materiały")   # fragment przedmiotu
        .with_wartosc_od(1_000)              # wartość od 1 000 PLN
        .with_wartosc_do(100_000)            # wartość do 100 000 PLN
        .with_data_zawarcia_od("2026-07-01") # umowy od 1 lipca 2026
        .with_status_umowy("Aktywna")
    )
    print("pasujących umów:", cru.count(kryteria))
    for u in cru.search(kryteria, limit=5):
        print(f"  {u.nazwa} | {u.data_zawarcia_umowy} | {u.wartosc_przedmiotu_umowy} PLN")
    print()


def przyklad_3_paginacja(cru: CRU) -> None:
    """Paginacja: ręczna (offset/limit) i automatyczna (generator search_iter)."""
    print("== 3. Paginacja ==")
    kryteria = CRUSearch().with_jsfp_powiat("Łódź").with_przedmiot_umowy("materiały")
    print("łącznie trafień:", cru.count(kryteria))

    # a) ręczna paginacja: limit (maks. 50 na stronę) + offset
    for strona in (1, 2, 3):
        wyniki = cru.search(kryteria, limit=50, offset=(strona - 1) * 50)
        print(f"  strona {strona} (offset={(strona - 1) * 50}): {len(wyniki)} wyników")

    # b) generator search_iter — kolejne strony pobierane automatycznie
    print("  search_iter(max_results=10):")
    for i, u in enumerate(cru.search_iter(kryteria, page_size=50, max_results=10), start=1):
        print(f"    {i}. {u.id_umowy} | {u.przedmiot_umowy[:50]}")

    # c) search_next_page() — kolejne strony ostatniego search() bez podawania offsetu
    print("  search_next_page():")
    cru.search(kryteria, limit=3)          # strona 1 (offset=0) + zapamiętanie stanu
    for nr in (2, 3):
        strona = cru.search_next_page()    # kolejne strony: offset=3, offset=6, ...
        if not strona:
            print(f"    strona {nr}: koniec wyników")
            break
        print(f"    strona {nr}: {len(strona)} wyników, pierwszy: {strona[0].przedmiot_umowy[:40]!r}")
    print("  uwaga: serwer zwraca maks. 10 000 rekordów (offset >= 10000 daje pustą stronę)")
    print()


def przyklad_4_szczegoly_umow(cru: CRU) -> None:
    """Leniwe pobieranie pełnych danych: get() tylko dla wybranych umów."""
    print("== 4. Szczegóły umów (Contract.get — dopiero teraz odpytanie serwera) ==")
    kryteria = CRUSearch().with_regon("000001287").with_przedmiot_umowy("materiały").with_wartosc_od(1_000)
    umowy = cru.search(kryteria, limit=3)
    for u in umowy:
        print(f"  przed get(): loaded={u.loaded}, kontrahent={u.kontrahent}")
        u.get()  # GET /api-dp/v1/agreement/{idUmowy}
        print(f"  po get():    loaded={u.loaded} | numer={u.numer_umowy} | wartość={u.wartosc_przedmiotu} PLN | okres={u.okres_obowiazywania}")
        print(f"     jednostka:  {u.jednostka.display_name if u.jednostka else None} (NIP={u.jednostka.nip if u.jednostka else None})")
        print(f"     kontrahent: {u.kontrahent.display_name if u.kontrahent else None} (NIP={u.kontrahent.nip if u.kontrahent else None}, REGON={u.kontrahent.regon if u.kontrahent else None})")
        print(f"     to_dict()['kontrahent']: {u.to_dict()['kontrahent']['nazwa'] or (u.to_dict()['kontrahent']['imie'], u.to_dict()['kontrahent']['nazwisko']) if u.to_dict()['kontrahent'] else None}")
    print()


def przyklad_5_umowa_po_id(cru: CRU) -> None:
    """Pobranie jednej umowy bezpośrednio po identyfikatorze."""
    print("== 5. Jedna umowa po id_umowy ==")
    kryteria = CRUSearch().with_regon("000001287")
    pierwsza = cru.search(kryteria, limit=1)[0]
    kontrakt = cru.contract(pierwsza.id_umowy)
    kontrakt.get()
    print(f"  id={kontrakt.id_umowy}")
    print(f"  numer={kontrakt.numer_umowy}, zawarta={kontrakt.data_zawarcia_umowy}, opublikowana={kontrakt.data_publikacji}")
    print(f"  przedmiot={kontrakt.przedmiot_umowy[:80]}")
    print(f"  zmiany/aneksy: {len(kontrakt.zmiany_umowy)}")
    print()


def przyklad_6_obsluga_bledow(cru: CRU) -> None:
    """Obsługa wyjątków biblioteki."""
    print("== 6. Obsługa błędów ==")
    try:
        cru.contract("nie-istniejacy-id").get()
    except CRUNotFoundError as e:
        # HTTP 404
        print(f"  CRUNotFoundError: status={e.status_code}, message={e.message[:60]}")
    except CRUServerError as e:
        # serwis dla nieistniejącego ID odpowiada HTTP 500 — biblioteka najpierw ponawia żądanie
        print(f"  CRUServerError (po ponowieniach): status={e.status_code}, message={e.message[:60]}")
    except CRURateLimitError as e:
        print(f"  CRURateLimitError (limit żądań po ponowieniach): {e.message[:60]}")
    except CRUError as e:
        print(f"  CRUError: {e}")
    print()


def przyklad_7_jednostka_vs_kontrahent(cru: CRU) -> None:
    """Różnica między menuGlowne (dowolna strona) a sekcjami jsfp / inneStronyUmowy."""
    print("== 7. Jednostka JSFP vs kontrahent (sekcje jsfp / inneStronyUmowy) ==")
    # menuGlowne.regon łapie DOWOLNĄ stronę umowy (JSFP i kontrahenta razem)
    dowolna_strona = cru.count(CRUSearch().with_regon("000001287"))
    # sekcja jsfp — TYLKO jednostka JSFP (zamawiający)
    tylko_jednostka = cru.count(CRUSearch().with_jsfp_regon("000001287"))
    # sekcja inneStronyUmowy — TYLKO kontrahent (wykonawca)
    tylko_kontrahent = cru.count(CRUSearch().with_wykonawca_regon("000001287"))
    print(f"  menuGlowne.regon (dowolna strona): {dowolna_strona}")
    print(f"  jsfp.regon (tylko jednostka UŁ):   {tylko_jednostka}")
    print(f"  inneStronyUmowy.regon (tylko jako kontrahent): {tylko_kontrahent}")

    # umowy UŁ z konkretnym kontrahentem (obie sekcje naraz = AND)
    kryteria = CRUSearch().with_jsfp_regon("000001287").with_wykonawca_nip("7870001085")
    print(f"  umowy UŁ z SARSTEDT (jsfp + wykonawca): {cru.count(kryteria)}")
    for u in cru.search(kryteria, limit=3):
        print(f"   {u.nazwa} | {u.przedmiot_umowy[:50]} | {u.wartosc_przedmiotu_umowy} PLN")
    # wyszukanie po nazwie / powiecie / województwie jednostki JSFP (sekcja jsfp, dopasowanie fragmentu)
    print(f"  jsfp.nazwa 'UNIWERSYTET ŁÓDZKI': {cru.count(CRUSearch().with_jsfp_nazwa('UNIWERSYTET ŁÓDZKI'))}")
    print(f"  jsfp.powiat 'Łódź':              {cru.count(CRUSearch().with_jsfp_powiat('Łódź'))}")
    print(f"  jsfp.wojewodztwo 'ŁÓDZKIE':      {cru.count(CRUSearch().with_jsfp_wojewodztwo('ŁÓDZKIE'))}")
    # połączenie: jednostki z powiatu Łódź + przedmiot zawierający "materiały"
    k2 = CRUSearch().with_jsfp_powiat("Łódź").with_przedmiot_umowy("materiały")
    print(f"  jsfp.powiat=Łódź AND przedmiot~'materiały': {cru.count(k2)}")
    # wyszukanie po numerze umowy (sekcja daneUmowy)
    po_numerze = cru.search(CRUSearch().with_numer_umowy("UZ/306/219/11/2026"), limit=1)
    print(f"  po numerUmowy UZ/306/219/11/2026: {len(po_numerze)} umowa, id={po_numerze[0].id_umowy if po_numerze else None}")
    print()


def przyklad_8_eksport(cru: CRU) -> None:
    """Eksport streszczeń wyników do JSON i CSV."""
    print("== 8. Eksport wyników do JSON/CSV ==")
    kryteria = CRUSearch().with_regon("000001287").with_przedmiot_umowy("materiały")
    umowy = cru.search(kryteria, limit=5)

    outdir = tempfile.mkdtemp(prefix="cru_")
    json_path = os.path.join(outdir, "umowy.json")
    csv_path = os.path.join(outdir, "umowy.csv")

    with open(json_path, "w", encoding="utf-8") as f:
        json.dump([u.to_dict() for u in umowy], f, ensure_ascii=False, indent=2, default=str)

    with open(csv_path, "w", encoding="utf-8", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["id_umowy", "nazwa", "regon", "data_zawarcia", "wartosc", "status", "przedmiot"])
        for u in umowy:
            writer.writerow([u.id_umowy, u.nazwa, u.regon, u.data_zawarcia_umowy, u.wartosc_przedmiotu_umowy, u.status_umowy, u.przedmiot_umowy])

    print(f"  zapisano {len(umowy)} umów:")
    print(f"   JSON: {json_path}")
    print(f"   CSV:  {csv_path}")
    print()


def main() -> None:
    # min_request_interval=1.0 — uprzejme odstępy między żądaniami (zgodnie z warunkami serwisu)
    # Uwaga: nagłówki HTTP nie mogą zawierać znaków spoza latin-1 — biblioteka sama je sanityzuje.
    with CRU(min_request_interval=1.0, user_agent="cru-client-przyklady/1.0 (example usage)") as cru:
        przyklad_1_proste_wyszukiwanie(cru)
        przyklad_2_zlozone_kryteria(cru)
        przyklad_3_paginacja(cru)
        przyklad_4_szczegoly_umow(cru)
        przyklad_5_umowa_po_id(cru)
        przyklad_6_obsluga_bledow(cru)
        przyklad_7_jednostka_vs_kontrahent(cru)
        przyklad_8_eksport(cru)


if __name__ == "__main__":
    main()
