"""Przykład użycia biblioteki cru-client przeciwko żywemu rejestrumow.gov.pl.

Uruchomienie (z katalogu projektu)::

    PYTHONPATH=src python3 examples/przyklad.py
"""

from cru_client import CRU, CRUSearch


def main() -> None:
    cru = CRU()  # domyślnie https://rejestrumow.gov.pl/api-dp/v1

    # 1. Budowanie kryteriów wyszukiwania (wzorzec budowniczy, kolejne with_*)
    kryteria = (
        CRUSearch()
        .with_regon("000001287")          # Uniwersytet Łódzki
        .with_przedmiot_umowy("materiały")
        .with_wartosc_od(1_000)
        .with_data_zawarcia_od("2026-07-01")
    )

    # 2. Wyszukanie — zwraca listę obiektów Contract (same streszczenia, bez szczegółów)
    print(f"Łącznie umów spełniających kryteria: {cru.count(kryteria)}")
    umowy = cru.search(kryteria, limit=5)
    print(f"Pobrano streszczeń: {len(umowy)}\n")

    for umowa in umowy:
        print(f"- {umowa.nazwa} | {umowa.data_zawarcia_umowy} | {umowa.wartosc_przedmiotu_umowy} PLN | {umowa.status_umowy}")
        print(f"  przedmiot: {umowa.przedmiot_umowy[:80]}")

        # 3. Dopiero get() odpytuje serwer o pełną treść tej konkretnej umowy
        umowa.get()
        print(f"  numer umowy: {umowa.numer_umowy}, okres: {umowa.okres_obowiazywania}")
        for strona in umowa.strony_umowy:
            print(f"  strona [{strona.rodzaj}]: {strona.display_name} (NIP: {strona.nip}, REGON: {strona.regon})")
        print()

    # 4. Paginacja po wszystkich wynikach (generator)
    print("Pierwsze 3 wyniki z generatora search_iter:")
    for umowa in cru.search_iter(kryteria, page_size=50, max_results=3):
        print(f"- {umowa.id_umowy} | {umowa.przedmiot_umowy[:60]}")

    # 5. Bezpośrednie pobranie jednej umowy po identyfikatorze
    if umowy:
        kontrakt = cru.contract(umowy[0].id_umowy)
        kontrakt.get()
        print(f"\nUmowa {kontrakt.numer_umowy}: wartość {kontrakt.wartosc_przedmiotu} PLN, "
              f"opublikowana {kontrakt.data_publikacji}")

    cru.close()


if __name__ == "__main__":
    main()
