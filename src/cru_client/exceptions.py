"""Wyjątki zgłaszane przez bibliotekę cru-client."""

from __future__ import annotations

from typing import Any, Optional


class CRUError(Exception):
    """Bazowy wyjątek biblioteki cru-client."""


class CRUConnectionError(CRUError):
    """Błąd połączenia z serwerem rejestrumow.gov.pl (DNS, TCP, TLS)."""


class CRUTimeout(CRUConnectionError):
    """Przekroczono limit czasu oczekiwania na odpowiedź serwera."""


class CRUHTTPError(CRUError):
    """Serwer odpowiedział kodem HTTP innym niż 200.

    Atrybuty:
        status_code: kod HTTP odpowiedzi (np. 401, 500).
        message: komunikat błędu zwrócony przez serwer (pole ``message``
            odpowiedzi JSON) lub pusty string.
        path: ścieżka żądania, które zakończyło się błędem.
        raw: surowa treść odpowiedzi (tekst).
    """

    def __init__(
        self,
        message: str,
        *,
        status_code: Optional[int] = None,
        path: Optional[str] = None,
        raw: Optional[Any] = None,
    ) -> None:
        self.status_code = status_code
        self.message = message
        self.path = path
        self.raw = raw
        super().__init__(f"HTTP {status_code}: {message}" if status_code else message)


class CRURateLimitError(CRUHTTPError):
    """Przekroczono limit żądań do serwisu (rate limiting).

    Biblioteka automatycznie ponawia żądanie z rosnącym opóźnieniem
    (exponential backoff); wyjątek pojawia się dopiero po wyczerpaniu
    liczby prób (``max_retries`` konstruktora :class:`~cru_client.CRU`).
    """


class CRUNotFoundError(CRUHTTPError):
    """Nie znaleziono zasobu (np. umowy o podanym identyfikatorze)."""


class CRUServerError(CRUHTTPError):
    """Błąd po stronie serwera (kody 5xx)."""
