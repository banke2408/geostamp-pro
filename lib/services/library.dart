import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as digest;
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/model.dart';

class Envelope {
  final cipher = AesGcm.with256bits();
  Future<Uint8List> seal(Uint8List bytes, SecretKey key, String label) async {
    final box = await cipher.encrypt(
      bytes,
      secretKey: key,
      aad: utf8.encode(label),
    );
    return box.concatenation();
  }

  Future<Uint8List> open(Uint8List blob, SecretKey key, String label) async {
    final box = SecretBox.fromConcatenation(
      blob,
      nonceLength: 12,
      macLength: 16,
    );
    return Uint8List.fromList(
      await cipher.decrypt(box, secretKey: key, aad: utf8.encode(label)),
    );
  }
}

class Library {
  Library(this.db, this.dir);
  final Database db;
  final Directory dir;
  final vault = Envelope();
  static const storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );
  static Future<Library> open({Directory? root}) async {
    final dir = root ?? await getApplicationSupportDirectory();
    final db = await openDatabase(
      '${dir.path}/library.db',
      version: 1,
      onConfigure: (db) async {
        await db.rawQuery('PRAGMA secure_delete = ON');
      },
      onCreate: (db, _) => db.execute(
        'CREATE TABLE media (id TEXT PRIMARY KEY, private INTEGER NOT NULL, record BLOB NOT NULL)',
      ),
    );
    return Library(db, dir);
  }

  Future<SecretKey> unlockKey() async {
    const name = 'vault.v1';
    final saved = await storage.read(key: name);
    if (saved != null) return SecretKey(base64Decode(saved));
    if ((await db.query('media', where: 'private = 1', limit: 1)).isNotEmpty) {
      throw StateError('Vault key unavailable');
    }
    final key = await vault.cipher.newSecretKey();
    await storage.write(
      key: name,
      value: base64Encode(await key.extractBytes()),
    );
    return key;
  }

  final signing = Ed25519();
  Future<SimpleKeyPair> signingKey() async {
    const name = 'signing.v1';
    final saved = await storage.read(key: name);
    if (saved != null) return signing.newKeyPairFromSeed(base64Decode(saved));
    final key = await signing.newKeyPair();
    await storage.write(
      key: name,
      value: base64Encode(await key.extractPrivateKeyBytes()),
    );
    return key;
  }

  File file(String id, String kind) => File('${dir.path}/$id.$kind');
  Future<Uint8List> encode(
    Uint8List data,
    SecretKey? key,
    String label,
  ) async => key == null ? data : vault.seal(data, key, label);
  Future<Uint8List> decode(
    Uint8List data,
    SecretKey? key,
    String label,
  ) async => key == null ? data : vault.open(data, key, label);
  Future<Uint8List> record(Entry e, SecretKey? key) =>
      encode(utf8.encode(jsonEncode(e.toJson())), key, '${e.shot.id}.json');
  Future<List<Entry>> list(SecretKey? key) async {
    final rows = await db.query(
      'media',
      where: 'private=?',
      whereArgs: [key == null ? 0 : 1],
      orderBy: 'rowid DESC',
    );
    final result = <Entry>[];
    for (final row in rows) {
      final plain = await decode(
        row['record'] as Uint8List,
        key,
        "${row['id']}.json",
      );
      result.add(Entry.fromJson(jsonDecode(utf8.decode(plain))));
    }
    return result;
  }

  Future<Entry> save(
    Shot s,
    Media m,
    SecretKey? key, {
    bool sign = false,
    Uint8List? original,
  }) async {
    final id = s.id;
    final hash = digest.sha256.convert(m.bytes).toString();
    var e = Entry(s, hash, size: m.bytes.length + (original?.length ?? 0));
    if (sign) {
      final signature = await signing.sign(
        e.signedBytes,
        keyPair: await signingKey(),
      );
      e = Entry(
        s,
        hash,
        signature: base64Encode(signature.bytes),
        publicKey: base64Encode((signature.publicKey as SimplePublicKey).bytes),
        size: e.size,
      );
    }
    final parts = {
      (s.video ? 'mp4' : 'media'): m.bytes,
      'thumb': m.thumb,
      'original': ?original,
    };
    try {
      for (final p in parts.entries) {
        await file(
          id,
          p.key,
        ).writeAsBytes(await encode(p.value, key, '$id.${p.key}'), flush: true);
      }
      await db.insert('media', {
        'id': id,
        'private': key == null ? 0 : 1,
        'record': await record(e, key),
      });
    } catch (_) {
      for (final k in parts.keys) {
        final f = file(id, k);
        if (await f.exists()) await f.delete();
      }
      rethrow;
    }
    return e;
  }

  Future<Uint8List> read(
    Entry e,
    SecretKey? key, [
    String kind = 'media',
  ]) async {
    final id = e.shot.id;
    if (kind == 'media' && e.shot.video) kind = 'mp4';
    return decode(await file(id, kind).readAsBytes(), key, '$id.$kind');
  }

  Future<bool> verify(Entry e, SecretKey? key) async {
    if (digest.sha256.convert(await read(e, key)).toString() != e.hash) {
      return false;
    }
    if (e.signature.isEmpty) return true;
    final pub = await (await signingKey()).extractPublicKey();
    return base64Encode(pub.bytes) == e.publicKey &&
        await signing.verify(
          e.signedBytes,
          signature: Signature(base64Decode(e.signature), publicKey: pub),
        );
  }

  Future<void> favorite(Entry e, SecretKey? key) async {
    e.favorite = !e.favorite;
    try {
      await db.update(
        'media',
        {'record': await record(e, key)},
        where: 'id=?',
        whereArgs: [e.shot.id],
      );
    } catch (_) {
      e.favorite = !e.favorite;
      rethrow;
    }
  }

  Future<void> remove(Entry e) async {
    final id = e.shot.id;
    for (final kind in ['original', 'thumb', 'media', 'mp4']) {
      final f = file(id, kind);
      if (await f.exists()) await f.delete();
    }
    await db.delete('media', where: 'id=?', whereArgs: [id]);
  }
}
