"""Pomocnicze klasy do testów jednostkowych (fałszywa sesja HTTP, bez sieci)."""

from __future__ import annotations

import json
from typing import Any, Callable, Dict, List, Optional


class FakeResponse:
    def __init__(self, status_code: int = 200, payload: Any = None, text: Optional[str] = None, headers: Optional[Dict[str, str]] = None):
        self.status_code = status_code
        self._payload = payload
        self.text = text if text is not None else json.dumps(payload, ensure_ascii=False)
        self.headers = headers or {}

    def json(self) -> Any:
        if self._payload is None:
            raise ValueError("No JSON")
        return self._payload


class FakeSession:
    """Minimalna atrapa requests.Session.

    ``handler`` otrzymuje (method, url, params, json_body) i zwraca FakeResponse
    albo listę FakeResponse (kolejne odpowiedzi dla kolejnych wywołań).
    """

    def __init__(self, handler: Callable[..., Any]):
        self.handler = handler
        self.headers: Dict[str, str] = {}
        self.calls: List[Dict[str, Any]] = []
        self.closed = False

    def request(self, method: str, url: str, **kwargs: Any) -> FakeResponse:
        call = {
            "method": method,
            "url": url,
            "params": kwargs.get("params"),
            "json": kwargs.get("json"),
            "timeout": kwargs.get("timeout"),
            "headers": kwargs.get("headers"),
        }
        self.calls.append(call)
        result = self.handler(method, url, kwargs.get("params"), kwargs.get("json"))
        if isinstance(result, list):
            return result.pop(0)
        if isinstance(result, Exception):
            raise result
        return result

    def close(self) -> None:
        self.closed = True


SUMMARY_PAGE = {
    "content": [
        {
            "idUmowy": "0011f69c-04c5-4d58-94a3-b6977bbfab1f",
            "nazwa": "UNIWERSYTET ŁÓDZKI",
            "regon": "000001287",
            "dataZawarciaUmowy": "14.11.2026",
            "dataZakonczeniaUmowy": None,
            "wartoscPrzedmiotuUmowy": 1000,
            "przedmiotUmowy": "Przygotowanie materiałów",
            "statusUmowy": "Aktywna",
        },
        {
            "idUmowy": "0074aca3-6475-4175-964d-d6755dbdda5e",
            "nazwa": "UNIWERSYTET IM. ADAMA MICKIEWICZA W POZNANIU",
            "regon": "000001293",
            "dataZawarciaUmowy": "25.08.2026",
            "dataZakonczeniaUmowy": "28.11.2026",
            "wartoscPrzedmiotuUmowy": 219.8,
            "przedmiotUmowy": "Opieka nad studentką",
            "statusUmowy": "Nieaktywna",
        },
    ],
    "totalElements": 4361,
    "totalMatchingElements": 4361,
    "offset": 0,
    "limit": 2,
}

AGREEMENT_DETAIL = {
    "idUmowy": "0011f69c-04c5-4d58-94a3-b6977bbfab1f",
    "podstawoweDane": {
        "statusUmowy": "Aktywna",
        "numerUmowy": "UZ/306/219/11/2026",
        "brakNumeruUmowy": False,
        "dataZawarciaUmowy": "14.11.2026",
        "dataZakonczeniaUmowy": None,
    },
    "okresObowiazywania": {"umowaNaCzasNieoznaczony": False, "okres": "2 dni"},
    "szczegolyUmowy": {
        "przedmiotUmowy": "Przygotowanie materiałów oraz wygłoszenie wykładu",
        "niejawnoscPrzedmiotu": None,
        "wartoscPrzedmiotu": 1000,
        "niejawnoscWartosciPrzedmiotu": None,
        "opisWartosciPrzedmiotu": None,
    },
    "stronyUmowy": [
        {
            "kraj": "Polska",
            "rodzaj": "JSFP",
            "nazwa": "UNIWERSYTET ŁÓDZKI",
            "nip": "7240003243",
            "regon": "000001287",
            "imie": None,
            "nazwisko": None,
            "czyKonsorcjum": None,
            "daneAdresowe": {
                "ulica": "ul. Prezydenta Gabriela Narutowicza",
                "numerNieruchomosci": "68",
                "numerLokalu": None,
                "wojewodztwo": "ŁÓDZKIE",
                "powiat": "Łódź",
                "gminaMiastoDzielnica": "Łódź-Śródmieście",
                "miejscowosc": "Łódź",
                "kodPocztowy": "90-136",
            },
            "niejawnoscStrony": None,
        },
        {
            "kraj": "Polska",
            "rodzaj": "Osoba fizyczna",
            "nazwa": None,
            "nip": None,
            "regon": None,
            "imie": "Dariusz",
            "nazwisko": "Makowski",
            "czyKonsorcjum": False,
            "daneAdresowe": None,
            "niejawnoscStrony": None,
        },
    ],
    "finansowanaZeSrodkow": False,
    "zmianyUmowy": [],
    "dataPublikacji": "28.11.2026",
    "dataPublikacjiOstatniejZmiany": None,
}
