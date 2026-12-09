"""Modele danych opisujące strony umowy i adresy (szczegóły umowy)."""

from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional


@dataclass
class Address:
    """Dane adresowe strony umowy."""

    ulica: Optional[str] = None
    numer_nieruchomosci: Optional[str] = None
    numer_lokalu: Optional[str] = None
    wojewodztwo: Optional[str] = None
    powiat: Optional[str] = None
    gmina_miasto_dzielnica: Optional[str] = None
    miejscowosc: Optional[str] = None
    kod_pocztowy: Optional[str] = None

    @classmethod
    def from_dict(cls, data: Optional[Dict[str, Any]]) -> Optional["Address"]:
        if not data:
            return None
        return cls(
            ulica=data.get("ulica"),
            numer_nieruchomosci=data.get("numerNieruchomosci"),
            numer_lokalu=data.get("numerLokalu"),
            wojewodztwo=data.get("wojewodztwo"),
            powiat=data.get("powiat"),
            gmina_miasto_dzielnica=data.get("gminaMiastoDzielnica"),
            miejscowosc=data.get("miejscowosc"),
            kod_pocztowy=data.get("kodPocztowy"),
        )

    def to_dict(self) -> Dict[str, Any]:
        return {
            "ulica": self.ulica,
            "numerNieruchomosci": self.numer_nieruchomosci,
            "numerLokalu": self.numer_lokalu,
            "wojewodztwo": self.wojewodztwo,
            "powiat": self.powiat,
            "gminaMiastoDzielnica": self.gmina_miasto_dzielnica,
            "miejscowosc": self.miejscowosc,
            "kodPocztowy": self.kod_pocztowy,
        }


@dataclass
class Party:
    """Strona umowy (jednostka sektora finansów publicznych lub kontrahent)."""

    kraj: Optional[str] = None
    rodzaj: Optional[str] = None  # np. "JSFP", "Osoba fizyczna", "Przedsiębiorca"
    nazwa: Optional[str] = None
    nip: Optional[str] = None
    regon: Optional[str] = None
    imie: Optional[str] = None
    nazwisko: Optional[str] = None
    czy_konsorcjum: Optional[bool] = None
    adres: Optional[Address] = None
    niejawnosc_strony: Optional[str] = None

    @classmethod
    def from_dict(cls, data: Dict[str, Any]) -> "Party":
        return cls(
            kraj=data.get("kraj"),
            rodzaj=data.get("rodzaj"),
            nazwa=data.get("nazwa"),
            nip=data.get("nip"),
            regon=data.get("regon"),
            imie=data.get("imie"),
            nazwisko=data.get("nazwisko"),
            czy_konsorcjum=data.get("czyKonsorcjum"),
            adres=Address.from_dict(data.get("daneAdresowe")),
            niejawnosc_strony=data.get("niejawnoscStrony"),
        )

    @property
    def display_name(self) -> str:
        """Nazwa wyświetlana strony (nazwa firmy/instytucji lub imię i nazwisko)."""
        if self.nazwa:
            return self.nazwa
        return " ".join(p for p in (self.imie, self.nazwisko) if p) or "(brak danych)"

    def to_dict(self) -> Dict[str, Any]:
        return {
            "kraj": self.kraj,
            "rodzaj": self.rodzaj,
            "nazwa": self.nazwa,
            "nip": self.nip,
            "regon": self.regon,
            "imie": self.imie,
            "nazwisko": self.nazwisko,
            "czyKonsorcjum": self.czy_konsorcjum,
            "daneAdresowe": self.adres.to_dict() if self.adres else None,
            "niejawnoscStrony": self.niejawnosc_strony,
        }


def parties_from_list(data: Optional[List[Dict[str, Any]]]) -> List[Party]:
    """Konwertuje listę stron umowy z odpowiedzi API na listę obiektów Party."""
    if not data:
        return []
    return [Party.from_dict(item) for item in data]
