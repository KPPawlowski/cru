"""Klasa CRUSearch — budowniczy (wzorzec Builder) kryteriów wyszukiwania umów.

Przykład::

    kryteria = (
        CRUSearch()
        .with_jsfp_regon("000001287")          # jednostka JSFP (zamawiający) — sekcja "jsfp"
        .with_wykonawca_nip("7870001085")      # kontrahent — sekcja "inneStronyUmowy"
        .with_przedmiot_umowy("materiały")     # sekcja domyślna "menuGlowne"
        .with_wartosc_od(10_000)
    )
    umowy = CRU().search(kryteria)

Każde kolejne wywołanie ``with_*`` dodaje kolejne pole (sekcje i pola łączone
są operatorem AND po stronie serwisu). Ponieważ ``with`` jest słowem kluczowym
Pythona, ogólna metoda nazywa się ``with_``.

Struktura ciała żądania (zgodna z interfejsem serwisu)::

    {
      "menuGlowne":       {"regon", "nip", "nazwa", "przedmiotUmowy", "statusUmowy",
                           "wartoscOd", "wartoscDo", "dataZawarciaOd/Do",
                           "dataZmianyOd/Do", "dataPublikacjiOd/Do"},
      "jsfp":             {"regon", "nip", "nazwa", "wojewodztwo", ...},   # JEDNOSTKA JSFP
      "daneUmowy":        {"numerUmowy", "finansowanaZeSrodkow", ...},
      "zmianyUmowy":      {"rodzajZmiany", ...},
      "inneStronyUmowy":  {"regon", "nip", "nazwa", "rodzaj", ...},        # KONTRAHENT (wykonawca)
      "inne":             {"dataPublikacjiOstatniejZmianyOd/Do"}
    }

Uwaga: pola ``regon``/``nip``/``nazwa`` w sekcji ``menuGlowne`` dopasowują
**dowolną stronę umowy** (zarówno jednostkę JSFP, jak i kontrahenta).
Aby wyszukać umowy tylko jednej strony, użyj sekcji ``jsfp`` (jednostka)
lub ``inneStronyUmowy`` (kontrahent), np. ``with_jsfp_regon(...)`` /
``with_wykonawca_nip(...)`` — lub ogólnie ``with_("jsfp.regon", ...)``.
"""

from __future__ import annotations

import datetime as _dt
from decimal import Decimal, InvalidOperation
from typing import Any, Dict, Union

DateLike = Union[str, _dt.date, _dt.datetime]
NumberLike = Union[int, float, Decimal, str]

#: Sekcje ciała żądania wyszukiwania (jak w interfejsie serwisu).
SECTIONS = ("menuGlowne", "jsfp", "daneUmowy", "zmianyUmowy", "inneStronyUmowy", "inne")

#: Sekcja domyślna — pola „menu głównego” wyszukiwarki.
DEFAULT_SECTION = "menuGlowne"

#: Pola sekcji menuGlowne (dopasowują dowolną stronę umowy).
DOSTEPNE_POLA = (
    "regon",
    "nip",
    "nazwa",
    "przedmiotUmowy",
    "statusUmowy",
    "wartoscOd",
    "wartoscDo",
    "dataZawarciaOd",
    "dataZawarciaDo",
    "dataZmianyOd",
    "dataZmianyDo",
    "dataPublikacjiOd",
    "dataPublikacjiDo",
)


def _normalize_date(value: DateLike) -> str:
    """Normalizuje datę do formatu ISO ``YYYY-MM-DD`` akceptowanego przez API.

    Akceptuje ``datetime.date``, ``datetime.datetime`` oraz stringi
    w formacie ``YYYY-MM-DD`` lub ``DD.MM.YYYY``.
    """
    if isinstance(value, _dt.datetime):
        return value.date().isoformat()
    if isinstance(value, _dt.date):
        return value.isoformat()
    text = str(value).strip()
    for fmt in ("%Y-%m-%d", "%d.%m.%Y"):
        try:
            return _dt.datetime.strptime(text, fmt).date().isoformat()
        except ValueError:
            continue
    raise ValueError(
        f"Nie rozpoznano formatu daty: {value!r}. "
        "Użyj YYYY-MM-DD, DD.MM.YYYY, datetime.date lub datetime.datetime."
    )


def _normalize_number(value: NumberLike) -> Union[int, float]:
    """Normalizuje kwotę do liczby (int/float) wysyłanej jako JSON number."""
    if isinstance(value, bool):
        raise ValueError("Kwota musi być liczbą, nie wartością logiczną.")
    if isinstance(value, (int, float)):
        return value
    try:
        dec = Decimal(str(value).replace(" ", "").replace(",", "."))
    except (InvalidOperation, ValueError) as exc:
        raise ValueError(f"Nie rozpoznano kwoty: {value!r}") from exc
    return int(dec) if dec == dec.to_integral_value() else float(dec)


class CRUSearch:
    """Budowniczy kryteriów wyszukiwania umów w Centralnym Rejestrze Umów.

    Metody ``with_*`` zwracają ``self``, więc można je łańcuchować.
    Obiekt nie wykonuje żadnych żądań — służy tylko do złożenia filtrów;
    wyszukiwanie uruchamia dopiero :meth:`cru_client.CRU.search`.
    """

    SECTIONS = SECTIONS
    DEFAULT_SECTION = DEFAULT_SECTION

    def __init__(self) -> None:
        self._sections: Dict[str, Dict[str, Any]] = {}

    # -- metoda ogólna -----------------------------------------------------

    def with_(self, pole: str, wartosc: Any) -> "CRUSearch":
        """Dodaje pole filtra. ``pole`` to nazwa pola lub ``"sekcja.pole"``.

        Przykłady: ``with_("regon", "000001287")`` (sekcja domyślna
        ``menuGlowne``), ``with_("jsfp.regon", "000001287")`` (jednostka JSFP),
        ``with_("inneStronyUmowy.nip", "7870001085")`` (kontrahent).

        ``wartosc=None`` jest ignorowane. Sekcje: ``menuGlowne``, ``jsfp``,
        ``daneUmowy``, ``zmianyUmowy``, ``inneStronyUmowy``, ``inne``.
        """
        if wartosc is None:
            return self
        if not isinstance(pole, str) or not pole:
            raise ValueError("Nazwa pola musi być niepustym stringiem.")
        if "." in pole:
            section, field = pole.split(".", 1)
            if section not in self.SECTIONS:
                raise ValueError(
                    f"Nieznana sekcja {section!r}. Dostępne: {', '.join(self.SECTIONS)}."
                )
            if not field:
                raise ValueError(f"Brak nazwy pola po kropce w {pole!r}.")
        else:
            section, field = self.DEFAULT_SECTION, pole
        self._sections.setdefault(section, {})[field] = wartosc
        return self

    # -- sekcje ogólne (dowolne pole danej sekcji) ---------------------------

    def with_jsfp(self, pole: str, wartosc: Any) -> "CRUSearch":
        """Pole sekcji ``jsfp`` — dane jednostki JSFP (zamawiającego)."""
        return self.with_(f"jsfp.{pole}", wartosc)

    def with_wykonawca(self, pole: str, wartosc: Any) -> "CRUSearch":
        """Pole sekcji ``inneStronyUmowy`` — dane kontrahenta (wykonawcy)."""
        return self.with_(f"inneStronyUmowy.{pole}", wartosc)

    def with_dane_umowy(self, pole: str, wartosc: Any) -> "CRUSearch":
        """Pole sekcji ``daneUmowy`` — szczegóły umowy (np. numerUmowy)."""
        return self.with_(f"daneUmowy.{pole}", wartosc)

    def with_zmiany_umowy(self, pole: str, wartosc: Any) -> "CRUSearch":
        """Pole sekcji ``zmianyUmowy`` — zmiany/aneksy do umowy."""
        return self.with_(f"zmianyUmowy.{pole}", wartosc)

    def with_inne(self, pole: str, wartosc: Any) -> "CRUSearch":
        """Pole sekcji ``inne``."""
        return self.with_(f"inne.{pole}", wartosc)

    # -- menuGlowne: pola identyfikujące dowolną stronę umowy ----------------

    def with_regon(self, regon: Union[str, int]) -> "CRUSearch":
        """REGON dowolnej strony umowy (JSFP lub kontrahenta) — menuGlowne."""
        return self.with_("regon", str(regon).strip())

    def with_nip(self, nip: Union[str, int]) -> "CRUSearch":
        """NIP dowolnej strony umowy (JSFP lub kontrahenta) — menuGlowne."""
        return self.with_("nip", str(nip).strip())

    def with_nazwa(self, nazwa: str) -> "CRUSearch":
        """Nazwa dowolnej strony umowy (fragment tekstu) — menuGlowne."""
        return self.with_("nazwa", str(nazwa).strip())

    # -- menuGlowne: treść umowy ----------------------------------------------

    def with_przedmiot_umowy(self, przedmiot: str) -> "CRUSearch":
        """Fragment tekstu przedmiotu umowy — menuGlowne."""
        return self.with_("przedmiotUmowy", str(przedmiot).strip())

    def with_status_umowy(self, status: str) -> "CRUSearch":
        """Status umowy, np. ``"Aktywna"`` / ``"Nieaktywna"`` — menuGlowne."""
        return self.with_("statusUmowy", str(status).strip())

    def with_wartosc_od(self, kwota: NumberLike) -> "CRUSearch":
        """Wartość przedmiotu umowy od (włącznie), PLN — menuGlowne."""
        return self.with_("wartoscOd", _normalize_number(kwota))

    def with_wartosc_do(self, kwota: NumberLike) -> "CRUSearch":
        """Wartość przedmiotu umowy do (włącznie), PLN — menuGlowne."""
        return self.with_("wartoscDo", _normalize_number(kwota))

    # -- menuGlowne: daty ------------------------------------------------------

    def with_data_zawarcia_od(self, data: DateLike) -> "CRUSearch":
        """Data zawarcia umowy od — menuGlowne."""
        return self.with_("dataZawarciaOd", _normalize_date(data))

    def with_data_zawarcia_do(self, data: DateLike) -> "CRUSearch":
        """Data zawarcia umowy do — menuGlowne."""
        return self.with_("dataZawarciaDo", _normalize_date(data))

    def with_data_zmiany_od(self, data: DateLike) -> "CRUSearch":
        """Data zmiany wpisu od — menuGlowne."""
        return self.with_("dataZmianyOd", _normalize_date(data))

    def with_data_zmiany_do(self, data: DateLike) -> "CRUSearch":
        """Data zmiany wpisu do — menuGlowne."""
        return self.with_("dataZmianyDo", _normalize_date(data))

    def with_data_publikacji_od(self, data: DateLike) -> "CRUSearch":
        """Data publikacji wpisu od — menuGlowne."""
        return self.with_("dataPublikacjiOd", _normalize_date(data))

    def with_data_publikacji_do(self, data: DateLike) -> "CRUSearch":
        """Data publikacji wpisu do — menuGlowne."""
        return self.with_("dataPublikacjiDo", _normalize_date(data))

    # -- sekcja jsfp: TYLKO jednostka sektora finansów publicznych ------------

    def with_jsfp_regon(self, regon: Union[str, int]) -> "CRUSearch":
        """REGON jednostki JSFP (zamawiającego) — sekcja ``jsfp``."""
        return self.with_jsfp("regon", str(regon).strip())

    def with_jsfp_nip(self, nip: Union[str, int]) -> "CRUSearch":
        """NIP jednostki JSFP (zamawiającego) — sekcja ``jsfp``."""
        return self.with_jsfp("nip", str(nip).strip())

    def with_jsfp_nazwa(self, nazwa: str) -> "CRUSearch":
        """Nazwa jednostki JSFP (fragment tekstu) — sekcja ``jsfp``."""
        return self.with_jsfp("nazwa", str(nazwa).strip())

    def with_jsfp_wojewodztwo(self, wojewodztwo: str) -> "CRUSearch":
        """Województwo jednostki JSFP — sekcja ``jsfp``."""
        return self.with_jsfp("wojewodztwo", str(wojewodztwo).strip())

    def with_jsfp_miejscowosc(self, miejscowosc: str) -> "CRUSearch":
        """Miejscowość jednostki JSFP — sekcja ``jsfp``."""
        return self.with_jsfp("miejscowosc", str(miejscowosc).strip())

    def with_jsfp_kod_pocztowy(self, kod: str) -> "CRUSearch":
        """Kod pocztowy jednostki JSFP — sekcja ``jsfp``."""
        return self.with_jsfp("kodPocztowy", str(kod).strip())

    def with_jsfp_powiat(self, powiat: str) -> "CRUSearch":
        """Powiat jednostki JSFP, np. ``"Łódź"`` — sekcja ``jsfp``.

        Dopasowanie fragmentu tekstu, bez względu na wielkość liter.
        """
        return self.with_jsfp("powiat", str(powiat).strip())

    def with_jsfp_gmina(self, gmina: str) -> "CRUSearch":
        """Gmina jednostki JSFP, np. ``"Łódź-Śródmieście"`` — sekcja ``jsfp``."""
        return self.with_jsfp("gmina", str(gmina).strip())

    # -- sekcja inneStronyUmowy: TYLKO kontrahent (wykonawca) ------------------

    def with_wykonawca_regon(self, regon: Union[str, int]) -> "CRUSearch":
        """REGON kontrahenta/wykonawcy — sekcja ``inneStronyUmowy``."""
        return self.with_wykonawca("regon", str(regon).strip())

    def with_wykonawca_nip(self, nip: Union[str, int]) -> "CRUSearch":
        """NIP kontrahenta/wykonawcy — sekcja ``inneStronyUmowy``."""
        return self.with_wykonawca("nip", str(nip).strip())

    def with_wykonawca_nazwa(self, nazwa: str) -> "CRUSearch":
        """Nazwa kontrahenta/wykonawcy (fragment tekstu) — ``inneStronyUmowy``."""
        return self.with_wykonawca("nazwa", str(nazwa).strip())

    def with_wykonawca_rodzaj(self, rodzaj: str) -> "CRUSearch":
        """Rodzaj kontrahenta, np. ``"Przedsiębiorca"``, ``"Osoba fizyczna"`` — ``inneStronyUmowy``."""
        return self.with_wykonawca("rodzaj", str(rodzaj).strip())

    def with_wykonawca_imie_nazwisko(self, imie: str, nazwisko: str) -> "CRUSearch":
        """Imię i nazwisko kontrahenta (osoba fizyczna) — ``inneStronyUmowy``."""
        return self.with_wykonawca("imie", str(imie).strip()).with_wykonawca("nazwisko", str(nazwisko).strip())

    # -- sekcja daneUmowy -------------------------------------------------------

    def with_numer_umowy(self, numer: str) -> "CRUSearch":
        """Numer umowy nadany przez jednostkę — sekcja ``daneUmowy``."""
        return self.with_dane_umowy("numerUmowy", str(numer).strip())

    # -- wynik -------------------------------------------------------------------

    @property
    def filters(self) -> Dict[str, Any]:
        """Kopia filtrów sekcji domyślnej ``menuGlowne``."""
        return dict(self._sections.get(self.DEFAULT_SECTION, {}))

    @property
    def sections(self) -> Dict[str, Dict[str, Any]]:
        """Kopia wszystkich ustawionych sekcji (bez pustych)."""
        return {k: dict(v) for k, v in self._sections.items() if v}

    def to_dict(self) -> Dict[str, Any]:
        """Buduje ciało żądania POST ``/agreements/search``.

        Sekcja ``menuGlowne`` jest zawsze obecna; pozostałe sekcje
        (``jsfp``, ``daneUmowy``, ``zmianyUmowy``, ``inneStronyUmowy``, ``inne``)
        tylko gdy zostały wypełnione.
        """
        out: Dict[str, Any] = {self.DEFAULT_SECTION: dict(self._sections.get(self.DEFAULT_SECTION, {}))}
        for section in self.SECTIONS:
            if section == self.DEFAULT_SECTION:
                continue
            if self._sections.get(section):
                out[section] = dict(self._sections[section])
        return out

    #: Alias budowniczego wzorca projektowego.
    build = to_dict

    def __repr__(self) -> str:
        return f"CRUSearch({self.to_dict()!r})"
