import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/services/screener/screener_models.dart';

class ScreeningStrategyView {
  const ScreeningStrategyView({
    required this.id,
    required this.name,
    required this.description,
    required this.universeType,
    this.universeRef,
    required this.logicOperator,
    required this.conditions,
    required this.sortMetric,
    required this.sortDescending,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final String description;
  final ScreenerUniverseType universeType;
  final String? universeRef;
  final ScreenerLogicOperator logicOperator;
  final List<ScreenerCondition> conditions;
  final ScreenerMetric sortMetric;
  final bool sortDescending;
  final DateTime createdAt;
  final DateTime updatedAt;

  AdvancedScreenerQuery toQuery({int page = 0, int pageSize = 50}) {
    return AdvancedScreenerQuery(
      universeType: universeType,
      universeRef: universeRef,
      conditions: conditions,
      logicOperator: logicOperator,
      sortMetric: sortMetric,
      sortDescending: sortDescending,
      page: page,
      pageSize: pageSize,
    );
  }
}

class ScreeningStrategyRepository {
  ScreeningStrategyRepository(this._db);
  final AppDatabase _db;

  Future<List<ScreeningStrategyView>> listStrategies() async {
    final rows = await (_db.select(
      _db.savedScreeningStrategies,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).get();
    return rows.map(_mapRow).toList();
  }

  Future<int> saveStrategy({
    required String name,
    String description = '',
    required AdvancedScreenerQuery query,
  }) async {
    final now = DateTime.now().toUtc();
    return _db
        .into(_db.savedScreeningStrategies)
        .insert(
          SavedScreeningStrategiesCompanion.insert(
            name: name.trim(),
            description: Value(description.trim()),
            universeType: Value(query.universeType.code),
            universeRef: Value(query.universeRef),
            logicOperator: Value(query.logicOperator.code),
            conditionsJson: query.encodeConditionsJson(),
            sortField: Value(query.sortMetric.code),
            sortDescending: Value(query.sortDescending),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> updateStrategy({
    required int id,
    required String name,
    required String description,
    required AdvancedScreenerQuery query,
  }) async {
    await (_db.update(
      _db.savedScreeningStrategies,
    )..where((t) => t.id.equals(id))).write(
      SavedScreeningStrategiesCompanion(
        name: Value(name.trim()),
        description: Value(description.trim()),
        universeType: Value(query.universeType.code),
        universeRef: Value(query.universeRef),
        logicOperator: Value(query.logicOperator.code),
        conditionsJson: Value(query.encodeConditionsJson()),
        sortField: Value(query.sortMetric.code),
        sortDescending: Value(query.sortDescending),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<int?> duplicateStrategy(int id, {String? newName}) async {
    final row = await (_db.select(
      _db.savedScreeningStrategies,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    final copyName = newName?.trim().isNotEmpty == true
        ? newName!.trim()
        : '${row.name} (Copy)';
    final now = DateTime.now().toUtc();
    return _db
        .into(_db.savedScreeningStrategies)
        .insert(
          SavedScreeningStrategiesCompanion.insert(
            name: copyName,
            description: Value(row.description),
            universeType: Value(row.universeType),
            universeRef: Value(row.universeRef),
            logicOperator: Value(row.logicOperator),
            conditionsJson: row.conditionsJson,
            sortField: Value(row.sortField),
            sortDescending: Value(row.sortDescending),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> deleteStrategy(int id) {
    return (_db.delete(
      _db.savedScreeningStrategies,
    )..where((t) => t.id.equals(id))).go();
  }

  ScreeningStrategyView _mapRow(SavedScreeningStrategy row) {
    return ScreeningStrategyView(
      id: row.id,
      name: row.name,
      description: row.description,
      universeType: ScreenerUniverseType.fromCode(row.universeType),
      universeRef: row.universeRef,
      logicOperator: ScreenerLogicOperator.fromCode(row.logicOperator),
      conditions: AdvancedScreenerQuery.decodeConditionsJson(
        row.conditionsJson,
      ),
      sortMetric:
          ScreenerMetric.fromCode(row.sortField) ?? ScreenerMetric.return1d,
      sortDescending: row.sortDescending,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}
