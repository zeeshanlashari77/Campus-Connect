import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import '../models/lost_found_item.dart';
import '../models/item_claim.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('campus_lost_found.db');
    return _database!;
  }

  Future<Database> _initDB(String fileName) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, fileName);

    return openDatabase(
      path,
      version: 4,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        place TEXT NOT NULL,
        type TEXT NOT NULL,
        category TEXT NOT NULL,
        time TEXT NOT NULL,
        isSaved INTEGER NOT NULL DEFAULT 0,
        description TEXT NOT NULL DEFAULT '',
        imageData TEXT NOT NULL DEFAULT ''
      )
    ''');

    await _createClaimsTable(db);
  }

  Future<void> _createClaimsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS claims (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        itemId INTEGER NOT NULL,
        itemName TEXT NOT NULL,
        claimantName TEXT NOT NULL,
        studentId TEXT NOT NULL,
        email TEXT NOT NULL,
        contact TEXT NOT NULL,
        reason TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'Pending',
        createdAt TEXT NOT NULL
      )
    ''');
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        'ALTER TABLE items ADD COLUMN isSaved INTEGER NOT NULL DEFAULT 0',
      );
    }

    if (oldVersion < 3) {
      await db.execute(
        "ALTER TABLE items ADD COLUMN description TEXT NOT NULL DEFAULT ''",
      );

      await db.execute(
        "ALTER TABLE items ADD COLUMN imageData TEXT NOT NULL DEFAULT ''",
      );
    }

    if (oldVersion < 4) {
      await _createClaimsTable(db);
    }
  }

  // ---------------- DEMO DATA ----------------

  Future<void> seedDemoItemsIfEmpty() async {
    final db = await database;

    await db.transaction((txn) async {
      final result = await txn.rawQuery('SELECT COUNT(*) as total FROM items');

      final count = result.first['total'] as int;

      // Never add demo data if reports already exist.
      if (count > 0) return;

      final demoItems = [
        {
          'name': 'Wireless Headphones',
          'place': 'University Library',
          'type': 'Lost',
          'category': 'Electronics',
          'time': 'Today • 9:15 AM',
          'isSaved': 0,
          'description': 'Black wireless headphones. Last seen near the library study tables.',
          'imageData': '',
        },
        {
          'name': 'Student ID Card',
          'place': 'Computer Science Block',
          'type': 'Found',
          'category': 'Documents',
          'time': 'Today • 10:30 AM',
          'isSaved': 0,
          'description':
              'A student ID card was found outside the computer lab.',
          'imageData': '',
        },
        {
          'name': 'Blue Water Bottle',
          'place': 'Cafeteria',
          'type': 'Lost',
          'category': 'Personal Items',
          'time': 'Yesterday • 1:20 PM',
          'isSaved': 0,
          'description': 'Blue reusable water bottle with a silver cap.',
          'imageData': '',
        },
        {
          'name': 'Black Wallet',
          'place': 'Main Auditorium',
          'type': 'Found',
          'category': 'Accessories',
          'time': 'Yesterday • 3:45 PM',
          'isSaved': 0,
          'description': 'Black wallet found after a university event.',
          'imageData': '',
        },
        {
          'name': 'USB Flash Drive',
          'place': 'Engineering Block',
          'type': 'Found',
          'category': 'Electronics',
          'time': 'Yesterday • 11:00 AM',
          'isSaved': 0,
          'description': 'A USB flash drive was found in a classroom.',
          'imageData': '',
        },
      ];

      for (final item in demoItems) {
        await txn.insert('items', item);
      }
    });
  }

  // ---------------- ITEMS ----------------

  Future<int> insertItem(LostFoundItem item) async {
    final db = await database;
    return db.insert('items', item.toMap());
  }

  Future<List<LostFoundItem>> getItems() async {
    final db = await database;
    final result = await db.query('items', orderBy: 'id DESC');
    return result.map((map) => LostFoundItem.fromMap(map)).toList();
  }

  Future<int> updateItem(LostFoundItem item) async {
    final db = await database;
    return db.update(
      'items',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<int> deleteItem(int id) async {
    final db = await database;

    await db.delete('claims', where: 'itemId = ?', whereArgs: [id]);

    return db.delete('items', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------- CLAIMS ----------------

  Future<int> insertClaim(ItemClaim claim) async {
    final db = await database;
    return db.insert('claims', claim.toMap());
  }

  Future<List<ItemClaim>> getClaims() async {
    final db = await database;
    final result = await db.query('claims', orderBy: 'id DESC');
    return result.map((map) => ItemClaim.fromMap(map)).toList();
  }

  Future<List<ItemClaim>> getClaimsForItem(int itemId) async {
    final db = await database;

    final result = await db.query(
      'claims',
      where: 'itemId = ?',
      whereArgs: [itemId],
      orderBy: 'id DESC',
    );

    return result.map((map) => ItemClaim.fromMap(map)).toList();
  }

  Future<int> updateClaimStatus(int claimId, String status) async {
    final db = await database;

    return db.update(
      'claims',
      {'status': status},
      where: 'id = ?',
      whereArgs: [claimId],
    );
  }

  Future<int> deleteClaim(int claimId) async {
    final db = await database;

    return db.delete('claims', where: 'id = ?', whereArgs: [claimId]);
  }
}
