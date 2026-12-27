/// Ekran główny wyszukiwania i przeglądania umów CRU z paginacją.
library;

import 'package:material_ui/material_ui.dart';

import '../api/cru_client.dart';
import '../api/cru_exceptions.dart';
import '../models/contract.dart';
import '../models/search_criteria.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';
import '../widgets/contract_card.dart';
import '../widgets/filter_bottom_sheet.dart';
import 'contract_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.appState,
    this.autoLoadOnInit = true,
  });

  final CruAppState appState;
  final bool autoLoadOnInit;

  @override
  State<SearchScreen> createState() => SearchScreenState();
}

class SearchScreenState extends State<SearchScreen> {
  final TextEditingController _queryController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  CruSearchCriteria _criteria = const CruSearchCriteria();
  final List<Contract> _results = [];
  int? _totalMatching;
  bool _loadingInitial = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    if (widget.autoLoadOnInit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _runSearch(saveHistory: false);
      });
    }
  }

  @override
  void dispose() {
    _queryController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void applyCriteriaFromHistory(CruSearchCriteria criteria) {
    setState(() {
      _criteria = criteria;
      _queryController.text = criteria.przedmiotUmowy ?? '';
    });
    _runSearch(saveHistory: true);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 280 &&
        !_loadingMore &&
        !_loadingInitial &&
        _hasMore) {
      _loadNextPage();
    }
  }

  Future<void> _runSearch({bool saveHistory = true}) async {
    final subject = CruSearchCriteria.normalizeText(_queryController.text);
    final updated = _criteria.copyWith(
      przedmiotUmowy: subject,
      clearPrzedmiot: subject == null,
    );

    setState(() {
      _criteria = updated;
      _loadingInitial = true;
      _error = null;
      _results.clear();
      _totalMatching = null;
      _hasMore = false;
    });

    try {
      final page = await widget.appState.apiClient.search(
        updated,
        limit: widget.appState.pageSize,
        offset: 0,
      );
      if (!mounted) return;
      final total = page.totalMatchingElements;
      setState(() {
        _results.addAll(page.contracts);
        _totalMatching = total;
        _loadingInitial = false;
        _hasMore = _computeHasMore(
          loadedCount: _results.length,
          lastPageSize: page.contracts.length,
          requestedLimit: page.limit,
          total: total,
        );
      });
      if (saveHistory && !updated.isEmpty) {
        await widget.appState.addHistoryEntry(updated, totalMatches: total);
      }
    } on CruException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loadingInitial = false;
      });
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loadingInitial = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Wystąpił nieoczekiwany błąd: $e';
        _loadingInitial = false;
      });
    }
  }

  Future<void> _loadNextPage() async {
    if (_loadingMore || _loadingInitial || !_hasMore) return;
    final nextOffset = _results.length;
    if (nextOffset >= CruApiClient.maxSearchOffset) {
      setState(() => _hasMore = false);
      return;
    }

    setState(() {
      _loadingMore = true;
      _error = null;
    });

    try {
      final page = await widget.appState.apiClient.search(
        _criteria,
        limit: widget.appState.pageSize,
        offset: nextOffset,
      );
      if (!mounted) return;
      final total = page.totalMatchingElements ?? _totalMatching;
      setState(() {
        _results.addAll(page.contracts);
        _totalMatching = total;
        _loadingMore = false;
        _hasMore = _computeHasMore(
          loadedCount: _results.length,
          lastPageSize: page.contracts.length,
          requestedLimit: page.limit,
          total: total,
        );
      });
    } on CruException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Nie udało się pobrać kolejnej strony: $e';
        _loadingMore = false;
      });
    }
  }

  bool _computeHasMore({
    required int loadedCount,
    required int lastPageSize,
    required int requestedLimit,
    required int? total,
  }) {
    if (lastPageSize == 0) return false;
    if (loadedCount >= CruApiClient.maxSearchOffset) return false;
    if (total != null) {
      return loadedCount < total && loadedCount < CruApiClient.maxSearchOffset;
    }
    return lastPageSize >= requestedLimit;
  }

  Future<void> _openFilters() async {
    final subject = CruSearchCriteria.normalizeText(_queryController.text);
    final current = _criteria.copyWith(
      przedmiotUmowy: subject,
      clearPrzedmiot: subject == null,
    );
    final result = await FilterBottomSheet.show(context, current);
    if (result != null) {
      setState(() {
        _criteria = result;
        _queryController.text = result.przedmiotUmowy ?? '';
      });
      await _runSearch(saveHistory: true);
    }
  }

  void _setStatusQuickFilter(String? status) {
    setState(() {
      _criteria = _criteria.copyWith(
        statusUmowy: status,
        clearStatus: status == null,
      );
    });
    _runSearch(saveHistory: true);
  }

  void _removeFilterTag(String key) {
    final updated = _criteria.withoutTag(key);
    setState(() {
      _criteria = updated;
      if (key == 'przedmiotUmowy') {
        _queryController.clear();
      }
    });
    _runSearch(saveHistory: false);
  }

  void _clearAllFilters() {
    setState(() {
      _criteria = const CruSearchCriteria();
      _queryController.clear();
    });
    _runSearch(saveHistory: false);
  }

  void _openDetail(Contract contract) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContractDetailScreen(
          appState: widget.appState,
          initialContract: contract,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tags = _criteria.activeTags;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Centralny Rejestr Umów'),
        actions: [
          IconButton(
            icon: Badge(
              isLabelVisible: tags.isNotEmpty,
              label: Text('${tags.length}'),
              child: const Icon(Icons.tune_rounded),
            ),
            tooltip: 'Filtry zaawansowane',
            onPressed: _openFilters,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildSearchHeader(theme, colors, tags),
          Expanded(
            child: ListenableBuilder(
              listenable: widget.appState,
              builder: (context, _) => _buildResultsBody(theme, colors),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchHeader(
    ThemeData theme,
    ColorScheme colors,
    List<CruFilterTag> tags,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _queryController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _runSearch(saveHistory: true),
                  decoration: InputDecoration(
                    hintText: 'Szukaj po przedmiocie umowy…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _queryController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _queryController.clear();
                              _runSearch(saveHistory: false);
                            },
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed:
                    _loadingInitial ? null : () => _runSearch(saveHistory: true),
                child: const Text('Szukaj'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Wszystkie'),
                  selected: _criteria.statusUmowy == null,
                  onSelected: (_) => _setStatusQuickFilter(null),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Aktywne'),
                  selected: _criteria.statusUmowy == 'Aktywna',
                  onSelected: (_) => _setStatusQuickFilter('Aktywna'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Nieaktywne'),
                  selected: _criteria.statusUmowy == 'Nieaktywna',
                  onSelected: (_) => _setStatusQuickFilter('Nieaktywna'),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  avatar: const Icon(Icons.filter_alt_outlined, size: 18),
                  label: Text(
                    tags.isEmpty ? 'Więcej filtrów' : 'Filtry (${tags.length})',
                  ),
                  onPressed: _openFilters,
                ),
              ],
            ),
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ...tags.map(
                    (tag) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InputChip(
                        label: Text(tag.label),
                        onDeleted: () => _removeFilterTag(tag.key),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _clearAllFilters,
                    child: const Text('Wyczyść'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResultsBody(ThemeData theme, ColorScheme colors) {
    if (_loadingInitial && _results.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text('Pobieranie umów z API CRU…'),
          ],
        ),
      );
    }

    if (_error != null && _results.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 52, color: colors.error),
              const SizedBox(height: 12),
              Text(
                'Nie udało się pobrać wyników',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _runSearch(saveHistory: false),
                icon: const Icon(Icons.refresh),
                label: const Text('Spróbuj ponownie'),
              ),
            ],
          ),
        ),
      );
    }

    if (_results.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search_off_rounded,
                  size: 52, color: colors.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(
                'Brak umów spełniających kryteria',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Spróbuj zmienić frazę wyszukiwania lub wyczyścić część filtrów.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
              if (!_criteria.isEmpty) ...[
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: _clearAllFilters,
                  child: const Text('Wyczyść filtry'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _runSearch(saveHistory: false),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 6, bottom: 24),
        itemCount: _results.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _buildCountBanner(theme, colors);
          }
          if (index <= _results.length) {
            final contract = _results[index - 1];
            return ContractCard(
              contract: contract,
              isFavorite: widget.appState.isFavorite(contract.idUmowy),
              onTap: () => _openDetail(contract),
              onToggleFavorite: () => widget.appState.toggleFavorite(contract),
            );
          }
          return _buildFooter(theme, colors);
        },
      ),
    );
  }

  Widget _buildCountBanner(ThemeData theme, ColorScheme colors) {
    final total = _totalMatching;
    final countText = total != null
        ? 'Znaleziono ${formatCount(total)} umów (wyświetlono ${_results.length})'
        : 'Wyświetlono ${_results.length} umów';
    final hitApiLimit =
        total != null && total > CruApiClient.maxSearchOffset;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            countText,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (hitApiLimit)
            Text(
              'Serwis CRU zwraca maksymalnie ${formatCount(CruApiClient.maxSearchOffset)} pierwszych rekordów — zawęź filtry dla pełnej listy.',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.tertiary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFooter(ThemeData theme, ColorScheme colors) {
    if (_loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.error),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _loadNextPage,
              icon: const Icon(Icons.refresh),
              label: const Text('Ponów ładowanie strony'),
            ),
          ],
        ),
      );
    }
    if (_hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: OutlinedButton(
          onPressed: _loadNextPage,
          child: const Text('Załaduj kolejne umowy'),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: Text(
          _results.length >= CruApiClient.maxSearchOffset
              ? 'Osiągnięto limit 10 000 rekordów wyszukiwarki CRU'
              : 'Koniec wyników',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}
