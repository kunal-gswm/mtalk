import 'screener_models.dart';

/// Pure-Dart multi-condition stock screening engine.
class ScreenerEngine {
  const ScreenerEngine();

  ScreenerPageResult evaluate(
    List<ScreenerCandidateSnapshot> candidates,
    AdvancedScreenerQuery query,
  ) {
    final err = query.validate();
    if (err != null) {
      return ScreenerPageResult(
        items: const [],
        totalMatches: 0,
        totalEvaluated: candidates.length,
        page: query.page,
        pageSize: query.pageSize,
        validationError: err,
      );
    }

    final q = query.searchQuery.trim().toLowerCase();
    final customSet = query.customSymbols
        .map((s) => s.trim().toUpperCase())
        .toSet();

    final matched = <ScreenerCandidateSnapshot>[];
    for (final c in candidates) {
      if (q.isNotEmpty &&
          !c.symbol.toLowerCase().contains(q) &&
          !c.companyName.toLowerCase().contains(q)) {
        continue;
      }
      if (query.universeType == ScreenerUniverseType.custom &&
          customSet.isNotEmpty &&
          !customSet.contains(c.symbol.toUpperCase())) {
        continue;
      }
      if (!_matchesConditions(c, query.conditions, query.logicOperator)) {
        continue;
      }
      matched.add(c);
    }

    matched.sort((a, b) {
      final av = a.valueOf(query.sortMetric);
      final bv = b.valueOf(query.sortMetric);
      // Missing values always sort to the end regardless of direction.
      if (av == null && bv == null) return a.symbol.compareTo(b.symbol);
      if (av == null) return 1;
      if (bv == null) return -1;
      final cmp = av.compareTo(bv);
      return query.sortDescending ? -cmp : cmp;
    });

    final start = query.page * query.pageSize;
    final pageItems = start >= matched.length
        ? const <ScreenerCandidateSnapshot>[]
        : matched.skip(start).take(query.pageSize).toList();

    return ScreenerPageResult(
      items: pageItems,
      totalMatches: matched.length,
      totalEvaluated: candidates.length,
      page: query.page,
      pageSize: query.pageSize,
    );
  }

  bool _matchesConditions(
    ScreenerCandidateSnapshot candidate,
    List<ScreenerCondition> conditions,
    ScreenerLogicOperator logic,
  ) {
    if (conditions.isEmpty) return true;
    if (logic == ScreenerLogicOperator.and) {
      for (final cond in conditions) {
        if (!cond.evaluate(candidate.valueOf(cond.metric))) return false;
      }
      return true;
    } else {
      for (final cond in conditions) {
        if (cond.evaluate(candidate.valueOf(cond.metric))) return true;
      }
      return false;
    }
  }
}
