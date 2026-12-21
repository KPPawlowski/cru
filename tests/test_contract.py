"""Testy klasy Contract (leniwe ładowanie przez get()) i modeli Party/Address."""

import datetime as dt
import unittest
from decimal import Decimal
from unittest.mock import MagicMock

from cru_client import Address, Contract, Party
from tests.helpers import AGREEMENT_DETAIL, SUMMARY_PAGE


def make_contract():
    client = MagicMock()
    client._fetch_agreement.return_value = AGREEMENT_DETAIL
    return Contract(client, summary=SUMMARY_PAGE["content"][0]), client


class TestContractSummary(unittest.TestCase):
    def test_summary_fields_parsed(self):
        contract, _ = make_contract()
        self.assertEqual(contract.id_umowy, "0011f69c-04c5-4d58-94a3-b6977bbfab1f")
        self.assertEqual(contract.nazwa, "UNIWERSYTET ŁÓDZKI")
        self.assertEqual(contract.regon, "000001287")
        self.assertEqual(contract.data_zawarcia_umowy, dt.date(2026, 11, 14))
        self.assertIsNone(contract.data_zakonczenia_umowy)
        self.assertEqual(contract.wartosc_przedmiotu_umowy, Decimal("1000"))
        self.assertEqual(contract.przedmiot_umowy, "Przygotowanie materiałów")
        self.assertEqual(contract.status_umowy, "Aktywna")
        self.assertFalse(contract.loaded)
        # przed get() nie było żadnego odpytania serwera
        contract._client._fetch_agreement.assert_not_called()

    def test_get_loads_and_populates(self):
        contract, client = make_contract()
        result = contract.get()
        self.assertIs(result, contract)
        client._fetch_agreement.assert_called_once_with("0011f69c-04c5-4d58-94a3-b6977bbfab1f")
        self.assertTrue(contract.loaded)
        self.assertEqual(contract.numer_umowy, "UZ/306/219/11/2026")
        self.assertFalse(contract.brak_numeru_umowy)
        self.assertEqual(contract.okres_obowiazywania, "2 dni")
        self.assertFalse(contract.umowa_na_czas_nieoznaczony)
        self.assertEqual(contract.wartosc_przedmiotu, Decimal("1000"))
        self.assertFalse(contract.finansowana_ze_srodkow_publicznych)
        self.assertEqual(contract.zmiany_umowy, [])
        self.assertEqual(contract.data_publikacji, dt.date(2026, 11, 28))
        self.assertIsNone(contract.data_publikacji_ostatniej_zmiany)
        self.assertEqual(len(contract.strony_umowy), 2)

    def test_get_is_idempotent_and_refresh(self):
        contract, client = make_contract()
        contract.get()
        contract.get()
        client._fetch_agreement.assert_called_once()  # drugie get() nie odpytuje ponownie
        contract.get(refresh=True)
        self.assertEqual(client._fetch_agreement.call_count, 2)

    def test_get_without_id_raises(self):
        contract = Contract(MagicMock(), summary={})
        with self.assertRaises(ValueError):
            contract.get()

    def test_parties_parsed(self):
        contract, _ = make_contract()
        contract.get()
        jsfp, osoba = contract.strony_umowy
        self.assertIsInstance(jsfp, Party)
        self.assertEqual(jsfp.rodzaj, "JSFP")
        self.assertEqual(jsfp.nip, "7240003243")
        self.assertIsInstance(jsfp.adres, Address)
        self.assertEqual(jsfp.adres.miejscowosc, "Łódź")
        self.assertEqual(jsfp.adres.kod_pocztowy, "90-136")
        self.assertEqual(jsfp.display_name, "UNIWERSYTET ŁÓDZKI")
        self.assertEqual(osoba.display_name, "Dariusz Makowski")
        self.assertIsNone(osoba.adres)

    def test_to_dict(self):
        contract, _ = make_contract()
        summary_dict = contract.to_dict()
        self.assertEqual(summary_dict["idUmowy"], contract.id_umowy)
        self.assertEqual(summary_dict["dataZawarciaUmowy"], "2026-11-14")
        contract.get()
        full = contract.to_dict()
        self.assertEqual(full["podstawoweDane"]["numerUmowy"], "UZ/306/219/11/2026")
        self.assertIs(contract.raw, AGREEMENT_DETAIL)

    def test_repr(self):
        contract, _ = make_contract()
        r = repr(contract)
        self.assertIn("summary", r)
        self.assertIn("Przygotowanie materiałów", r)  # przedmiot widoczny w repr
        contract.get()
        self.assertIn("loaded", repr(contract))

    def test_repr_truncates_long_przedmiot(self):
        contract, _ = make_contract()
        contract.przedmiot_umowy = "x" * 200
        r = repr(contract)
        self.assertIn("x" * 60 + "...", r)
        self.assertNotIn("x" * 61, r)

    def test_jednostka_kontrahent_properties(self):
        contract, _ = make_contract()
        # przed get() brak danych stron (streszczenie ich nie zawiera)
        self.assertIsNone(contract.jednostka)
        self.assertIsNone(contract.kontrahent)
        self.assertIsNone(contract.wykonawca)
        self.assertEqual(contract.kontrahenci, [])
        contract.get()
        self.assertEqual(contract.jednostka.display_name, "UNIWERSYTET ŁÓDZKI")
        self.assertEqual(contract.jednostka.rodzaj, "JSFP")
        self.assertEqual(contract.kontrahent.display_name, "Dariusz Makowski")
        self.assertIs(contract.wykonawca, contract.kontrahent)
        self.assertEqual(len(contract.kontrahenci), 1)

    def test_to_dict_load_true_fetches_and_includes_parties(self):
        contract, client = make_contract()
        d = contract.to_dict(load=True)
        client._fetch_agreement.assert_called_once()
        self.assertTrue(contract.loaded)
        self.assertEqual(d["jednostka"]["nazwa"], "UNIWERSYTET ŁÓDZKI")
        self.assertEqual(d["kontrahent"]["imie"], "Dariusz")
        self.assertEqual(len(d["kontrahenci"]), 1)
        self.assertIn("podstawoweDane", d)

    def test_to_dict_summary_has_no_parties(self):
        contract, client = make_contract()
        d = contract.to_dict()
        client._fetch_agreement.assert_not_called()
        self.assertNotIn("kontrahent", d)
        self.assertNotIn("stronyUmowy", d)

    def test_populate_does_not_overwrite_with_none(self):
        client = MagicMock()
        client._fetch_agreement.return_value = {
            "idUmowy": None,
            "podstawoweDane": {"statusUmowy": None},
            "szczegolyUmowy": {"przedmiotUmowy": None},
            "stronyUmowy": [],
        }
        contract = Contract(client, summary=SUMMARY_PAGE["content"][0])
        contract.get()
        self.assertEqual(contract.id_umowy, "0011f69c-04c5-4d58-94a3-b6977bbfab1f")
        self.assertEqual(contract.status_umowy, "Aktywna")
        self.assertEqual(contract.przedmiot_umowy, "Przygotowanie materiałów")

    def test_contract_from_id_populates_nazwa_and_regon_from_jednostka(self):
        client = MagicMock()
        client._fetch_agreement.return_value = AGREEMENT_DETAIL
        contract = Contract(client, id_umowy="0011f69c-04c5-4d58-94a3-b6977bbfab1f")
        self.assertIsNone(contract.nazwa)
        self.assertIsNone(contract.regon)
        contract.get()
        self.assertEqual(contract.nazwa, "UNIWERSYTET ŁÓDZKI")
        self.assertEqual(contract.regon, "000001287")

    def test_iso_date_and_nan_decimal_handling(self):
        client = MagicMock()
        client._fetch_agreement.return_value = {
            "idUmowy": "1",
            "podstawoweDane": {"dataZawarciaUmowy": "2026-11-14"},
            "szczegolyUmowy": {"wartoscPrzedmiotu": "NaN"},
            "stronyUmowy": [],
        }
        contract = Contract(client, id_umowy="1")
        contract.get()
        self.assertEqual(contract.data_zawarcia_umowy, dt.date(2026, 11, 14))
        self.assertIsNone(contract.wartosc_przedmiotu)

    def test_equality_and_hash_by_id(self):
        c1, _ = make_contract()
        c2, _ = make_contract()
        self.assertEqual(c1, c2)
        self.assertEqual(len({c1, c2}), 1)


if __name__ == "__main__":
    unittest.main()
