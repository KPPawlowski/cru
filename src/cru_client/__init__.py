"""cru-client — klient Python API Centralnego Rejestru Umów JSFP (rejestrumow.gov.pl).

Szybki start::

    from cru_client import CRU, CRUSearch

    cru = CRU()
    kryteria = CRUSearch().with_regon("000001287").with_wartosc_od(10_000)
    for umowa in cru.search(kryteria, limit=10):
        umowa.get()  # leniwe pobranie pełnych danych umowy z serwera
        print(umowa.numer_umowy, umowa.wartosc_przedmiotu, [s.display_name for s in umowa.strony_umowy])
"""

from ._version import __version__
from .client import CRU, MAX_PAGE_SIZE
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
from .models import Address, Party
from .search import CRUSearch

__all__ = [
    "CRU",
    "CRUSearch",
    "Contract",
    "Party",
    "Address",
    "MAX_PAGE_SIZE",
    "CRUError",
    "CRUConnectionError",
    "CRUTimeout",
    "CRUHTTPError",
    "CRURateLimitError",
    "CRUNotFoundError",
    "CRUServerError",
    "__version__",
]
