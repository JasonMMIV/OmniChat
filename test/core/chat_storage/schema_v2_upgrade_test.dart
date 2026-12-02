import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/context_checkpoint.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/services/chat/storage/app_database.dart';
import 'package:OmniChat/core/services/chat/storage/chat_database_files.dart';
import 'package:OmniChat/core/services/chat/storage/chat_repository.dart';
import 'package:OmniChat/core/services/chat/storage/database_installation_gate.dart';

void main() {
  late Directory directory;
  late ChatDatabaseFiles files;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('omnichat_upgrade_');
    files = ChatDatabaseFiles(directory);
  });

  tearDown(() async {
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  Future<void> createV1Database() async {
    final db = AppDatabase.open(
      files.database,
      background: false,
      synchronousFull: true,
    );
    try {
      final repo = ChatRepository(db);
      await repo.putMigrationMeta(<String, String>{
        'database_id': 'db-upgrade-1',
        'source': 'fresh',
        'state': 'complete_clean',
        'installed_schema_version': '1',
        'installed_by_app_version': '1.29.1',
      });
      await repo.upsertConversation(
        Conversation(id: 'c1', title: 'kept conversation'),
      );
      await repo.appendMessage(
        ChatMessage(
          id: 'm1',
          role: 'user',
          content: 'hello before upgrade',
          conversationId: 'c1',
        ),
      );
      await db.checkpointAndTruncate();
    } finally {
      await db.close();
    }

    // Turn the current-schema file into a real v1 file: the new table did not
    // exist in 1.29.x and the user_version was 1.
    final raw = sqlite3.open(files.database.path);
    try {
      raw.execute('PRAGMA foreign_keys = OFF');
      raw.execute('DROP TABLE IF EXISTS context_checkpoints');
      raw.execute('UPDATE migration_meta SET value = ? WHERE key = ?', <Object?>[
        '1',
        'installed_schema_version',
      ]);
      raw.execute('PRAGMA user_version = 1');
      raw.execute('PRAGMA wal_checkpoint(TRUNCATE)');
    } finally {
      raw.close();
    }
    await files.deleteSidecars(files.database);
  }

  Future<ChatInstallationResult> runGate() {
    return DatabaseInstallationGate(
      directory: directory,
      appVersion: 'test',
    ).ensureReady();
  }

  test('normal startup upgrades v1 to v2 without losing rows', () async {
    await createV1Database();
    final before = await probeDatabase(files.database);
    expect(before.userVersion, 1);

    final result = await runGate();
    expect(result.state, ChatInstallationState.ready);
    final probe = await probeDatabase(files.database);
    expect(probe.userVersion, currentChatSchemaVersion);
    expect(probe.databaseId, 'db-upgrade-1');
    expect(probe.meta['upgraded_from_schema_version'], '1');
    expect(await files.installationReceipt.exists(), isTrue);

    final db = AppDatabase.open(files.database, background: false);
    final repo = ChatRepository(db);
    try {
      await db.verifyHealthy();
      final conversation = await repo.getConversation('c1');
      expect(conversation, isNotNull);
      expect(conversation!.title, 'kept conversation');
      final messages = await repo.getMessages('c1');
      expect(messages.single.content, 'hello before upgrade');
      expect(await repo.listContextCheckpoints('c1'), isEmpty);
    } finally {
      await db.close();
    }
  });

  test('legacyImportDisabled startup upgrades v1 to v2', () async {
    await createV1Database();
    await files.writeJsonAtomically(files.legacyImportDisabled, <String, dynamic>{
      'format': 1,
      'reason': 'reset',
    });

    final result = await runGate();
    expect(result.state, ChatInstallationState.ready);
    final probe = await probeDatabase(files.database);
    expect(probe.userVersion, currentChatSchemaVersion);
    expect(probe.databaseId, 'db-upgrade-1');
  });

  test('a checkpoint written after upgrade survives a second launch', () async {
    await createV1Database();
    expect((await runGate()).state, ChatInstallationState.ready);

    final db = AppDatabase.open(files.database, background: false);
    final repo = ChatRepository(db);
    try {
      final now = DateTime.now();
      await repo.upsertContextCheckpoint(
        ContextCheckpoint(
          id: 'cp1',
          conversationId: 'c1',
          summary: 'summary',
          originalSummary: 'summary',
          sourceStartGroupId: 'g1',
          sourceEndGroupId: 'g2',
          sourceFingerprint: 'fp',
          templateId: 'general',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await db.checkpointAndTruncate();
    } finally {
      await db.close();
    }

    expect((await runGate()).state, ChatInstallationState.ready);
    final reopened = AppDatabase.open(files.database, background: false);
    try {
      expect(
        (await ChatRepository(reopened).listContextCheckpoints('c1')).single.id,
        'cp1',
      );
    } finally {
      await reopened.close();
    }
  });
}
