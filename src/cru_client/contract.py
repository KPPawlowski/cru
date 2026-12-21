"""Klasa Contract — pojedyncza umowa z Centralnego Rejestru Umów.

Obiekt ``Contract`` zwracany przez :meth:`cru_client.CRU.search` zawiera
tylko dane streszczenia (lista wyników). Pełne dane umowy są pobierane
z serwera dopiero po wywołaniu metody :meth:`Contract.get` (leniwe
ładowanie, lazy loading) — dopiero wtedy wykonywane jest odpytanie
``GET /api-dp/v1/agreement/{idUmowy}``.
"""

from __future__ import annotations

import datetime as _dt
from decimal import Decimal, InvalidOperation
from typing import TYPE_CHECKING, Any, Dict, List, Optional

from .models import Party, parties_from_list

if TYPE_CHECKING:  # pragma: no cover
    from .client import CRU


def _parse_date(value: Any) -> Optional[_dt.date]:
    """Parsuje datę w formacie ``DD.MM.YYYY`` lub ``YYYY-MM-DD`` zwracanym przez serwis."""
    if not value or not isinstance(value, str):
        return None
    text = value.strip()
    for fmt in ("%d.%m.%Y", "%Y-%m-%d"):
        try:
            return _dt.datetime.strptime(text, fmt).date()
        except ValueError:
            continue
    return None


def _parse_decimal(value: Any) -> Optional[Decimal]:
    if value is None or isinstance(value, bool):
        return None
    try:
        dec = Decimal(str(value))
    except (InvalidOperation, ValueError, TypeError):
        return None
    return dec if dec.is_finite() else None


class Contract:
    """Umowa (kontrakt) z Centralnego Rejestru Umów JSFP.

    Atrybuty z listy wyników (dostępne od razu po ``search``):

        - ``id_umowy`` — identyfikator umowy (UUID) używany do pobrania szczegółów,
        - ``nazwa`` — nazwa jednostki publikującej (z pola ``nazwa`` streszczenia),
        - ``regon`` — REGON jednostki publikującej,
        - ``data_zawarcia_umowy`` — ``datetime.date``,
        - ``data_zakonczenia_umowy`` — ``datetime.date`` lub ``None``,
        - ``wartosc_przedmiotu_umowy`` — ``Decimal`` (PLN) lub ``None``,
        - ``przedmiot_umowy`` — tekst przedmiotu umowy,
        - ``status_umowy`` — np. ``"Aktywna"`` / ``"Nieaktywna"``.

    Pozostałe atrybuty są wypełniane dopiero przez :meth:`get`.
    """

    def __init__(
        self,
        client: "CRU",
        summary: Optional[Dict[str, Any]] = None,
        id_umowy: Optional[str] = None,
    ) -> None:
        self._client = client
        self._loaded = False
        self._raw: Dict[str, Any] = {}

        summary = summary or {}
        self.id_umowy: Optional[str] = summary.get("idUmowy") or id_umowy

        # --- dane ze streszczenia (lista wyników) ---
        self.nazwa: Optional[str] = summary.get("nazwa")
        self.regon: Optional[str] = summary.get("regon")
        self.data_zawarcia_umowy: Optional[_dt.date] = _parse_date(summary.get("dataZawarciaUmowy"))
        self.data_zakonczenia_umowy: Optional[_dt.date] = _parse_date(summary.get("dataZakonczeniaUmowy"))
        self.wartosc_przedmiotu_umowy: Optional[Decimal] = _parse_decimal(summary.get("wartoscPrzedmiotuUmowy"))
        self.przedmiot_umowy: Optional[str] = summary.get("przedmiotUmowy")
        self.status_umowy: Optional[str] = summary.get("statusUmowy")

        # --- dane szczegółowe (wypełnia get()) ---
        self.numer_umowy: Optional[str] = None
        self.brak_numeru_umowy: Optional[bool] = None
        self.umowa_na_czas_nieoznaczony: Optional[bool] = None
        self.okres_obowiazywania: Optional[str] = None
        self.wartosc_przedmiotu: Optional[Decimal] = None
        self.opis_wartosci_przedmiotu: Optional[str] = None
        self.niejawnosc_przedmiotu: Optional[str] = None
        self.niejawnosc_wartosci_przedmiotu: Optional[str] = None
        self.strony_umowy: List[Party] = []
        self.finansowana_ze_srodkow_publicznych: Optional[bool] = None
        self.zmiany_umowy: List[Dict[str, Any]] = []
        self.data_publikacji: Optional[_dt.date] = None
        self.data_publikacji_ostatniej_zmiany: Optional[_dt.date] = None

    # ------------------------------------------------------------------

    @property
    def loaded(self) -> bool:
        """Czy pełne dane umowy zostały już pobrane z serwera (przez :meth:`get`)."""
        return self._loaded

    @property
    def jednostki(self) -> List[Party]:
        """Wszystkie jednostki JSFP (zamawiający) będące stronami umowy. Po :meth:`get`."""
        return [p for p in self.strony_umowy if (p.rodzaj or "").upper() == "JSFP"]

    @property
    def jednostka(self) -> Optional[Party]:
        """Jednostka JSFP (zamawiający) jako strona umowy — dostępne po :meth:`get`.

        Przed ``get()`` zwraca ``None`` (streszczenie z wyszukiwania nie
        zawiera danych stron umowy — stąd leniwe ``get()``).
        """
        jednostki = self.jednostki
        return jednostki[0] if jednostki else None

    @property
    def kontrahenci(self) -> List[Party]:
        """Kontrahenci (wykonawcy) umowy — strony inne niż jednostka JSFP. Po :meth:`get`."""
        return [p for p in self.strony_umowy if (p.rodzaj or "").upper() != "JSFP"]

    @property
    def kontrahent(self) -> Optional[Party]:
        """Pierwszy kontrahent (wykonawca) umowy — skrót dla ``kontrahenci[0]``. Po :meth:`get`."""
        kontrahenci = self.kontrahenci
        return kontrahenci[0] if kontrahenci else None

    #: Alias: ``umowa.wykonawca`` == ``umowa.kontrahent``.
    wykonawca = kontrahent

    def get(self, refresh: bool = False) -> "Contract":
        """Pobiera pełne dane umowy z serwera i wypełnia nimi obiekt.

        Dopiero to wywołanie wykonuje odpytanie serwisu
        (``GET /api-dp/v1/agreement/{idUmowy}``); wyniki ``search`` tego nie robią.

        Argumenty:
            refresh: gdy ``True``, dane są pobierane ponownie nawet jeśli
                obiekt został już wcześniej załadowany.

        Zwraca:
            ``self`` (można łańcuchować: ``umowa = kontrakt.get()``).
        """
        if self._loaded and not refresh:
            return self
        if not self.id_umowy:
            raise ValueError("Brak identyfikatora umowy (id_umowy) — nie można pobrać szczegółów.")
        data = self._client._fetch_agreement(self.id_umowy)
        self._populate(data)
        self._loaded = True
        return self

    # ------------------------------------------------------------------

    def _populate(self, data: Dict[str, Any]) -> None:
        """Wypełnia pola obiektu na podstawie pełnej odpowiedzi API."""
        self._raw = data
        self.id_umowy = data.get("idUmowy") or self.id_umowy

        podstawowe = data.get("podstawoweDane") or {}
        self.status_umowy = podstawowe.get("statusUmowy") or self.status_umowy
        self.numer_umowy = podstawowe.get("numerUmowy")
        self.brak_numeru_umowy = podstawowe.get("brakNumeruUmowy")
        self.data_zawarcia_umowy = _parse_date(podstawowe.get("dataZawarciaUmowy")) or self.data_zawarcia_umowy
        self.data_zakonczenia_umowy = _parse_date(podstawowe.get("dataZakonczeniaUmowy")) or self.data_zakonczenia_umowy

        okres = data.get("okresObowiazywania") or {}
        self.umowa_na_czas_nieoznaczony = okres.get("umowaNaCzasNieoznaczony")
        self.okres_obowiazywania = okres.get("okres")

        szczegoly = data.get("szczegolyUmowy") or {}
        self.przedmiot_umowy = szczegoly.get("przedmiotUmowy") or self.przedmiot_umowy
        self.niejawnosc_przedmiotu = szczegoly.get("niejawnoscPrzedmiotu")
        self.wartosc_przedmiotu = _parse_decimal(szczegoly.get("wartoscPrzedmiotu"))
        if self.wartosc_przedmiotu is not None:
            self.wartosc_przedmiotu_umowy = self.wartosc_przedmiotu
        self.niejawnosc_wartosci_przedmiotu = szczegoly.get("niejawnoscWartosciPrzedmiotu")
        self.opis_wartosci_przedmiotu = szczegoly.get("opisWartosciPrzedmiotu")

        self.strony_umowy = parties_from_list(data.get("stronyUmowy"))
        if self.jednostka is not None:
            if not self.nazwa:
                self.nazwa = self.jednostka.nazwa
            if not self.regon:
                self.regon = self.jednostka.regon
        self.finansowana_ze_srodkow_publicznych = data.get("finansowanaZeSrodkow")
        self.zmiany_umowy = data.get("zmianyUmowy") or []
        self.data_publikacji = _parse_date(data.get("dataPublikacji"))
        self.data_publikacji_ostatniej_zmiany = _parse_date(data.get("dataPublikacjiOstatniejZmiany"))

    # ------------------------------------------------------------------

    @property
    def raw(self) -> Dict[str, Any]:
        """Surowa odpowiedź serwera (pusta ``{}`` przed wywołaniem :meth:`get`)."""
        return self._raw

    def to_dict(self, load: bool = False) -> Dict[str, Any]:
        """Słownik z wszystkimi aktualnie dostępnymi danymi umowy.

        Argumenty:
            load: gdy ``True`` i obiekt nie został jeszcze załadowany, najpierw
                wykonuje :meth:`get` (czyli odpytuje serwer) — wtedy słownik
                zawiera też ``jednostka``, ``kontrahent`` i ``kontrahenci``.
                Domyślnie ``False``: bez ``get()`` zwracane jest samo streszczenie.
        """
        if load and not self._loaded:
            self.get()
        if self._loaded and self._raw:
            out = dict(self._raw)
            out["jednostka"] = self.jednostka.to_dict() if self.jednostka else None
            out["kontrahent"] = self.kontrahent.to_dict() if self.kontrahent else None
            out["kontrahenci"] = [p.to_dict() for p in self.kontrahenci]
            return out
        return {
            "idUmowy": self.id_umowy,
            "nazwa": self.nazwa,
            "regon": self.regon,
            "dataZawarciaUmowy": self.data_zawarcia_umowy.isoformat() if self.data_zawarcia_umowy else None,
            "dataZakonczeniaUmowy": self.data_zakonczenia_umowy.isoformat() if self.data_zakonczenia_umowy else None,
            "wartoscPrzedmiotuUmowy": str(self.wartosc_przedmiotu_umowy) if self.wartosc_przedmiotu_umowy is not None else None,
            "przedmiotUmowy": self.przedmiot_umowy,
            "statusUmowy": self.status_umowy,
        }

    def __eq__(self, other: object) -> bool:
        if not isinstance(other, Contract):
            return NotImplemented
        if self.id_umowy is None or other.id_umowy is None:
            return self is other
        return self.id_umowy == other.id_umowy

    def __hash__(self) -> int:
        if self.id_umowy is None:
            return id(self)
        return hash(self.id_umowy)

    def __repr__(self) -> str:
        stan = "loaded" if self._loaded else "summary"
        przedmiot = self.przedmiot_umowy or ""
        if len(przedmiot) > 60:
            przedmiot = przedmiot[:60] + "..."
        return (
            f"Contract(id_umowy={self.id_umowy!r}, nazwa={self.nazwa!r}, "
            f"przedmiot={przedmiot!r}, status={self.status_umowy!r}, "
            f"wartosc={self.wartosc_przedmiotu_umowy}, [{stan}])"
        )
