"""Test integracyjny przeciwko żywemu API rejestrumow.gov.pl.

Uruchamiany tylko gdy zmienna środowiskowa CRU_INTEGRATION=1, np.::

    CRU_INTEGRATION=1 python -m unittest tests.test_integration -v
"""

import os
import unittest

from cru_client import CRU, CRUSearch

INTEGRATION = os.environ.get("CRU_INTEGRATION") == "1"


@unittest.skipUnless(INTEGRATION, "wymaga CRU_INTEGRATION=1 (żywe API)")
class TestLiveAPI(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.cru = CRU(min_request_interval=1.0)

    @classmethod
    def tearDownClass(cls):
        cls.cru.close()

    def test_search_and_get(self):
        kryteria = CRUSearch().with_regon("000001287").with_przedmiot_umowy("materiały")
        results = self.cru.search(kryteria, limit=3)
        self.assertGreater(len(results), 0)
        contract = results[0]
        self.assertFalse(contract.loaded)
        contract.get()
        self.assertTrue(contract.loaded)
        self.assertIsNotNone(contract.id_umowy)
        self.assertIsNotNone(contract.przedmiot_umowy)
        self.assertGreaterEqual(len(contract.strony_umowy), 1)

    def test_count(self):
        total = self.cru.count(CRUSearch().with_regon("000001287"))
        self.assertGreater(total, 0)


if __name__ == "__main__":
    unittest.main()
