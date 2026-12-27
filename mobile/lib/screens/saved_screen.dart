/// Ekran zapisanych umów oraz historii wyszukiwań.
library;

import 'package:material_ui/material_ui.dart';

import '../models/contract.dart';
import '../models/search_criteria.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';
import '../widgets/contract_card.dart';
import 'contract_detail_screen.dart';

class SavedScreen extends StatefulWidget {
  const SavedScreen({
    super.key,
    required this.appState,
    required this.onReplaySearch,
  });

  final CruAppState appState;
  final void Function(CruSearchCriteria criteria) onReplaySearch;

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  int _segment = 0;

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

  Future<void> _confirmClear() async {
    final isFavs = _segment == 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isFavs
              ? 'Wyczyścić zapisane umowy?'
              : 'Wyczyścić historię wyszukiwań?',
        ),
        content: Text(
          isFavs
              ? 'Wszystkie zakładki zapisane lokalnie na urządzeniu zostaną usunięte.'
              : 'Wszystkie ostatnie zapytania wyszukiwania zostaną usunięte.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Wyczyść'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      if (isFavs) {
        await widget.appState.clearFavorites();
      } else {
        await widget.appState.clearHistory();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final favs = widget.appState.favorites;
        final history = widget.appState.history;
        final canClear = _segment == 0 ? favs.isNotEmpty : history.isNotEmpty;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Zapisane i historia'),
            actions: [
              if (canClear)
                IconButton(
                  icon: const Icon(Icons.delete_sweep_outlined),
                  tooltip: 'Wyczyść',
                  onPressed: _confirmClear,
                ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    segments: [
                      ButtonSegment<int>(
                        value: 0,
                        icon: const Icon(Icons.bookmark_outline),
                        label: Text('Umowy (${favs.length})'),
                      ),
                      ButtonSegment<int>(
                        value: 1,
                        icon: const Icon(Icons.history_rounded),
                        label: Text('Historia (${history.length})'),
                      ),
                    ],
                    selected: {_segment},
                    onSelectionChanged: (sel) {
                      setState(() => _segment = sel.first);
                    },
                  ),
                ),
              ),
              Expanded(
                child: _segment == 0
                    ? _buildFavoritesList(context, favs)
                    : _buildHistoryList(context, history),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFavoritesList(BuildContext context, List<Contract> favs) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (favs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bookmark_border_rounded,
                  size: 52, color: colors.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(
                'Brak zapisanych umów',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Kliknij ikonę zakładki na dowolnej umowie, aby zachować ją do szybkiego podglądu.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(top: 4, bottom: 24),
      itemCount: favs.length,
      itemBuilder: (context, index) {
        final contract = favs[index];
        return ContractCard(
          contract: contract,
          isFavorite: true,
          onTap: () => _openDetail(contract),
          onToggleFavorite: () => widget.appState.removeFavorite(contract.idUmowy),
        );
      },
    );
  }

  Widget _buildHistoryList(
    BuildContext context,
    List<SearchHistoryEntry> history,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.history_rounded,
                  size: 52, color: colors.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(
                'Historia wyszukiwań jest pusta',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Każde wyszukiwanie z filtrami zostanie tu zapisane do ponownego uruchomienia.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      itemCount: history.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = history[index];
        final matches = entry.totalMatches != null
            ? '${formatCount(entry.totalMatches)} wyników'
            : 'Brak liczby wyników';
        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: colors.primaryContainer,
              child: Icon(Icons.search_rounded, color: colors.onPrimaryContainer),
            ),
            title: Text(
              entry.criteria.summaryLabel,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              '${formatDateTimePl(entry.createdAt)} • $matches',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: 'Usuń wpis',
              onPressed: () => widget.appState.removeHistoryAt(index),
            ),
            onTap: () => widget.onReplaySearch(entry.criteria),
          ),
        );
      },
    );
  }
}
