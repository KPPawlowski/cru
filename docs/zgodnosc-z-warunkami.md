# Zgodność z warunkami użytkowania serwisu rejestrumow.gov.pl

Biblioteka `cru-client` została zaprojektowana tak, aby korzystać z serwisu **zgodnie z jego warunkami użytkowania** ([rejestrumow.gov.pl/warunki-korzystania](https://rejestrumow.gov.pl/warunki-korzystania)):

## 1. Jawność i podstawa prawna

Centralny Rejestr Umów JSFP jest rejestrem **jawnym** — każdemu zapewniony jest dostęp do informacji o opublikowanych umowach na podstawie **art. 34 ustawy z dnia 27 sierpnia 2009 r. o finansach publicznych** (jawność gospodarowania środkami publicznymi). Biblioteka korzysta wyłącznie z publicznego, nie wymagającego logowania endpointu tylko-do-odczytu (`/api-dp/v1/...`) — tego samego, z którego korzysta publiczna wyszukiwarka na stronie. Nie używa żadnych kluczy, tokenów ani kont i nie próbuje omijać zabezpieczeń (rate limiting, WAF).

## 2. Tylko odczyt

Biblioteka wykonuje wyłącznie żądania odczytujące dane: `POST /api-dp/v1/agreements/search` (wyszukiwanie) i `GET /api-dp/v1/agreement/{id}` (szczegóły). Nie publikuje, nie modyfikuje ani nie usuwa żadnych danych w rejestrze.

## 3. Poszanowanie limitów żądań (rate limiting)

Serwis ogranicza liczbę żądań („Przekroczono limit żądań"). Biblioteka respektuje to na dwa sposoby:

- **throttle po stronie klienta** — parametr `min_request_interval` (domyślnie 0,5 s) wymusza minimalny odstęp między kolejnymi żądaniami;
- **automatyczne ponowienia z wykładniczym opóźnieniem** — przy HTTP 429, komunikacie limitu w ciele odpowiedzi, błędach 5xx, timeoutach i błędach połączenia żądanie jest ponawiane (`max_retries`, opóźnienie `backoff_factor * 2**próba`, z poszanowaniem nagłówka `Retry-After`). Dopiero po wyczerpaniu prób rzucany jest `CRURateLimitError`.

## 4. Identyfikacja klienta

Biblioteka wysyła nagłówek `User-Agent` w formacie `cru-client/<wersja> (...)`; zalecane jest podanie własnego, z danymi kontaktowymi (`CRU(user_agent=" moja-aplikacja/1.0 (kontakt: ...)")`), aby administrator serwisu mógł się skontaktować w razie problemów.

## 5. Dane osobowe (RODO)

W rejestrze mogą znajdować się dane osobowe (np. imiona i nazwiska osób fizycznych będących stronami umów). Jawność finansów publicznych nie zwalnia z przestrzegania RODO: **masowe pobieranie danych osobowych jest przetwarzaniem wymagającym podstawy prawnej i uzasadnionego celu**. Zalecenia:

- pobierać tylko taki zakres danych, jaki jest niezbędny do konkretnego celu (biblioteka udostępnia do tego leniwe `Contract.get()` — szczegóły pojedynczej umowy pobiera się dopiero, gdy są potrzebne, a nie hurtem dla całej listy wyników);
- nie budować własnych zbiorów danych osób fizycznych na podstawie rejestru bez podstawy prawnej;
- przy anonimizacji/publicystyce wyników rozważyć usunięcie pól `imie`/`nazwisko` stron typu „Osoba fizyczna".

## 6. Charakter endpointu

Endpoint `/api-dp/v1/...` jest **nieoficjalny i nieudokumentowany** (to wewnętrzne API interfejsu Angular serwisu) — Ministerstwo Finansów nie gwarantuje jego stabilności. Oficjalne, udokumentowane API integracyjne (autoryzacja `X-API-KEY`, publikacja umów, środowisko testowe `jsfp-cru-test.mf.gov.pl`) opisano na [gov.pl/web/finanse/api](https://www.gov.pl/web/finanse/api). Jeśli struktura odpowiedzi ulegnie zmianie, biblioteka zgłosi `CRUHTTPError` z treścią odpowiedzi (`raw`).

## 7. Dobre praktyki przy masowym pobieraniu

- używać `search_iter(..., max_results=...)` zamiast ręcznego paginowania i pobierać szczegóły (`get()`) tylko dla wybranych umów;
- nie równoleglić wielu klientów `CRU` — korzystać z jednej instancji (throttle jest synchronizowany przez `threading.Lock`, natomiast stan paginacji `search_next_page()` oraz `requests.Session` nie są przeznaczone do równoległego wywoływania z wielu wątków);
- w razie długotrwałych błędów (5xx) zwiększyć `backoff_factor` / `min_request_interval`.
