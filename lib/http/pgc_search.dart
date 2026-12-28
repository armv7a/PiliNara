import 'dart:math' show max;

import 'package:PiliPlus/http/pgc_roaming.dart';
import 'package:PiliPlus/models/search/result.dart';
import 'package:PiliPlus/utils/storage_pref.dart';

class PgcSearch {
  PgcSearch(this.keyword, this.roaming, {this.movie = false});

  final String keyword;
  final PgcRoaming roaming;
  final bool movie;
  Future<List<SearchPgcData>>? _first;
  var _lastPage = <String, int>{};

  bool get enabled => Pref.enablePgcRoaming && Pref.pgcServers.isNotEmpty;

  void reset() {
    _first = null;
    _lastPage = {};
  }

  Future<List<SearchPgcData>> page(int number) {
    if (!enabled) return Future.value(const []);
    if (number == 1) return _first ??= _fetch(1);
    return _fetch(number);
  }

  Future<List<SearchPgcData>> _fetch(int number) async {
    final servers = Pref.pgcServers;
    final results = await Future.wait([
      for (final area in PgcRoaming.areas.keys)
        if (servers.containsKey(area) &&
            !(movie && area == 'th') &&
            number <= (_lastPage[area] ?? number))
          _region(area, number),
    ]);
    return results.nonNulls.toList();
  }

  Future<SearchPgcData?> _region(String area, int number) async {
    final lastPage = _lastPage;
    try {
      final data = await roaming
          .search(area: area, movie: movie, keyword: keyword, page: number)
          .timeout(const Duration(seconds: 3));
      if (data != null && data.list?.isNotEmpty == true) {
        lastPage[area] = data.lastPage(number);
        return data;
      }
    } catch (_) {}
    lastPage[area] = number - 1;
    return null;
  }

  static void merge(
    SearchPgcData domestic,
    List<SearchPgcData> regions, {
    int page = 1,
    List<SearchPgcItemModel>? previous,
  }) {
    previous ??= const [];
    if (regions.isEmpty && !previous.any((e) => e.sourceArea != null)) {
      return;
    }
    final seen = {for (final item in previous) (item.isThai, item.seasonId)};
    final local = domestic.list ?? const <SearchPgcItemModel>[];
    final localIds = local.map((item) => item.seasonId).toSet();
    final lists = [local, for (final region in regions) region.list!];
    final merged = <SearchPgcItemModel>[];
    final count = lists.map((l) => l.length).reduce(max);
    for (var i = 0; i < count; i++) {
      for (final list in lists) {
        if (i >= list.length) continue;
        final item = list[i];
        if (list != local && !item.isThai && localIds.contains(item.seasonId)) {
          continue;
        }
        if (item.seasonId == null || seen.add((item.isThai, item.seasonId))) {
          merged.add(item);
        }
      }
    }
    final pages = regions.fold<int>(
      domestic.lastPage(page),
      (n, region) => max(n, region.lastPage(page)),
    );
    final remaining = max(0, (domestic.numResults ?? 0) - local.length);
    domestic
      ..pages = pages
      ..numResults = remaining + merged.length
      ..list = merged;
  }
}
