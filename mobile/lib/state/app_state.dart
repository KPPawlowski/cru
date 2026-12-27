/// Stan aplikacji: konfiguracja API, ulubione umowy i historia wyszukiwań.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/cru_client.dart';
import '../models/contract.dart';
import '../models/search_criteria.dart';

class SearchHistoryEntry {
  const SearchHistoryEntry({
    required this.criteria,
    required this.createdAt,
    this.totalMatches,
  });

  final CruSearchCriteria criteria;
  final DateTime createdAt;
  final int? totalMatches;

  Map<String, dynamic> toJson() => {
        'criteria': criteria.toJson(),
        'createdAt': createdAt.toIso8601String(),
        'totalMatches': totalMatches,
      };

  static SearchHistoryEntry? fromJson(Map<String, dynamic> json) {
    final rawCriteria = json['criteria'];
    if (rawCriteria is! Map<String, dynamic>) return null;
    final createdRaw = json['createdAt']?.toString();
    final createdAt =
        createdRaw != null ? DateTime.tryParse(createdRaw) : null;
    return SearchHistoryEntry(
      criteria: CruSearchCriteria.fromJson(rawCriteria),
      createdAt: createdAt ?? DateTime.now(),
      totalMatches: json['totalMatches'] is int
          ? json['totalMatches'] as int
          : int.tryParse(json['totalMatches']?.toString() ?? ''),
    );
  }
}

class CruAppState extends ChangeNotifier {
  CruAppState({
    CruApiClient? apiClient,
    SharedPreferences? preferences,
  })  : apiClient = apiClient ?? CruApiClient(),
        _prefs = preferences;

  static const _kBaseUrlKey = 'cru_base_url';
  static const _kPageSizeKey = 'cru_page_size';
  static const _kIntervalMsKey = 'cru_interval_ms';
  static const _kUserAgentKey = 'cru_user_agent';
  static const _kFavoritesKey = 'cru_favorites_v1';
  static const _kHistoryKey = 'cru_history_v1';

  final CruApiClient apiClient;
  SharedPreferences? _prefs;

  String _baseUrl = CruApiClient.defaultBaseUrl;
  int _pageSize = 20;
  int _minRequestIntervalMs = 500;
  String _userAgent = 'cru-mobile/1.0.0 (Flutter; publiczne API CRU)';

  final List<Contract> _favorites = [];
  final List<SearchHistoryEntry> _history = [];
  bool _initialized = false;

  String get baseUrl => _baseUrl;
  int get pageSize => _pageSize;
  int get minRequestIntervalMs => _minRequestIntervalMs;
  String get userAgent => _userAgent;
  List<Contract> get favorites => List.unmodifiable(_favorites);
  List<SearchHistoryEntry> get history => List.unmodifiable(_history);
  bool get initialized => _initialized;

  Future<void> init() async {
    if (_initialized) return;
    _prefs ??= await SharedPreferences.getInstance();
    final prefs = _prefs!;

    _baseUrl = prefs.getString(_kBaseUrlKey) ?? CruApiClient.defaultBaseUrl;
    _pageSize = (prefs.getInt(_kPageSizeKey) ?? 20).clamp(5, 50);
    _minRequestIntervalMs =
        (prefs.getInt(_kIntervalMsKey) ?? 500).clamp(0, 5000);
    _userAgent = prefs.getString(_kUserAgentKey) ??
        'cru-mobile/1.0.0 (Flutter; publiczne API CRU)';

    apiClient.updateConfig(
      baseUrl: _baseUrl,
      minRequestInterval: Duration(milliseconds: _minRequestIntervalMs),
      userAgent: _userAgent,
    );

    _favorites.clear();
    final rawFavs = prefs.getStringList(_kFavoritesKey) ?? const [];
    for (final item in rawFavs) {
      try {
        final decoded = jsonDecode(item);
        if (decoded is Map<String, dynamic>) {
          _favorites.add(Contract.fromSummaryJson(decoded));
        }
      } catch (_) {
        // Ignoruj uszkodzony wpis lokalnej pamięci
      }
    }

    _history.clear();
    final rawHist = prefs.getStringList(_kHistoryKey) ?? const [];
    for (final item in rawHist) {
      try {
        final decoded = jsonDecode(item);
        if (decoded is Map<String, dynamic>) {
          final entry = SearchHistoryEntry.fromJson(decoded);
          if (entry != null) _history.add(entry);
        }
      } catch (_) {
        // Ignoruj uszkodzony wpis historii
      }
    }

    _initialized = true;
    notifyListeners();
  }

  bool isFavorite(String idUmowy) =>
      _favorites.any((c) => c.idUmowy == idUmowy);

  Future<void> toggleFavorite(Contract contract) async {
    if (contract.idUmowy.isEmpty) return;
    final idx = _favorites.indexWhere((c) => c.idUmowy == contract.idUmowy);
    if (idx >= 0) {
      _favorites.removeAt(idx);
    } else {
      _favorites.insert(0, contract);
    }
    notifyListeners();
    await _persistFavorites();
  }

  Future<void> removeFavorite(String idUmowy) async {
    _favorites.removeWhere((c) => c.idUmowy == idUmowy);
    notifyListeners();
    await _persistFavorites();
  }

  Future<void> clearFavorites() async {
    _favorites.clear();
    notifyListeners();
    await _persistFavorites();
  }

  Future<void> addHistoryEntry(
    CruSearchCriteria criteria, {
    int? totalMatches,
  }) async {
    if (criteria.isEmpty) return;
    final bodyJson = jsonEncode(criteria.toApiBody());
    _history.removeWhere(
      (entry) => jsonEncode(entry.criteria.toApiBody()) == bodyJson,
    );
    _history.insert(
      0,
      SearchHistoryEntry(
        criteria: criteria,
        createdAt: DateTime.now(),
        totalMatches: totalMatches,
      ),
    );
    if (_history.length > 25) {
      _history.removeRange(25, _history.length);
    }
    notifyListeners();
    await _persistHistory();
  }

  Future<void> removeHistoryAt(int index) async {
    if (index < 0 || index >= _history.length) return;
    _history.removeAt(index);
    notifyListeners();
    await _persistHistory();
  }

  Future<void> clearHistory() async {
    _history.clear();
    notifyListeners();
    await _persistHistory();
  }

  Future<void> updateSettings({
    String? baseUrl,
    int? pageSize,
    int? minRequestIntervalMs,
    String? userAgent,
  }) async {
    if (baseUrl != null) {
      final trimmed = baseUrl.trim();
      _baseUrl = trimmed.isEmpty ? CruApiClient.defaultBaseUrl : trimmed;
    }
    if (pageSize != null) {
      _pageSize = pageSize.clamp(5, CruApiClient.maxPageSize);
    }
    if (minRequestIntervalMs != null) {
      _minRequestIntervalMs = minRequestIntervalMs.clamp(0, 5000);
    }
    if (userAgent != null && userAgent.trim().isNotEmpty) {
      _userAgent = userAgent.trim();
    }

    apiClient.updateConfig(
      baseUrl: _baseUrl,
      minRequestInterval: Duration(milliseconds: _minRequestIntervalMs),
      userAgent: _userAgent,
    );

    notifyListeners();

    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await prefs.setString(_kBaseUrlKey, _baseUrl);
    await prefs.setInt(_kPageSizeKey, _pageSize);
    await prefs.setInt(_kIntervalMsKey, _minRequestIntervalMs);
    await prefs.setString(_kUserAgentKey, _userAgent);
  }

  Future<void> resetSettings() async {
    await updateSettings(
      baseUrl: CruApiClient.defaultBaseUrl,
      pageSize: 20,
      minRequestIntervalMs: 500,
      userAgent: 'cru-mobile/1.0.0 (Flutter; publiczne API CRU)',
    );
  }

  Future<void> _persistFavorites() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    final encoded =
        _favorites.map((c) => jsonEncode(c.toSummaryJson())).toList();
    await prefs.setStringList(_kFavoritesKey, encoded);
  }

  Future<void> _persistHistory() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    final encoded = _history.map((e) => jsonEncode(e.toJson())).toList();
    await prefs.setStringList(_kHistoryKey, encoded);
  }

  @override
  void dispose() {
    apiClient.dispose();
    super.dispose();
  }
}
