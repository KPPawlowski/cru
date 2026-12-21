"""Testy jednostkowe budowniczego CRUSearch."""

import datetime as dt
import unittest
from decimal import Decimal

from cru_client import CRUSearch


class TestCRUSearchBuilder(unittest.TestCase):
    def test_chaining_named_fields(self):
        s = (
            CRUSearch()
            .with_regon("000001287")
            .with_nip(7240003243)
            .with_nazwa("UNIWERSYTET")
            .with_przedmiot_umowy("materiały")
            .with_status_umowy("Aktywna")
            .with_wartosc_od(10_000)
            .with_wartosc_do(Decimal("200000.50"))
        )
        self.assertEqual(
            s.to_dict(),
            {
                "menuGlowne": {
                    "regon": "000001287",
                    "nip": "7240003243",
                    "nazwa": "UNIWERSYTET",
                    "przedmiotUmowy": "materiały",
                    "statusUmowy": "Aktywna",
                    "wartoscOd": 10000,
                    "wartoscDo": 200000.5,
                }
            },
        )

    def test_generic_with_and_none_ignored(self):
        s = CRUSearch().with_("regon", "123").with_("nazwa", None)
        self.assertEqual(s.to_dict(), {"menuGlowne": {"regon": "123"}})

    def test_with_invalid_pole(self):
        with self.assertRaises(ValueError):
            CRUSearch().with_("", "x")
        with self.assertRaises(ValueError):
            CRUSearch().with_(123, "x")

    def test_dates_normalized_to_iso(self):
        s = (
            CRUSearch()
            .with_data_zawarcia_od("2026-07-01")
            .with_data_zawarcia_do(dt.date(2026, 12, 31))
            .with_data_zmiany_od(dt.datetime(2026, 11, 1, 15, 30))
            .with_data_zmiany_do("01.11.2026")
        )
        self.assertEqual(
            s.filters,
            {
                "dataZawarciaOd": "2026-07-01",
                "dataZawarciaDo": "2026-12-31",
                "dataZmianyOd": "2026-11-01",
                "dataZmianyDo": "2026-11-01",
            },
        )

    def test_invalid_date_raises(self):
        with self.assertRaises(ValueError):
            CRUSearch().with_data_zawarcia_od("1 lipca 2026")

    def test_number_formats(self):
        s = CRUSearch().with_wartosc_od("1 000,50").with_wartosc_do(Decimal("2000"))
        self.assertEqual(s.filters["wartoscOd"], 1000.5)
        self.assertEqual(s.filters["wartoscDo"], 2000)
        with self.assertRaises(ValueError):
            CRUSearch().with_wartosc_od("abc")

    def test_build_alias_and_filters_copy(self):
        s = CRUSearch().with_regon("1")
        self.assertEqual(s.build(), s.to_dict())
        f = s.filters
        f["regon"] = "zmienione"
        self.assertEqual(s.filters["regon"], "1")

    def test_repr(self):
        self.assertIn("regon", repr(CRUSearch().with_regon("1")))

    def test_sections_jsfp_and_wykonawca(self):
        s = (
            CRUSearch()
            .with_przedmiot_umowy("materiały")          # menuGlowne
            .with_jsfp_regon("000001287")               # sekcja jsfp (jednostka)
            .with_wykonawca_nip("7870001085")           # sekcja inneStronyUmowy (kontrahent)
            .with_numer_umowy("UZ/306/219/11/2026")     # sekcja daneUmowy
            .with_data_publikacji_od("2026-11-01")
        )
        self.assertEqual(
            s.to_dict(),
            {
                "menuGlowne": {"przedmiotUmowy": "materiały", "dataPublikacjiOd": "2026-11-01"},
                "jsfp": {"regon": "000001287"},
                "inneStronyUmowy": {"nip": "7870001085"},
                "daneUmowy": {"numerUmowy": "UZ/306/219/11/2026"},
            },
        )
        # filters = sekcja menuGlowne (wsteczna zgodność)
        self.assertEqual(s.filters, {"przedmiotUmowy": "materiały", "dataPublikacjiOd": "2026-11-01"})
        self.assertIn("jsfp", s.sections)

    def test_dotted_pole_and_unknown_section(self):
        s = CRUSearch().with_("jsfp.wojewodztwo", "ŁÓDZKIE").with_("inneStronyUmowy.rodzaj", "Przedsiębiorca")
        self.assertEqual(s.to_dict()["jsfp"], {"wojewodztwo": "ŁÓDZKIE"})
        self.assertEqual(s.to_dict()["inneStronyUmowy"], {"rodzaj": "Przedsiębiorca"})
        with self.assertRaises(ValueError):
            CRUSearch().with_("zlaSekcja.regon", "1")
        with self.assertRaises(ValueError):
            CRUSearch().with_("jsfp.", "1")

    def test_wykonawca_imie_nazwisko(self):
        s = CRUSearch().with_wykonawca_imie_nazwisko("Jan", "Kowalski")
        self.assertEqual(s.to_dict()["inneStronyUmowy"], {"imie": "Jan", "nazwisko": "Kowalski"})

    def test_jsfp_nazwa_powiat_gmina_wojewodztwo(self):
        s = (
            CRUSearch()
            .with_jsfp_nazwa("UNIWERSYTET ŁÓDZKI")
            .with_jsfp_powiat("Łódź")
            .with_jsfp_gmina("Łódź-Śródmieście")
            .with_jsfp_wojewodztwo("ŁÓDZKIE")
        )
        self.assertEqual(
            s.to_dict()["jsfp"],
            {"nazwa": "UNIWERSYTET ŁÓDZKI", "powiat": "Łódź", "gmina": "Łódź-Śródmieście", "wojewodztwo": "ŁÓDZKIE"},
        )

    def test_empty_search_keeps_menuGlowne(self):
        self.assertEqual(CRUSearch().to_dict(), {"menuGlowne": {}})

    def test_helpers_ignore_none_and_blank(self):
        s = (
            CRUSearch()
            .with_regon(None)
            .with_nip(None)
            .with_nazwa("   ")
            .with_przedmiot_umowy(None)
            .with_wartosc_od(None)
            .with_data_zawarcia_od(None)
            .with_jsfp_regon(None)
            .with_wykonawca_nip(None)
            .with_wykonawca_imie_nazwisko(None, "Kowalski")
            .with_numer_umowy("")
        )
        self.assertEqual(
            s.to_dict(),
            {"menuGlowne": {}, "inneStronyUmowy": {"nazwisko": "Kowalski"}},
        )

    def test_nip_and_regon_strip_hyphens_and_spaces(self):
        s = CRUSearch().with_nip("724-000-32-43").with_jsfp_regon("000 001 287")
        self.assertEqual(s.filters["nip"], "7240003243")
        self.assertEqual(s.to_dict()["jsfp"]["regon"], "000001287")

    def test_non_finite_numbers_rejected(self):
        for bad in ("Infinity", "-Infinity", "NaN", float("inf"), float("nan"), Decimal("NaN")):
            with self.assertRaises(ValueError):
                CRUSearch().with_wartosc_od(bad)

    def test_nbsp_in_number_accepted(self):
        s = CRUSearch().with_wartosc_od("1\xa0000,50")
        self.assertEqual(s.filters["wartoscOd"], 1000.5)

    def test_generic_with_normalizes_date_and_decimal(self):
        s = (
            CRUSearch()
            .with_("dataZawarciaOd", dt.date(2026, 7, 1))
            .with_("wartoscOd", Decimal("123.45"))
        )
        self.assertEqual(s.filters["dataZawarciaOd"], "2026-07-01")
        self.assertEqual(s.filters["wartoscOd"], 123.45)


if __name__ == "__main__":
    unittest.main()
