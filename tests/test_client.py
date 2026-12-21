"""Testy klienta CRU: search, paginacja, obsługa błędów, rate limiting (symulowane)."""

import unittest

import requests

from cru_client import CRU, CRUSearch, Contract
from cru_client.exceptions import (
    CRUConnectionError,
    CRUError,
    CRUHTTPError,
    CRUNotFoundError,
    CRURateLimitError,
    CRUServerError,
    CRUTimeout,
)
from tests.helpers import AGREEMENT_DETAIL, SUMMARY_PAGE, FakeResponse, FakeSession


def make_client(handler, **kwargs):
    kwargs.setdefault("min_request_interval", 0)
    kwargs.setdefault("backoff_factor", 0)
    return CRU(session=FakeSession(handler), **kwargs)


class TestSearch(unittest.TestCase):
    def test_search_posts_and_returns_contracts(self):
        def handler(method, url, params, body):
            assert method == "POST"
            assert url.endswith("/agreements/search")
            assert params == {"offset": 0, "limit": 2}
            assert body == {"menuGlowne": {"regon": "000001287"}}
            return FakeResponse(200, SUMMARY_PAGE)

        cru = make_client(handler)
        results = cru.search(CRUSearch().with_regon("000001287"), limit=2)
        self.assertEqual(len(results), 2)
        self.assertTrue(all(isinstance(c, Contract) for c in results))
        self.assertEqual(results[0].nazwa, "UNIWERSYTET ŁÓDZKI")
        self.assertFalse(results[0].loaded)  # search nie pobiera szczegółów

    def test_search_limit_clamped_to_50(self):
        captured = {}

        def handler(method, url, params, body):
            captured["params"] = params
            return FakeResponse(200, {"content": [], "totalMatchingElements": 0})

        cru = make_client(handler)
        cru.search(CRUSearch(), limit=1000)
        self.assertEqual(captured["params"]["limit"], 50)

    def test_search_accepts_plain_dict(self):
        def handler(method, url, params, body):
            assert body == {"menuGlowne": {"nip": "123"}}
            return FakeResponse(200, {"content": [], "totalMatchingElements": 0})

        make_client(handler).search({"nip": "123"})

    def test_search_accepts_dict_with_sections(self):
        captured = {}

        def handler(method, url, params, body):
            captured["body"] = body
            return FakeResponse(200, {"content": [], "totalMatchingElements": 0})

        make_client(handler).search({"jsfp": {"regon": "000001287"}, "menuGlowne": {"statusUmowy": "Aktywna"}})
        self.assertEqual(captured["body"], {"jsfp": {"regon": "000001287"}, "menuGlowne": {"statusUmowy": "Aktywna"}})

    def test_search_rejects_bad_type(self):
        with self.assertRaises(TypeError):
            make_client(lambda *a: FakeResponse(200, {})).search("regon=1")

    def test_count(self):
        def handler(method, url, params, body):
            return FakeResponse(200, {"content": [], "totalMatchingElements": 4361})

        self.assertEqual(make_client(handler).count(CRUSearch()), 4361)

    def test_search_iter_paginates(self):
        pages = {
            0: {"content": SUMMARY_PAGE["content"][:1], "totalMatchingElements": 3},
            1: {"content": SUMMARY_PAGE["content"][1:2], "totalMatchingElements": 3},
            2: {"content": SUMMARY_PAGE["content"][:1], "totalMatchingElements": 3},
            3: {"content": [], "totalMatchingElements": 3},
        }

        def handler(method, url, params, body):
            return FakeResponse(200, pages[params["offset"]])

        cru = make_client(handler)
        results = list(cru.search_iter(CRUSearch(), page_size=1))
        self.assertEqual(len(results), 3)

    def test_search_iter_max_results(self):
        def handler(method, url, params, body):
            return FakeResponse(200, SUMMARY_PAGE)

        cru = make_client(handler)
        self.assertEqual(len(list(cru.search_iter(CRUSearch(), page_size=2, max_results=1))), 1)


class TestSearchNextPage(unittest.TestCase):
    @staticmethod
    def paged_handler(offsets_content):
        def handler(method, url, params, body):
            return FakeResponse(200, offsets_content[params["offset"]])
        return handler

    def test_next_page_sequence_until_empty(self):
        pages = {
            0: {"content": SUMMARY_PAGE["content"][:1], "totalMatchingElements": 3},
            1: {"content": SUMMARY_PAGE["content"][1:2], "totalMatchingElements": 3},
            2: {"content": SUMMARY_PAGE["content"][:1], "totalMatchingElements": 3},
            3: {"content": [], "totalMatchingElements": 3},
        }
        session = FakeSession(self.paged_handler(pages))
        cru = CRU(session=session, min_request_interval=0, backoff_factor=0)
        p1 = cru.search(CRUSearch().with_regon("1"), limit=1)   # offset 0
        p2 = cru.search_next_page()                               # offset 1
        p3 = cru.search_next_page()                               # offset 2
        p4 = cru.search_next_page()                               # offset 3 -> pusto
        p5 = cru.search_next_page()                               # nadal pusto
        self.assertEqual([len(p1), len(p2), len(p3), len(p4), len(p5)], [1, 1, 1, 0, 0])
        self.assertEqual([c["params"]["offset"] for c in session.calls], [0, 1, 2, 3, 3])
        self.assertTrue(all(c["params"]["limit"] == 1 for c in session.calls))

    def test_next_page_without_search_raises(self):
        cru = make_client(lambda *a: FakeResponse(200, {"content": []}))
        with self.assertRaises(CRUError):
            cru.search_next_page()

    def test_search_with_offset_sets_state(self):
        session = FakeSession(lambda m, u, p, b: FakeResponse(200, {"content": SUMMARY_PAGE["content"][:1], "totalMatchingElements": 99}))
        cru = CRU(session=session, min_request_interval=0, backoff_factor=0)
        cru.search(CRUSearch(), limit=1, offset=100)   # next_offset = 101
        cru.search_next_page()
        self.assertEqual([c["params"]["offset"] for c in session.calls], [100, 101])

    def test_search_iter_does_not_clobber_pagination_state(self):
        pages = {
            0: {"content": SUMMARY_PAGE["content"][:1], "totalMatchingElements": 5},
            1: {"content": SUMMARY_PAGE["content"][1:2], "totalMatchingElements": 5},
            2: {"content": [], "totalMatchingElements": 5},
        }
        session = FakeSession(self.paged_handler(pages))
        cru = CRU(session=session, min_request_interval=0, backoff_factor=0)
        cru.search(CRUSearch(), limit=1)                       # stan: next_offset=1
        list(cru.search_iter(CRUSearch(), page_size=1, max_results=2))  # wewnętrznie offsety 0,1
        cru.search_next_page()                                  # stan z search(): offset 1
        self.assertEqual([c["params"]["offset"] for c in session.calls], [0, 0, 1, 1])

    def test_reset_pagination(self):
        cru = make_client(lambda *a: FakeResponse(200, {"content": []}))
        cru.search(CRUSearch())
        cru.reset_pagination()
        with self.assertRaises(CRUError):
            cru.search_next_page()

    def test_contract_and_get(self):
        def handler(method, url, params, body):
            assert method == "GET"
            assert url.endswith("/agreement/0011f69c-04c5-4d58-94a3-b6977bbfab1f")
            return FakeResponse(200, AGREEMENT_DETAIL)

        cru = make_client(handler)
        contract = cru.contract("0011f69c-04c5-4d58-94a3-b6977bbfab1f")
        self.assertFalse(contract.loaded)
        contract.get()
        self.assertEqual(contract.numer_umowy, "UZ/306/219/11/2026")
        self.assertEqual(len(contract.strony_umowy), 2)

    def test_user_agent_header_set(self):
        session = FakeSession(lambda *a: FakeResponse(200, {"content": []}))
        cru = CRU(session=session, min_request_interval=0, backoff_factor=0, user_agent="test-agent/1.0")
        # Zewnętrzna sesja nie powinna być mutowana; nagłówki trafiają per-request
        self.assertNotIn("User-Agent", session.headers)
        cru.search(CRUSearch())
        self.assertEqual(session.calls[0]["headers"]["User-Agent"], "test-agent/1.0")

        cru2 = make_client(lambda *a: FakeResponse(200, {"content": []}))
        self.assertIn("cru-client", cru2._headers["User-Agent"])

    def test_user_agent_non_latin1_sanitized(self):
        # polskie znaki w UA nie mogą złamać żądania (nagłówki HTTP = latin-1)
        cru = make_client(lambda *a: FakeResponse(200, {}), user_agent="mój-przykład/1.0 (kontakt: łódź)")
        ua = cru._headers["User-Agent"]
        ua.encode("latin-1")  # nie może rzucić
        self.assertEqual(ua, "mój-przyk?ad/1.0 (kontakt: ?ód?)")

    def test_context_manager_does_not_close_external_session(self):
        session = FakeSession(lambda *a: FakeResponse(200, {}))
        with CRU(session=session, min_request_interval=0) as cru:
            self.assertIsInstance(cru, CRU)
        self.assertFalse(session.closed)

    def test_context_manager_closes_owned_session(self):
        with CRU(min_request_interval=0) as cru:
            owned_session = cru._session
            closed = []
            owned_session.close = lambda: closed.append(True)
        self.assertEqual(closed, [True])

    def test_contract_id_url_encoded(self):
        session = FakeSession(lambda *a: FakeResponse(200, AGREEMENT_DETAIL))
        cru = CRU(session=session, min_request_interval=0)
        cru.contract("../agreements/search?x=1#").get()
        self.assertIn("/agreement/..%2Fagreements%2Fsearch%3Fx%3D1%23", session.calls[0]["url"])

    def test_search_iter_stops_at_total_without_extra_request(self):
        pages = {
            0: {"content": SUMMARY_PAGE["content"][:1], "totalMatchingElements": 2},
            1: {"content": SUMMARY_PAGE["content"][1:2], "totalMatchingElements": 2},
        }
        session = FakeSession(lambda m, u, p, b: FakeResponse(200, pages[p["offset"]]))
        cru = CRU(session=session, min_request_interval=0, backoff_factor=0)
        results = list(cru.search_iter(CRUSearch(), page_size=1))
        self.assertEqual(len(results), 2)
        self.assertEqual(len(session.calls), 2)

    def test_search_iter_warns_at_10000_limit(self):
        from cru_client import client as client_mod

        orig_max = client_mod.MAX_SEARCH_OFFSET
        client_mod.MAX_SEARCH_OFFSET = 2
        try:
            pages = {
                0: {"content": SUMMARY_PAGE["content"][:1], "totalMatchingElements": 5},
                1: {"content": SUMMARY_PAGE["content"][1:2], "totalMatchingElements": 5},
            }
            cru = make_client(lambda m, u, p, b: FakeResponse(200, pages[p["offset"]]))
            with self.assertWarns(UserWarning):
                results = list(cru.search_iter(CRUSearch(), page_size=1))
            self.assertEqual(len(results), 2)
        finally:
            client_mod.MAX_SEARCH_OFFSET = orig_max


class TestErrorHandling(unittest.TestCase):
    def test_rate_limit_429_then_success(self):
        responses = [
            FakeResponse(429, {"message": "Przekroczono limit żądań"}),
            FakeResponse(200, SUMMARY_PAGE),
        ]
        cru = make_client(lambda *a: responses)
        self.assertEqual(len(cru.search(CRUSearch(), limit=2)), 2)

    def test_rate_limit_in_200_body_then_success(self):
        responses = [
            FakeResponse(200, {"error": "Przekroczono limit żądań", "message": "Przekroczono limit liczby żądań do usługi."}),
            FakeResponse(200, SUMMARY_PAGE),
        ]
        cru = make_client(lambda *a: responses)
        self.assertEqual(len(cru.search(CRUSearch(), limit=2)), 2)

    def test_rate_limit_exhausted_raises(self):
        def handler(*a):
            return FakeResponse(429, {"message": "Przekroczono limit żądań"})

        cru = make_client(handler, max_retries=2)
        with self.assertRaises(CRURateLimitError):
            cru.search(CRUSearch())

    def test_404_raises_not_found_without_retry(self):
        calls = []

        def handler(*a):
            calls.append(1)
            return FakeResponse(404, {"message": "Nie znaleziono"})

        cru = make_client(handler, max_retries=3)
        with self.assertRaises(CRUNotFoundError):
            cru.contract("x").get()
        self.assertEqual(len(calls), 1)

    def test_500_retried_then_server_error(self):
        def handler(*a):
            return FakeResponse(500, {"message": "Nieoczekiwany błąd"})

        cru = make_client(handler, max_retries=2)
        with self.assertRaises(CRUServerError):
            cru.search(CRUSearch())

    def test_connection_error_retried(self):
        def handler(*a):
            return requests.ConnectionError("boom")

        cru = make_client(handler, max_retries=1)
        with self.assertRaises(CRUConnectionError):
            cru.search(CRUSearch())

    def test_timeout_raises(self):
        def handler(*a):
            return requests.Timeout("slow")

        cru = make_client(handler, max_retries=0)
        with self.assertRaises(CRUTimeout):
            cru.search(CRUSearch())

    def test_other_http_error_not_retried(self):
        calls = []

        def handler(*a):
            calls.append(1)
            return FakeResponse(401, {"message": "Unauthorized"})

        cru = make_client(handler, max_retries=3)
        with self.assertRaises(CRUHTTPError) as ctx:
            cru.search(CRUSearch())
        self.assertEqual(ctx.exception.status_code, 401)
        self.assertEqual(len(calls), 1)

    def test_retry_after_header_respected(self):
        responses = [
            FakeResponse(429, {"message": "limit"}, headers={"Retry-After": "0"}),
            FakeResponse(200, SUMMARY_PAGE),
        ]
        cru = make_client(lambda *a: responses)
        self.assertEqual(len(cru.search(CRUSearch(), limit=2)), 2)

    def test_rate_limit_marker_in_contract_text_not_false_positive(self):
        page = {
            "content": [
                {
                    "idUmowy": "1",
                    "przedmiotUmowy": "Kara za: Przekroczono limit zużycia energii",
                }
            ],
            "totalMatchingElements": 1,
        }
        calls = []

        def handler(*a):
            calls.append(1)
            return FakeResponse(200, page)

        cru = make_client(handler, max_retries=3)
        results = cru.search(CRUSearch())
        self.assertEqual(len(results), 1)
        self.assertEqual(len(calls), 1)

    def test_non_dict_json_raises_cru_http_error(self):
        cru = make_client(lambda *a: FakeResponse(200, ["lista"]), max_retries=0)
        with self.assertRaises(CRUHTTPError):
            cru.search(CRUSearch())

        cru_err = make_client(lambda *a: FakeResponse(500, ["lista"]), max_retries=0)
        with self.assertRaises(CRUServerError):
            cru_err.search(CRUSearch())

    def test_non_retryable_request_exception_not_retried(self):
        calls = []

        def handler(*a):
            calls.append(1)
            return requests.exceptions.InvalidURL("bad url")

        cru = make_client(handler, max_retries=5)
        with self.assertRaises(CRUConnectionError):
            cru.search(CRUSearch())
        self.assertEqual(len(calls), 1)

    def test_retry_after_is_capped(self):
        from unittest.mock import patch

        responses = [
            FakeResponse(429, {"message": "limit"}, headers={"Retry-After": "3600"}),
            FakeResponse(200, SUMMARY_PAGE),
        ]
        cru = make_client(lambda *a: responses, max_retry_after=5.0)
        with patch("cru_client.client.time.sleep") as mock_sleep:
            cru.search(CRUSearch(), limit=2)
        mock_sleep.assert_called_once_with(5.0)


if __name__ == "__main__":
    unittest.main()
