import '../models/models.dart';

/// İki telefonun kart listelerini birleştirir — hiçbir değişiklik kaybolmaz.
///
/// Eski yöntem "son yazan kazanır"dı: bir telefon eski listesini gönderince
/// diğerinin yeni eklediği kartlar siliniyordu. Şimdi:
/// - Bir tarafta olup diğerinde olmayan kart KORUNUR (yeni eklenmiştir).
/// - İkisinde de olan kartta, kartın kendisi (ad, not, kişi, tamamlandı,
///   silindi) için `updatedAt`'i yeni olan kazanır.
/// - Maddeler (tikler) tek tek karşılaştırılır: her madde için `updatedAt`'i
///   yeni olan kazanır. Böylece iki kişi aynı kartın farklı maddelerini
///   tiklerse ikisi de kalır.
/// - Sıra, `sortAt`'i yeni olan taraftan alınır (son sürükleyen kazanır).
/// - Eşitlikte bulut (remote) kazanır.
///
/// `local` listesindeki nesneler yerinde güncellenir (açık ekranlar aynı kartı
/// tutmaya devam eder); sonuç sıraya dizilmiş yeni bir listedir.
List<CompanyCard> mergeCards(List<CompanyCard> local, List<CompanyCard> remote) {
  final byId = <String, CompanyCard>{for (final c in local) c.id: c};
  final seen = <String>{};
  for (final r in remote) {
    final l = byId[r.id];
    if (l == null) {
      byId[r.id] = r;
    } else {
      _mergeInto(l, r);
    }
    seen.add(r.id);
  }
  final out = byId.values.toList()..sort(_byOrder);
  return out;
}

int _byOrder(CompanyCard a, CompanyCard b) {
  final k = a.sortKey.compareTo(b.sortKey);
  if (k != 0) return k;
  final t = a.createdAt.compareTo(b.createdAt);
  return t != 0 ? t : a.id.compareTo(b.id);
}

bool _newer(DateTime? a, DateTime? b) {
  // a yerel, b bulut: yerel ancak kesin daha yeniyse kazanır
  final x = a ?? DateTime.fromMillisecondsSinceEpoch(0);
  final y = b ?? DateTime.fromMillisecondsSinceEpoch(0);
  return x.isAfter(y);
}

/// `r`'deki (bulut) bilgiyi `l`'ye (yerel) işle.
void _mergeInto(CompanyCard l, CompanyCard r) {
  final localWins = _newer(l.updatedAt, r.updatedAt);
  final base = localWins ? l : r;
  final other = localWins ? r : l;

  // --- kartın kendisi ---
  if (!localWins) {
    l
      ..name = r.name
      ..notes = r.notes
      ..assignedTo = r.assignedTo
      ..completed = r.completed
      ..completedAt = r.completedAt
      ..deleted = r.deleted
      ..deletedAt = r.deletedAt
      ..checkedAt = r.checkedAt
      ..purged = r.purged
      ..updatedAt = r.updatedAt;
  }
  // kalıcı silme geri gelmez
  if (l.purged || r.purged) {
    l.purged = true;
    l.deleted = true;
  }

  // --- sıra ---
  if (!_newer(l.sortAt, r.sortAt)) {
    l.sortKey = r.sortKey;
    l.sortAt = r.sortAt;
  }

  // --- maddeler: tek tek (yerel ile bulut aynı maddeyse yenisi, eşitse bulut) ---
  final lItems = {for (final i in l.items) i.type: i};
  final rItems = {for (final i in r.items) i.type: i};
  final order = <String>[
    ...base.items.map((i) => i.type),
    ...other.items.map((i) => i.type).where((t) => !base.items.any((i) => i.type == t)),
  ];
  final merged = <ProjectItem>[];
  for (final type in order) {
    final li = lItems[type], ri = rItems[type];
    if (li != null && ri != null) {
      merged.add(_newer(_itemTime(li), _itemTime(ri)) ? li : ri);
    } else if (li != null) {
      // sadece yerelde: kart bulutta düzenlenip madde kaldırıldıysa geri gelmez,
      // kaldırıldıktan sonra tiklendiyse kalır
      if (localWins || _newer(_itemTime(li), r.updatedAt)) merged.add(li);
    } else if (ri != null) {
      if (!localWins || _newer(_itemTime(ri), l.updatedAt)) merged.add(ri);
    }
  }
  l.items = merged;
}

DateTime? _itemTime(ProjectItem i) => i.updatedAt ?? i.doneAt;
