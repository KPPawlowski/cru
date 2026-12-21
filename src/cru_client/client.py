"""Klasa CRU — klient publicznego API Centralnego Rejestru Umów JSFP.

Przykład::

    from cru_client import CRU, CRUSearch

    cru = CRU()
    kryteria = CRUSearch().with_regon("000001287").with_przedmiot_umowy("materiały")
    umowy = cru.search(kryteria, limit=10)          # lista obiektów Contract (streszczenia)
    for umowa in umowy:
        umowa.get()                                  # dopiero teraz odpytanie o pełną umowę
        print(umowa.numer_umowy, umowa.strony_umowy)

Biblioteka korzysta wyłącznie z publicznego, tylko-do-odczytu endpointu
``https://rejestrumow.gov.pl/api-dp/v1`` — zgodnie z warunkami korzystania
z serwisu (rejestr jest jawny na podstawie art. 34 ustawy o finansach
publicznych). Żądania są ograniczane (throttle) i ponawiane z rosnącym
opóźnieniem przy limicie żądań (rate limiting).
"""

from __future__ import annotations

import random
import threading
import time
import urllib.parse
import warnings
from typing import Any, Dict, Iterator, List, Optional, Tuple, Union

import requests

from ._version import __version__
from .contract import Contract
from .exceptions import (
    CRUConnectionError,
    CRUError,
    CRUHTTPError,
    CRUNotFoundError,
    CRURateLimitError,
    CRUServerError,
    CRUTimeout,
)
from .search import CRUSearch

#: Maksymalna liczba rekordów na stronę narzucana przez serwis.
MAX_PAGE_SIZE = 50

#: Maksymalny offset obsługiwany przez wyszukiwarkę serwisu (powyżej zwraca pustą stronę).
MAX_SEARCH_OFFSET = 10_000

#: Tekst komunikatu zwracanego przez serwis przy przekroczeniu limitu żądań.
_RATE_LIMIT_MARKER = "Przekroczono limit"


def _is_rate_limited(status_code: int, payload: Any, text: str) -> bool:
    """Rozpoznaje odpowiedź o przekroczeniu limitu żądań bez fałszywych alarmów w treści umów."""
    if status_code == 429:
        return True
    if status_code == 200:
        if isinstance(payload, dict) and "content" not in payload and "idUmowy" not in payload:
            err_text = f"{payload.get('error') or ''} {payload.get('message') or ''}"
            return _RATE_LIMIT_MARKER in err_text
        return False
    return _RATE_LIMIT_MARKER in text


def _header_safe(value: str) -> str:
    """Nagłówki HTTP muszą być kodowalne latin-1 — znaki spoza (np. polskie) zastępujemy '?'.

    Zapobiega UnicodeEncodeError z urllib3 przy własnym User-Agent z polskimi znakami.
    """
    return value.encode("latin-1", "replace").decode("latin-1")


class CRU:
    """Klient Centralnego Rejestru Umów (rejestrumow.gov.pl).

    Argumenty:
        base_url: adres bazowy publicznego API (domyślnie
            ``https://rejestrumow.gov.pl/api-dp/v1``).
        timeout: limit czasu pojedynczego żądania w sekundach.
        max_retries: maksymalna liczba ponowień żądania przy błędach
            przejściowych (limit żądań, timeout, błąd 5xx).
        backoff_factor: mnożnik wykładniczego opóźnienia między ponowieniami
            (opóźnienie bazowe = ``backoff_factor * 2 ** próba`` sekund + losowy jitter).
        max_retry_after: maksymalny czas oczekiwania z nagłówka ``Retry-After`` w sekundach.
        min_request_interval: minimalny odstęp między kolejnymi żądaniami
            w sekundach (uprzejme ograniczanie częstotliwości, zgodnie
            z warunkami korzystania serwisu).
        user_agent: własny nagłówek ``User-Agent`` (zalecane podanie kontaktu).
        session: własna sesja ``requests.Session`` (np. do testów lub
            współdzielenia puli połączeń). Przekazana sesja nie jest modyfikowana
            ani zamykana przez :meth:`close`.
    """

    DEFAULT_BASE_URL = "https://rejestrumow.gov.pl/api-dp/v1"

    def __init__(
        self,
        base_url: str = DEFAULT_BASE_URL,
        *,
        timeout: float = 30.0,
        max_retries: int = 5,
        backoff_factor: float = 1.0,
        max_retry_after: float = 60.0,
        min_request_interval: float = 0.5,
        user_agent: Optional[str] = None,
        session: Optional[requests.Session] = None,
    ) -> None:
        self.base_url = base_url.rstrip("/")
        self.timeout = timeout
        self.max_retries = max(0, int(max_retries))
        self.backoff_factor = max(0.0, float(backoff_factor))
        self.max_retry_after = max(0.0, float(max_retry_after))
        self.min_request_interval = max(0.0, float(min_request_interval))
        self._owns_session = session is None
        self._session = session if session is not None else requests.Session()
        self._headers = {
            "Accept": "application/json",
            "User-Agent": _header_safe(
                user_agent or f"cru-client/{__version__} (Python requests; publiczne API CRU)"
            ),
        }
        if self._owns_session:
            self._session.headers.update(self._headers)
        self._throttle_lock = threading.Lock()
        self._pagination_lock = threading.Lock()
        self._last_request_at = 0.0
        # stan paginacji dla search_next_page(): {"body", "limit", "next_offset"}
        self._pagination_state: Optional[Dict[str, Any]] = None

    # ------------------------------------------------------------------
    # Publiczne API
    # ------------------------------------------------------------------

    def search(
        self,
        kryteria: Union[CRUSearch, Dict[str, Any]],
        *,
        limit: int = MAX_PAGE_SIZE,
        offset: int = 0,
    ) -> List[Contract]:
        """Wyszukuje umowy w rejestrze i zwraca listę obiektów :class:`Contract`.

        Argumenty:
            kryteria: obiekt :class:`CRUSearch` zbudowany metodami ``with_*``
                (lub słownik filtrów — wtedy jest pakowany do ``menuGlowne``).
            limit: liczba wyników na stronę (serwis narzuca maks. 50).
            offset: od którego rekordu zacząć (paginacja).

        Zwraca:
            Lista obiektów :class:`Contract` zawierających wyłącznie dane
            streszczenia. Pełne dane każdej umowy pobiera dopiero
            :meth:`Contract.get`.

        Uwaga: każde wywołanie ``search`` zapamiętuje stan paginacji —
        kolejne strony można pobierać przez :meth:`search_next_page`.
        """
        body = self._prepare_body(kryteria)
        limit = max(1, min(int(limit), MAX_PAGE_SIZE))
        offset = max(0, int(offset))
        contracts, _ = self._search_page_with_total(body, limit, offset)
        with self._pagination_lock:
            self._pagination_state = {
                "body": body,
                "limit": limit,
                "next_offset": offset + len(contracts),
            }
        return contracts

    def search_next_page(self) -> List[Contract]:
        """Zwraca kolejną stronę wyników ostatniego wywołania :meth:`search`.

        Po każdym ``cru.search(kryteria, limit=50)`` można wołać
        ``cru.search_next_page()``, aby pobrać następne strony (offset rośnie
        o rozmiar poprzedniej strony). Gdy wyniki się skończą, zwraca ``[]``.

        Rzuca:
            CRUError: gdy nie wykonano jeszcze żadnego ``search()``.
        """
        with self._pagination_lock:
            state = self._pagination_state
        if state is None:
            raise CRUError(
                "Nie wykonano jeszcze żadnego wyszukiwania — najpierw wywołaj cru.search(kryteria)."
            )
        contracts, _ = self._search_page_with_total(state["body"], state["limit"], state["next_offset"])
        with self._pagination_lock:
            self._pagination_state = {**state, "next_offset": state["next_offset"] + len(contracts)}
        return contracts

    def reset_pagination(self) -> None:
        """Czyści zapamiętany stan paginacji (``search_next_page`` znów zgłosi błąd)."""
        with self._pagination_lock:
            self._pagination_state = None

    def _search_page_with_total(
        self, body: Dict[str, Any], limit: int, offset: int
    ) -> Tuple[List[Contract], Optional[int]]:
        """Wewnętrzne: jedna strona wyszukiwania oraz ``totalMatchingElements``."""
        data = self._request(
            "POST",
            "/agreements/search",
            params={"offset": offset, "limit": limit},
            json_body=body,
        )
        content = data.get("content") or []
        raw_total = data.get("totalMatchingElements")
        total = int(raw_total) if raw_total is not None else None
        return [Contract(self, summary=item) for item in content], total

    def _search_page(self, body: Dict[str, Any], limit: int, offset: int) -> List[Contract]:
        """Wewnętrzne: jedna strona wyszukiwania bez ruszania stanu paginacji."""
        contracts, _ = self._search_page_with_total(body, limit, offset)
        return contracts

    def search_iter(
        self,
        kryteria: Union[CRUSearch, Dict[str, Any]],
        *,
        page_size: int = MAX_PAGE_SIZE,
        max_results: Optional[int] = None,
    ) -> Iterator[Contract]:
        """Generator przechodzący strona po stronie przez wszystkie wyniki.

        Argumenty:
            kryteria: jak w :meth:`search`.
            page_size: rozmiar strony (maks. 50).
            max_results: opcjonalny limit łącznej liczby zwróconych umów.
        """
        page_size = max(1, min(int(page_size), MAX_PAGE_SIZE))
        body = self._prepare_body(kryteria)
        offset = 0
        yielded = 0
        warned_limit = False
        while True:
            if max_results is not None and yielded >= max_results:
                return
            if offset >= MAX_SEARCH_OFFSET:
                if not warned_limit:
                    warnings.warn(
                        f"Osiągnięto limit wyszukiwarki serwisu ({MAX_SEARCH_OFFSET} rekordów). "
                        "Wyniki mogą być niepełne — zawęź kryteria (np. podziel zakres dat).",
                        UserWarning,
                        stacklevel=2,
                    )
                return
            page, total = self._search_page_with_total(body, page_size, offset)
            if not page:
                if total is not None and total > offset and offset >= MAX_SEARCH_OFFSET and not warned_limit:
                    warnings.warn(
                        f"Osiągnięto limit wyszukiwarki serwisu ({MAX_SEARCH_OFFSET} z {total} rekordów). "
                        "Wyniki są niepełne — zawęź kryteria (np. podziel zakres dat).",
                        UserWarning,
                        stacklevel=2,
                    )
                return
            for contract in page:
                if max_results is not None and yielded >= max_results:
                    return
                yield contract
                yielded += 1
            offset += len(page)
            if total is not None and offset >= total:
                return
            if total is not None and total > MAX_SEARCH_OFFSET and offset >= MAX_SEARCH_OFFSET and not warned_limit:
                warned_limit = True
                warnings.warn(
                    f"Osiągnięto limit wyszukiwarki serwisu ({MAX_SEARCH_OFFSET} z {total} rekordów). "
                    "Wyniki są niepełne — zawęź kryteria (np. podziel zakres dat).",
                    UserWarning,
                    stacklevel=2,
                )
                return

    def count(self, kryteria: Union[CRUSearch, Dict[str, Any]]) -> int:
        """Zwraca łączną liczbę umów spełniających kryteria (``totalMatchingElements``)."""
        body = self._prepare_body(kryteria)
        data = self._request("POST", "/agreements/search", params={"offset": 0, "limit": 1}, json_body=body)
        return int(data.get("totalMatchingElements", 0))

    def contract(self, id_umowy: str) -> Contract:
        """Tworzy obiekt :class:`Contract` dla podanego identyfikatora umowy.

        Obiekt jest „pusty” — dane pobiera dopiero :meth:`Contract.get`.
        """
        if not id_umowy:
            raise ValueError("id_umowy nie może być puste.")
        return Contract(self, id_umowy=str(id_umowy))

    # ------------------------------------------------------------------
    # Wywołania HTTP (używane też przez Contract.get)
    # ------------------------------------------------------------------

    def _fetch_agreement(self, id_umowy: str) -> Dict[str, Any]:
        """Pobiera pełne szczegóły jednej umowy: GET /agreement/{idUmowy}."""
        encoded_id = urllib.parse.quote(str(id_umowy), safe="")
        return self._request("GET", f"/agreement/{encoded_id}")

    @staticmethod
    def _prepare_body(kryteria: Union[CRUSearch, Dict[str, Any]]) -> Dict[str, Any]:
        """Zamienia kryteria na ciało żądania (sekcje ``menuGlowne``/``jsfp``/...)."""
        if isinstance(kryteria, CRUSearch):
            return kryteria.to_dict()
        if isinstance(kryteria, dict):
            if any(key in CRUSearch.SECTIONS for key in kryteria):
                return dict(kryteria)  # już w formacie sekcji
            return {CRUSearch.DEFAULT_SECTION: dict(kryteria)}
        raise TypeError(
            f"kryteria musi być CRUSearch lub dict, otrzymano {type(kryteria).__name__}"
        )

    def _throttle(self) -> None:
        """Wymusza minimalny odstęp między żądaniami (rate limiting po stronie klienta)."""
        if self.min_request_interval <= 0:
            return
        with self._throttle_lock:
            wait = self.min_request_interval - (time.monotonic() - self._last_request_at)
            if wait > 0:
                time.sleep(wait)
            self._last_request_at = time.monotonic()

    def _request(
        self,
        method: str,
        path: str,
        *,
        params: Optional[Dict[str, Any]] = None,
        json_body: Optional[Dict[str, Any]] = None,
    ) -> Dict[str, Any]:
        """Wykonuje żądanie HTTP z throttle'm i ponowieniami przy błędach przejściowych."""
        url = f"{self.base_url}{path}"
        last_error: Optional[Exception] = None
        req_kwargs: Dict[str, Any] = {
            "params": params,
            "json": json_body,
            "timeout": self.timeout,
        }
        if not self._owns_session:
            req_kwargs["headers"] = self._headers

        for attempt in range(self.max_retries + 1):
            self._throttle()
            try:
                response = self._session.request(method, url, **req_kwargs)
            except requests.Timeout as exc:
                last_error = CRUTimeout(f"Przekroczono limit czasu żądania {method} {path}: {exc}")
                retryable = True
            except requests.ConnectionError as exc:
                last_error = CRUConnectionError(f"Błąd połączenia z {url}: {exc}")
                retryable = True
            except requests.RequestException as exc:
                last_error = CRUConnectionError(f"Błąd żądania {method} {path}: {exc}")
                retryable = False
            else:
                text = response.text or ""
                if response.status_code == 200:
                    try:
                        parsed = response.json()
                    except ValueError as exc:
                        raise CRUHTTPError(
                            f"Niepoprawna odpowiedź JSON z {path}: {exc}",
                            status_code=response.status_code,
                            path=path,
                            raw=text,
                        ) from exc
                    if not isinstance(parsed, dict):
                        raise CRUHTTPError(
                            f"Nieoczekiwany format odpowiedzi JSON z {path}: oczekiwano obiektu, otrzymano {type(parsed).__name__}",
                            status_code=response.status_code,
                            path=path,
                            raw=text,
                        )
                    if not _is_rate_limited(response.status_code, parsed, text):
                        return parsed
                    payload = parsed
                else:
                    try:
                        raw_payload = response.json()
                    except ValueError:
                        raw_payload = {}
                    payload = raw_payload if isinstance(raw_payload, dict) else {}

                message = str(payload.get("message") or payload.get("error") or text[:500])

                if _is_rate_limited(response.status_code, payload, text):
                    last_error = CRURateLimitError(
                        message, status_code=response.status_code, path=path, raw=text
                    )
                    retryable = True
                    retry_after = response.headers.get("Retry-After")
                    if retry_after and attempt < self.max_retries:
                        try:
                            wait_sec = min(max(0.0, float(retry_after)), self.max_retry_after)
                            time.sleep(wait_sec)
                            continue
                        except ValueError:
                            pass
                elif response.status_code == 404:
                    raise CRUNotFoundError(message, status_code=404, path=path, raw=text)
                elif response.status_code >= 500:
                    last_error = CRUServerError(message, status_code=response.status_code, path=path, raw=text)
                    retryable = True
                else:
                    raise CRUHTTPError(message, status_code=response.status_code, path=path, raw=text)

            if not retryable or attempt >= self.max_retries:
                assert last_error is not None
                raise last_error
            base_delay = self.backoff_factor * (2 ** attempt)
            jitter = random.uniform(0.0, 0.25 * base_delay) if base_delay > 0 else 0.0
            time.sleep(base_delay + jitter)

        assert last_error is not None  # pragma: no cover
        raise last_error  # pragma: no cover

    # ------------------------------------------------------------------

    def close(self) -> None:
        """Zamyka sesję HTTP (tylko jeśli została utworzona przez klienta)."""
        if self._owns_session:
            self._session.close()

    def __enter__(self) -> "CRU":
        return self

    def __exit__(self, *exc_info: Any) -> None:
        self.close()

    def __repr__(self) -> str:
        return f"CRU(base_url={self.base_url!r})"
