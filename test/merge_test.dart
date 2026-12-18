import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shake_rack/models/models.dart';
import 'package:shake_rack/services/board.dart';
import 'package:shake_rack/services/merge.dart';
import 'package:shake_rack/services/store.dart';

CompanyCard card(String id, String name,
        {List<String> items = const ['Mimari Proje'],
        DateTime? updatedAt,
        double? sortKey}) =>
    CompanyCard(
      id: id,
      name: name,
      items: items.map((t) => ProjectItem(type: t)).toList(),
      createdAt: DateTime(2026, 1, 1),
      updatedAt: updatedAt ?? DateTime(2026, 1, 1),
      sortKey: sortKey,
    );

List<Map<String, dynamic>> json(List<CompanyCard> l) => l.map((e) => e.toJson()).toList();

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Kart birleştirme (iki telefon)', () {
    test('arkadaşın eski listesi yöneticinin yeni kartını silmez', () {
      // yönetici bulutta yeni kart ekledi; arkadaşın telefonu eski listeyle kaldı
      final remote = parseCards(json([card('a', 'Eski Firma', sortKey: 0), card('b', 'YENİ Firma', sortKey: 1)]));
      final local = parseCards(json([card('a', 'Eski Firma', sortKey: 0)]));
      final m = mergeCards(local, remote);
      expect(m.map((c) => c.name), ['Eski Firma', 'YENİ Firma']);
    });

    test('yerelde yeni eklenen kart bulutta yoksa kalır', () {
      final remote = parseCards(json([card('a', 'A', sortKey: 0)]));
      final local = parseCards(json([card('a', 'A', sortKey: 0), card('n', 'Benim yeni', sortKey: 5)]));
      expect(mergeCards(local, remote).map((c) => c.id), ['a', 'n']);
    });

    test('iki kişi aynı kartın farklı maddelerini tikler → ikisi de kalır', () {
      final base = card('a', 'Firma', items: ['Mimari Proje', 'Elektrik Projesi']);
      final local = parseCards(json([base]));
      final remote = parseCards(json([base]));
      final t = DateTime(2026, 2, 1);
      local.single.items[0]
        ..done = true
        ..doneBy = 'ben'
        ..updatedAt = t;
      remote.single.items[1]
        ..done = true
        ..doneBy = 'o'
        ..updatedAt = t.add(const Duration(seconds: 1));
      final m = mergeCards(local, remote).single;
      expect(m.items[0].done, isTrue);
      expect(m.items[0].doneBy, 'ben');
      expect(m.items[1].done, isTrue);
      expect(m.items[1].doneBy, 'o');
    });

    test('aynı madde iki yerde değişti → yenisi kazanır, eşitse bulut', () {
      final base = card('a', 'Firma');
      final local = parseCards(json([base]));
      final remote = parseCards(json([base]));
      local.single.items[0]
        ..done = true
        ..doneBy = 'ben'
        ..updatedAt = DateTime(2026, 2, 1, 10);
      remote.single.items[0]
        ..done = false
        ..updatedAt = DateTime(2026, 2, 1, 11); // daha sonra tik kaldırıldı
      expect(mergeCards(local, remote).single.items[0].done, isFalse);

      // eşitlik: bulut kazanır
      final l2 = parseCards(json([base]));
      final r2 = parseCards(json([base]));
      l2.single.items[0].done = true;
      r2.single.items[0].done = false;
      expect(mergeCards(l2, r2).single.items[0].done, isFalse);
    });

    test('kartın adı: updatedAt yeni olan kazanır, nesne yerinde güncellenir', () {
      final local = parseCards(json([card('a', 'Eski ad', updatedAt: DateTime(2026, 1, 2))]));
      final remote = parseCards(json([card('a', 'Yeni ad', updatedAt: DateTime(2026, 1, 3))]));
      final obj = local.single;
      final m = mergeCards(local, remote);
      expect(m.single, same(obj));
      expect(obj.name, 'Yeni ad');

      final l3 = parseCards(json([card('a', 'Daha yeni', updatedAt: DateTime(2026, 1, 9))]));
      expect(mergeCards(l3, remote).single.name, 'Daha yeni');
    });

    test('kalıcı silinen kart diğer telefondan geri gelmez', () {
      final local = parseCards(json([card('a', 'A')]));
      final remote = parseCards(json([card('a', 'A', updatedAt: DateTime(2026, 3, 1))]));
      remote.single
        ..deleted = true
        ..purged = true;
      final m = mergeCards(local, remote).single;
      expect(m.purged, isTrue);
      expect(m.deleted, isTrue);
    });

    test('sıra: en son sürükleyen kazanır', () {
      final local = parseCards(json([card('a', 'A', sortKey: 0), card('b', 'B', sortKey: 1)]));
      final remote = parseCards(json([card('a', 'A', sortKey: 1), card('b', 'B', sortKey: 0)]));
      for (final c in remote) {
        c.sortAt = DateTime(2026, 4, 1);
      }
      expect(mergeCards(local, remote).map((c) => c.id), ['b', 'a']);
    });

    test('eski kayıtlar (zaman damgasız): listedeki yer sıradır, bulut kazanır', () {
      final old = [
        {'id': 'x', 'name': 'X', 'createdAt': '2026-01-01T00:00:00.000', 'items': []},
        {'id': 'y', 'name': 'Y', 'createdAt': '2025-01-01T00:00:00.000', 'items': []},
      ];
      final cards = parseCards(old);
      expect(cards.map((c) => c.sortKey), [0.0, 1.0]);
      final local = parseCards(old);
      local.first.name = 'yerel değişiklik';
      expect(mergeCards(local, parseCards(old)).first.name, 'X');
    });
  });

  group('Projeler eşitlemesi', () {
    Map<String, dynamic> doc(List<CompanyCard> cards, {String by = 'baska-cihaz'}) => {
          'owner': 'p-admin',
          'projectsName': 'Projeler',
          'projectTypes': ['Mimari Proje'],
          'cards': json(cards),
          'people': {
            'p-admin': {'name': 'Emirhan', 'color': 0xFF8B6A3E, 'role': 'owner'},
          },
          'updatedBy': by,
        };

    RackStore guest() => RackStore()
      ..uid = 'p-guest'
      ..deviceId = 'bu-cihaz'
      ..profile = const Member(id: 'p-guest', name: 'Mert', color: Color(0xFF14A3A3));

    test('yöneticinin yeni kartı gelir, buradaki tik kaybolmaz', () {
      final s = guest();
      s.applyProjectsAccess('edit');
      s.applyProjectsSnapshot(doc([card('a', 'Firma A', sortKey: 0)]));
      final a = s.projects.cards.single;
      s.projects.toggleItem(a, a.items.single); // henüz buluta gitmedi

      // yönetici bu sırada yeni kart ekledi (eski tiksiz hali de belgede)
      s.applyProjectsSnapshot(
          doc([card('a', 'Firma A', sortKey: 0), card('b', 'Firma B', sortKey: 1)]),
          pending: true);
      expect(s.projects.live.map((c) => c.name), ['Firma A', 'Firma B']);
      expect(s.projects.cards.first.items.single.done, isTrue);
    });

    test('kendi cihazının yazdığı belge gelince de yeni kartlar alınır', () {
      final s = guest();
      s.applyProjectsAccess('edit');
      s.applyProjectsSnapshot(doc([card('a', 'A', sortKey: 0)]));
      s.applyProjectsSnapshot(doc([card('a', 'A', sortKey: 0), card('b', 'B', sortKey: 1)], by: 'bu-cihaz'));
      expect(s.projects.live.length, 2);
    });

    test('yetki verilince eski yerel kopya yöneticinin askılığına karışmaz', () {
      final s = guest();
      s.projects.cards = parseCards(json([card('z', 'Eski yerel')]));
      s.applyProjectsAccess('edit');
      s.applyProjectsSnapshot(doc([card('a', 'A')]));
      expect(s.projects.live.map((c) => c.name), ['A']);
    });

    test('yeni kart en üste gelir, sürükleyince sıra kartlara yazılır', () {
      final s = RackStore();
      final b = s.addBoard('Reels', ['Instagram']);
      final c1 = b.addCard('Bir', b.template);
      final c2 = b.addCard('İki', b.template);
      expect(b.active.map((c) => c.name), ['İki', 'Bir']);
      expect(c2.sortKey < c1.sortKey, isTrue);
      b.reorderActive(0, 2); // İki'yi alta sürükle
      expect(b.active.map((c) => c.name), ['Bir', 'İki']);
      expect(c1.sortKey < c2.sortKey, isTrue);
      final c3 = b.addCard('Üç', b.template);
      expect(c3.sortKey < c1.sortKey, isTrue);
      expect(b.active.map((c) => c.name), ['Üç', 'Bir', 'İki']);
    });

    test('yeni kart diğer telefonla birleşince de en üstte kalır', () {
      final s = RackStore();
      final b = s.addBoard('Reels', ['Instagram']);
      b.addCard('Eski', b.template);
      final yeni = b.addCard('Yeni', b.template);
      // bulutta eski sıra bilgisiyle (artı anahtarlı) kartlar var
      final remote = parseCards(json([card('a', 'A', sortKey: 0), card('b', 'B', sortKey: 1)]));
      final merged = mergeCards(b.cards, remote);
      expect(merged.first.id, yeni.id);
      expect(merged.map((c) => c.name), ['Yeni', 'Eski', 'A', 'B']);
    });

    test('ortak askılıkta kalıcı silme geçmişten de düşer', () {
      final s = RackStore()
        ..uid = 'p-me'
        ..profile = const Member(id: 'p-me', name: 'Emirhan', color: Color(0xFF2E7DE0));
      final b = s.addBoard('Reels', ['Instagram'])
        ..shareCode = 'K7P2QX9M'
        ..role = ShareRole.owner;
      final c = b.addCard('Video', b.template);
      b.deleteCard(c);
      final del = s.activities.firstWhere((a) => a.action == 'delete');
      expect(s.restorable(del), isNotNull);
      expect(b.purgeCard(c), isTrue);
      expect(b.cards, contains(c)); // veride kalır (purged)
      expect(b.live, isEmpty);
      expect(s.restorable(del), isNull);
    });
  });
}
