import 'package:drift/drift.dart';
import 'package:my_sweet_home/core/id/id_generator.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';
import 'package:my_sweet_home/core/sync/domain/hlc.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/core/sync/domain/version_vector.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/change_capture.dart';
import 'package:my_sweet_home/data/sync/member_ack_store.dart';
import 'package:my_sweet_home/data/sync/natural_key_merger.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/data/sync/tables/sync_triggers.dart';
import 'package:my_sweet_home/features/sync/data/calendar_owner_guard.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_key_store.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_repository.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';

/// [HouseholdRepository] implementation over SQLite via Drift (RF-120, RF-125).
class DriftHouseholdRepository implements HouseholdRepository {
  final AppDatabase db;
  final HouseholdKeyStore keyStore;
  final SettingsRepository settingsRepository;
  final Clock clock;
  final IdGenerator idGenerator;

  AppDatabase get _db => db;
  HouseholdKeyStore get _keyStore => keyStore;
  SettingsRepository get _settingsRepository => settingsRepository;
  Clock get _clock => clock;
  IdGenerator get _idGenerator => idGenerator;

  final SyncTableRegistry _registry;
  final NaturalKeyMerger _naturalKeyMerger;

  DriftHouseholdRepository({
    required this.db,
    required this.keyStore,
    required this.settingsRepository,
    this.clock = const SystemClock(),
    this.idGenerator = const UuidV7Generator(),
    SyncTableRegistry? registry,
    NaturalKeyMerger? naturalKeyMerger,
  }) : _registry = registry ?? SyncTableRegistryImpl(),
       _naturalKeyMerger = naturalKeyMerger ?? NaturalKeyMerger(clock: clock);

  @override
  Future<Result<Household?, Failure>> getHousehold() async {
    try {
      final rows =
          await (_db.select(_db.syncHouseholds)
                ..where((tbl) => tbl.active.equals(true))
                ..orderBy([(tbl) => OrderingTerm.desc(tbl.joinedAt)]))
              .get();

      if (rows.isEmpty) {
        return const Ok(null);
      }

      if (rows.length > 1) {
        // Auto-recovery: deactivates redundant households keeping most recent
        for (var i = 1; i < rows.length; i++) {
          await (_db.update(_db.syncHouseholds)
                ..where((tbl) => tbl.id.equals(rows[i].id)))
              .write(const SyncHouseholdsCompanion(active: Value(false)));
        }
      }

      return Ok(_mapHousehold(rows.first));
    } catch (e) {
      return Err(HouseholdFailure('Falha ao obter casa', e));
    }
  }

  @override
  Stream<Household?> watchHousehold() {
    return (_db.select(_db.syncHouseholds)
          ..where((tbl) => tbl.active.equals(true))
          ..orderBy([(tbl) => OrderingTerm.desc(tbl.joinedAt)]))
        .watch()
        .map((rows) => rows.isEmpty ? null : _mapHousehold(rows.first));
  }

  @override
  Future<Result<List<Member>, Failure>> getMembers() async {
    try {
      final rows =
          await (_db.select(_db.syncMembers)
                ..where((tbl) => tbl.isActive.equals(true))
                ..orderBy([(tbl) => OrderingTerm.asc(tbl.joinedAt)]))
              .get();

      return Ok(rows.map(_mapMember).toList());
    } catch (e) {
      return Err(HouseholdFailure('Falha ao listar membros', e));
    }
  }

  @override
  Stream<List<Member>> watchMembers() {
    return (_db.select(_db.syncMembers)
          ..where((tbl) => tbl.isActive.equals(true))
          ..orderBy([(tbl) => OrderingTerm.asc(tbl.joinedAt)]))
        .watch()
        .map((rows) => rows.map(_mapMember).toList());
  }

  @override
  Future<Result<Household, Failure>> createHousehold({
    required String name,
    required String deviceName,
    required Set<SyncArea> sharedAreas,
    required HouseholdKey key,
  }) async {
    try {
      await _settingsRepository.setHouseholdSyncAllowed(true);
      await _settingsRepository.setMemberAnnounced(false);

      final householdId = _idGenerator.newId();
      final siteId = _idGenerator.newId();
      final memberId = _idGenerator.newId();
      final nowUtc = _clock.nowUtc();
      final nowIso = nowUtc.toIso8601String();

      final effectiveAreas = SyncTableRegistryImpl.effectiveAreas(sharedAreas);
      final areasString = effectiveAreas.map((a) => a.name).join(',');

      final household = Household(
        id: householdId,
        name: name,
        localSiteId: siteId,
        sharedAreas: effectiveAreas,
        createdAt: nowUtc,
        joinedAt: nowUtc,
      );

      await _db.transaction(() async {
        // Desativa qualquer casa ativa anterior
        await (_db.update(_db.syncHouseholds)
              ..where((tbl) => tbl.active.equals(true)))
            .write(const SyncHouseholdsCompanion(active: Value(false)));
        await (_db.update(_db.syncMembers)
              ..where((tbl) => tbl.isActive.equals(true)))
            .write(const SyncMembersCompanion(isActive: Value(false)));

        await _db
            .into(_db.syncHouseholds)
            .insertOnConflictUpdate(
              SyncHouseholdsCompanion.insert(
                id: householdId,
                name: name,
                localSiteId: siteId,
                sharedAreas: areasString,
                createdAt: nowIso,
                joinedAt: nowIso,
                active: const Value(true),
              ),
            );

        await _db
            .into(_db.syncMembers)
            .insert(
              SyncMembersCompanion.insert(
                id: memberId,
                householdId: householdId,
                siteId: siteId,
                name: deviceName,
                joinedAt: nowIso,
                lastSeenAt: Value(nowIso),
                isActive: const Value(true),
              ),
            );
      });

      final keyResult = await _keyStore.write(key);
      if (keyResult.isErr) {
        return Err(keyResult.failureOrNull!);
      }

      await runInitialBackfill(household);

      return Ok(household);
    } catch (e) {
      return Err(HouseholdFailure('Falha ao criar casa', e));
    }
  }

  @override
  Future<Result<void, Failure>> updateSharedAreas(Set<SyncArea> areas) async {
    try {
      final effective = SyncTableRegistryImpl.effectiveAreas(areas);
      final areasString = effective.map((a) => a.name).join(',');

      await (_db.update(_db.syncHouseholds)
            ..where((tbl) => tbl.active.equals(true)))
          .write(SyncHouseholdsCompanion(sharedAreas: Value(areasString)));

      return const Ok(null);
    } catch (e) {
      return Err(
        HouseholdFailure('Falha ao atualizar áreas compartilhadas', e),
      );
    }
  }

  @override
  Future<Result<int, Failure>> runInitialBackfill(Household household) async {
    try {
      var count = 0;
      final nowMillis = _clock.nowUtc().millisecondsSinceEpoch;
      final hlc = Hlc.now(
        siteId: household.localSiteId,
        nowMillis: nowMillis,
      ).pack();
      final nowIso = _clock.nowUtc().toIso8601String();

      await _db.transaction(() async {
        for (final spec in _registry.tables) {
          final columns = SyncTriggers.syncedTablesAndColumns[spec.table];
          if (columns == null || columns.isEmpty) continue;

          final rows = await _db
              .customSelect('SELECT * FROM ${spec.table}')
              .get();
          for (final row in rows) {
            final String? rowId;
            if (spec.table == 'recipe_tags') {
              final recipeId = row.data['recipe_id']?.toString();
              final tag = row.data['tag']?.toString();
              rowId = (recipeId != null && tag != null)
                  ? '$recipeId:$tag'
                  : null;
            } else {
              rowId = row.data['id']?.toString();
            }
            if (rowId == null) continue;

            final area = spec.areaOf(row.data);
            final expandedAreas = SyncTableRegistryImpl.expandLegacyAreas(
              household.sharedAreas,
            );
            if (!expandedAreas.contains(area)) continue;

            for (final col in columns) {
              if (spec.excludedColumns.contains(col)) continue;

              final inserted = await _db.customInsert(
                'INSERT OR IGNORE INTO sync_column_versions '
                '(table_name, row_id, column_name, hlc, site_id, updated_at) '
                'VALUES (?, ?, ?, ?, ?, ?)',
                variables: [
                  Variable.withString(spec.table),
                  Variable.withString(rowId),
                  Variable.withString(col),
                  Variable.withString(hlc),
                  Variable.withString(household.localSiteId),
                  Variable.withString(nowIso),
                ],
              );
              if (inserted > 0) count++;
            }
          }
        }
      });

      return Ok(count);
    } catch (e) {
      return Err(HouseholdFailure('Falha ao executar backfill inicial', e));
    }
  }

  @override
  Future<Result<bool, Failure>> hasPendingLocalChanges() async {
    try {
      final household = (await getHousehold()).valueOrNull;
      if (household == null) return const Ok(false);

      final members = (await getMembers()).valueOrNull ?? [];
      final otherMembers = members
          .where((m) => m.siteId != household.localSiteId && m.active)
          .toList();

      if (otherMembers.isEmpty) {
        // If this is the only device and local versions exist, changes exist only on this device (CA-6.1)
        final localCount = await _db
            .customSelect(
              'SELECT COUNT(*) AS c FROM sync_column_versions WHERE site_id = ?',
              variables: [Variable.withString(household.localSiteId)],
            )
            .getSingle();
        final c = localCount.data['c'] as int? ?? 0;
        return Ok(c > 0);
      }

      // If there are other active members, check active member acks (RN-428).
      final maxLocalRow = await _db
          .customSelect(
            'SELECT MAX(hlc) AS max_hlc FROM sync_column_versions WHERE site_id = ?',
            variables: [Variable.withString(household.localSiteId)],
          )
          .getSingle();
      final maxHlcStr = maxLocalRow.data['max_hlc'] as String?;
      if (maxHlcStr == null) return const Ok(false);

      final maxLocalHlc = Hlc.parse(maxHlcStr);
      final ackStore = MemberAckStore(db: _db, clock: _clock);
      final acks = await ackStore.activeMemberAcks(household.id);
      for (final member in otherMembers) {
        final memberAck = acks[member.siteId] ?? VersionVector.empty;
        if (!memberAck.covers(maxLocalHlc)) {
          return const Ok(true);
        }
      }
      return const Ok(false);
    } catch (e) {
      return Err(HouseholdFailure('Falha ao verificar mudanças pendentes', e));
    }
  }

  /// Foreign-key-safe deletion order for wiping shared and derived household
  /// data while keeping base catalog rows (`products`, `product_aliases`).
  static const List<String> _wipeOrder = [
    'price_points',
    'bill_payments',
    'expenses',
    'purchase_items',
    'purchases',
    'budgets',
    'bills',
    'shopping_items',
    'shopping_lists',
    'recipe_ingredients',
    'recipe_tags',
    'recipes',
    'stock_items',
    'checklist_items',
    'tasks',
    'recurring_rules',
    'stores',
    'categories',
  ];

  @override
  Future<Result<void, Failure>> leaveHousehold({required bool keepCopy}) async {
    try {
      final household = (await getHousehold()).valueOrNull;
      if (household == null) return const Ok(null);

      final updatedTables = <TableUpdate>{
        const TableUpdate('sync_household', kind: UpdateKind.update),
        const TableUpdate('sync_members', kind: UpdateKind.delete),
        const TableUpdate('sync_column_versions', kind: UpdateKind.delete),
        const TableUpdate('sync_peer_vectors', kind: UpdateKind.delete),
        const TableUpdate('sync_row_tombstones', kind: UpdateKind.delete),
        const TableUpdate('sync_member_acks', kind: UpdateKind.delete),
        const TableUpdate('sync_applied_bundles', kind: UpdateKind.delete),
        const TableUpdate('sync_compaction_horizon', kind: UpdateKind.delete),
      };

      final changeCapture = ChangeCapture(db: _db, clock: _clock);
      await changeCapture.runAsRemote(() async {
        await _db.transaction(() async {
          // Deactivate the household before any deletes so triggers cannot fire.
          await (_db.update(_db.syncHouseholds)
                ..where((tbl) => tbl.id.equals(household.id)))
              .write(const SyncHouseholdsCompanion(active: Value(false)));

          if (!keepCopy) {
            // Break links from preserved catalog and cyclic purchase/expense FKs
            await _db.customStatement(
              'UPDATE products SET category_id = NULL WHERE category_id IS NOT NULL',
            );
            await _db.customStatement(
              'UPDATE purchases SET expense_id = NULL WHERE expense_id IS NOT NULL',
            );
            updatedTables.add(
              const TableUpdate('products', kind: UpdateKind.update),
            );

            for (final table in _wipeOrder) {
              await _db.customStatement('DELETE FROM $table');
              updatedTables.add(TableUpdate(table, kind: UpdateKind.delete));
            }
          }

          // Clear members and all sync metadata tables
          await _db.delete(_db.syncMembers).go();
          await _db.customStatement('DELETE FROM sync_column_versions');
          await _db.customStatement('DELETE FROM sync_peer_vectors');
          await _db.customStatement('DELETE FROM sync_row_tombstones');
          await _db.customStatement('DELETE FROM sync_member_acks');
          await _db.customStatement('DELETE FROM sync_applied_bundles');
          await _db.customStatement('DELETE FROM sync_compaction_horizon');
          await _db.customStatement(
            'DELETE FROM settings WHERE key = ? AND value = ?',
            [CalendarOwnerGuard.settingKey, household.localSiteId],
          );
        });
      });

      _db.notifyUpdates(updatedTables);

      // Wipe secure key and revoke sync consent
      await _keyStore.wipe();
      await _settingsRepository.setHouseholdSyncAllowed(false);
      await _settingsRepository.setMemberAnnounced(false);

      return const Ok(null);
    } catch (e) {
      return Err(HouseholdFailure('Falha ao sair da casa', e));
    }
  }

  @override
  Future<Result<HouseholdJoinPreviewData, Failure>> getJoinPreviewData() async {
    try {
      var homeCount = 0;
      var financeCount = 0;
      var catalogCount = 0;

      for (final spec in _registry.tables) {
        if (spec.derived) continue;

        if (spec.table == 'recurring_rules') {
          final homeRules = await _db
              .customSelect(
                "SELECT COUNT(*) AS c FROM recurring_rules WHERE kind = 'task'",
              )
              .getSingle();
          homeCount += homeRules.read<int>('c');

          final finRules = await _db
              .customSelect(
                "SELECT COUNT(*) AS c FROM recurring_rules WHERE kind IN ('expense', 'bill')",
              )
              .getSingle();
          financeCount += finRules.read<int>('c');
          continue;
        }

        final result = await _db
            .customSelect('SELECT COUNT(*) AS c FROM ${spec.table}')
            .getSingle();
        final count = result.read<int>('c');

        final area = spec.areaOf(const {});
        switch (area) {
          case SyncArea.home:
          case SyncArea.shopping:
          case SyncArea.checklist:
          case SyncArea.tasks:
          case SyncArea.recipes:
          case SyncArea.stock:
            homeCount += count;
          case SyncArea.finance:
          case SyncArea.bills:
          case SyncArea.expenses:
            financeCount += count;
          case SyncArea.catalog:
            catalogCount += count;
        }
      }

      return Ok(
        HouseholdJoinPreviewData(
          homeRecordsCount: homeCount,
          financeRecordsCount: financeCount,
          catalogRecordsCount: catalogCount,
        ),
      );
    } catch (e) {
      return Err(HouseholdFailure('Falha ao obter prévia dos dados', e));
    }
  }

  @override
  Future<Result<Household, Failure>> joinHousehold({
    required String householdId,
    required String householdName,
    required String deviceName,
    required Set<SyncArea> sharedAreas,
    required HouseholdKey key,
    List<Member> existingMembers = const [],
  }) async {
    try {
      await _settingsRepository.setHouseholdSyncAllowed(true);
      await _settingsRepository.setMemberAnnounced(false);

      final keyResult = await _keyStore.write(key);
      if (keyResult.isErr) {
        return Err(keyResult.failureOrNull!);
      }

      final siteId = _idGenerator.newId();
      final selfMemberId = _idGenerator.newId();
      final nowUtc = _clock.nowUtc();
      final nowIso = nowUtc.toIso8601String();

      final effectiveAreas = SyncTableRegistryImpl.effectiveAreas(sharedAreas);
      final areasString = effectiveAreas.map((a) => a.name).join(',');

      final household = Household(
        id: householdId,
        name: householdName,
        localSiteId: siteId,
        sharedAreas: effectiveAreas,
        createdAt: nowUtc,
        joinedAt: nowUtc,
      );

      await _db.transaction(() async {
        // Desativa qualquer casa ativa anterior
        await (_db.update(_db.syncHouseholds)
              ..where((tbl) => tbl.active.equals(true)))
            .write(const SyncHouseholdsCompanion(active: Value(false)));
        await (_db.update(_db.syncMembers)
              ..where((tbl) => tbl.isActive.equals(true)))
            .write(const SyncMembersCompanion(isActive: Value(false)));

        await _db
            .into(_db.syncHouseholds)
            .insertOnConflictUpdate(
              SyncHouseholdsCompanion.insert(
                id: householdId,
                name: householdName,
                localSiteId: siteId,
                sharedAreas: areasString,
                createdAt: nowIso,
                joinedAt: nowIso,
                active: const Value(true),
              ),
            );

        await _db
            .into(_db.syncMembers)
            .insert(
              SyncMembersCompanion.insert(
                id: selfMemberId,
                householdId: householdId,
                siteId: siteId,
                name: deviceName,
                joinedAt: nowIso,
                lastSeenAt: Value(nowIso),
                isActive: const Value(true),
              ),
            );

        for (final m in existingMembers) {
          if (m.siteId == siteId) continue;
          await _db
              .into(_db.syncMembers)
              .insertOnConflictUpdate(
                SyncMembersCompanion.insert(
                  id: m.id,
                  householdId: householdId,
                  siteId: m.siteId,
                  name: m.name,
                  joinedAt: m.joinedAt.toUtc().toIso8601String(),
                  lastSeenAt: Value(m.lastSeenAt?.toUtc().toIso8601String()),
                  isActive: Value(m.active),
                ),
              );
        }
      });

      await runInitialBackfill(household);
      await _naturalKeyMerger.mergeAll(_db);

      return Ok(household);
    } catch (e) {
      return Err(HouseholdFailure('Falha ao entrar na casa', e));
    }
  }

  @override
  Future<Result<void, Failure>> removeMember(String memberId) async {
    try {
      await (_db.update(_db.syncMembers)
            ..where((tbl) => tbl.id.equals(memberId)))
          .write(const SyncMembersCompanion(isActive: Value(false)));
      return const Ok(null);
    } catch (e) {
      return Err(HouseholdFailure('Falha ao remover membro', e));
    }
  }

  @override
  Future<Result<void, Failure>> upsertMember({
    required String siteId,
    required String deviceName,
    DateTime? lastSeenAt,
  }) async {
    try {
      final household = (await getHousehold()).valueOrNull;
      if (household == null) return const Ok(null);
      if (siteId == household.localSiteId) return const Ok(null);

      final nowUtc = _clock.nowUtc();
      final nowIso = (lastSeenAt ?? nowUtc).toUtc().toIso8601String();

      final existing =
          await (_db.select(_db.syncMembers)
                ..where(
                  (tbl) =>
                      tbl.householdId.equals(household.id) &
                      tbl.siteId.equals(siteId),
                )
                ..limit(1))
              .getSingleOrNull();

      if (existing == null) {
        await _db
            .into(_db.syncMembers)
            .insert(
              SyncMembersCompanion.insert(
                id: _idGenerator.newId(),
                householdId: household.id,
                siteId: siteId,
                name: deviceName.isEmpty ? 'Aparelho' : deviceName,
                joinedAt: nowIso,
                lastSeenAt: Value(nowIso),
                isActive: const Value(true),
              ),
            );
      } else if (!existing.isActive) {
        return const Ok(null);
      } else {
        await (_db.update(
          _db.syncMembers,
        )..where((tbl) => tbl.id.equals(existing.id))).write(
          SyncMembersCompanion(
            name: deviceName.isNotEmpty
                ? Value(deviceName)
                : const Value.absent(),
            lastSeenAt: Value(nowIso),
          ),
        );
      }
      return const Ok(null);
    } catch (e) {
      return Err(HouseholdFailure('Falha ao atualizar membro', e));
    }
  }

  Household _mapHousehold(SyncHousehold row) {
    final rawAreas = <SyncArea>{};
    for (final part in row.sharedAreas.split(',')) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      for (final area in SyncArea.values) {
        if (area.name == trimmed) {
          rawAreas.add(area);
        }
      }
    }
    final areas = SyncTableRegistryImpl.expandLegacyAreas(rawAreas);

    return Household(
      id: row.id,
      name: row.name,
      localSiteId: row.localSiteId,
      sharedAreas: areas,
      createdAt: DateTime.parse(row.createdAt),
      joinedAt: DateTime.parse(row.joinedAt),
      active: row.active,
    );
  }

  Member _mapMember(SyncMember row) {
    return Member(
      id: row.id,
      householdId: row.householdId,
      siteId: row.siteId,
      name: row.name,
      joinedAt: DateTime.parse(row.joinedAt),
      lastSeenAt: row.lastSeenAt == null
          ? null
          : DateTime.parse(row.lastSeenAt!),
      active: row.isActive,
    );
  }
}
