import 'package:flutter/material.dart';

/// Çizilebilecek proje türleri (sabit liste).
const List<String> kProjectTypes = [
  'Mimari Proje',
  'Elektrik Projesi',
  'Yangın Algılama Projesi',
  'Yangın Söndürme Tesisatı Projesi',
  'Havalandırma Projesi',
  'Yangın Kaçış Projesi',
  'Raf Yerleşim Projesi',
  'Paratoner Projesi',
];

/// Kısa adlar — kart üzerinde yer kazanmak için.
const Map<String, String> kShortNames = {
  'Mimari Proje': 'Mimari',
  'Elektrik Projesi': 'Elektrik',
  'Yangın Algılama Projesi': 'Yangın Algılama',
  'Yangın Söndürme Tesisatı Projesi': 'Yangın Söndürme',
  'Havalandırma Projesi': 'Havalandırma',
  'Yangın Kaçış Projesi': 'Yangın Kaçış',
  'Raf Yerleşim Projesi': 'Raf Yerleşim',
  'Paratoner Projesi': 'Paratoner',
};

/// Ekipteki kişi. Her kişinin kendi rengi var; tik ve kart rengi buradan gelir.
class Member {
  final String id;
  final String name;
  final Color color;
  final String emoji; // profil simgesi (arkadaşlar için), boş olabilir
  const Member(
      {required this.id, required this.name, required this.color, this.emoji = ''});

  /// Daire içinde gösterilecek: emoji ya da ismin baş harfi.
  String get badge => emoji.isNotEmpty
      ? emoji
      : (name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase());

  Member copyWith({String? name, Color? color, String? emoji}) => Member(
      id: id, name: name ?? this.name, color: color ?? this.color, emoji: emoji ?? this.emoji);

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'color': color.value, 'emoji': emoji};
  factory Member.fromJson(Map<String, dynamic> j) => Member(
      id: j['id'],
      name: j['name'] ?? '',
      color: Color(j['color'] ?? 0xFF8B6A3E),
      emoji: j['emoji'] ?? '');
}

/// Kullanıcı renkleri; yeni eklenen kullanıcı sıradakini alır.
const List<Color> kMemberPalette = [
  Color(0xFF2E7DE0), Color(0xFF2EA35A), Color(0xFFE0652E), Color(0xFF9B4DE0),
  Color(0xFFE02E7D), Color(0xFF14A3A3), Color(0xFFC9A200), Color(0xFF555555),
];

/// Varsayılan ekip: Kullanıcı 1 ve 2. Ekip sekmesinden eklenir / düzenlenir.
const List<Member> kDefaultMembers = [
  Member(id: 'me', name: 'Kullanıcı 1', color: Color(0xFF2E7DE0)),
  Member(id: 'friend', name: 'Kullanıcı 2', color: Color(0xFF2EA35A)),
];

/// Eski sürümlerdeki varsayılan adlar → yeni adlar.
const Map<String, String> kLegacyMemberNames = {
  'Ben': 'Kullanıcı 1',
  'Arkadaşım': 'Kullanıcı 2',
};

/// Bir firmanın altındaki tek bir proje kalemi.
class ProjectItem {
  String type; // yeniden adlandırılabilir
  bool done;
  String? doneBy; // tik atan kişinin id'si
  DateTime? doneAt;

  /// Tik / tik kaldırma zamanı — iki telefon aynı maddeyi değiştirirse
  /// yenisi kazanır (bkz. merge.dart). Eski kayıtlarda yok (= en eski).
  DateTime? updatedAt;

  ProjectItem(
      {required this.type, this.done = false, this.doneBy, this.doneAt, this.updatedAt});

  /// Bu madde değişti: zamanını güncelle.
  void touch([DateTime? now]) => updatedAt = now ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'type': type,
        'done': done,
        'doneBy': doneBy,
        'doneAt': doneAt?.toIso8601String(),
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      };
  factory ProjectItem.fromJson(Map<String, dynamic> j) => ProjectItem(
        type: j['type'],
        done: j['done'] ?? false,
        doneBy: j['doneBy'],
        doneAt: j['doneAt'] != null ? DateTime.parse(j['doneAt']) : null,
        updatedAt: j['updatedAt'] != null ? DateTime.tryParse('${j['updatedAt']}') : null,
      );
}

/// İpe asılı bir kart = bir firma.
class CompanyCard {
  final String id;
  String name;
  List<ProjectItem> items;
  String notes;
  String? assignedTo; // kartın tamamını kime verdiğin (kart rengi)
  bool completed;
  DateTime createdAt;
  DateTime? completedAt;

  /// Geri alınabilir silme: silinen kart gizlenir, Geçmiş'ten geri yüklenir.
  bool deleted;
  DateTime? deletedAt;

  /// Rutin askılığında son tik zamanı. Tik "bugün" sayılır, gece 02:00'de
  /// kendiliğinden düşer (veri silinmez, sadece gün değişir).
  DateTime? checkedAt;

  /// Geçmişten de kaldırıldı (kalıcı silme). Veride kalır ki diğer telefonlar
  /// onu yeniden "ekleme" sanmasın; hiçbir yerde gösterilmez.
  bool purged;

  /// Kartın kendisi (ad, not, kişi, tamamlandı, silindi) en son ne zaman
  /// değişti. İki telefon aynı kartı değiştirirse yenisi kazanır.
  DateTime updatedAt;

  /// İpteki sıra (küçük önce) ve sıranın en son ne zaman değiştiği.
  double sortKey;
  DateTime? sortAt;

  CompanyCard({
    required this.id,
    required this.name,
    required this.items,
    this.notes = '',
    this.assignedTo,
    this.completed = false,
    DateTime? createdAt,
    this.completedAt,
    this.deleted = false,
    this.deletedAt,
    this.checkedAt,
    this.purged = false,
    DateTime? updatedAt,
    double? sortKey,
    this.sortAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? createdAt ?? DateTime.now(),
        sortKey = sortKey ?? (createdAt ?? DateTime.now()).millisecondsSinceEpoch.toDouble();

  List<ProjectItem> get remaining => items.where((i) => !i.done).toList();
  bool get allDone => items.isNotEmpty && items.every((i) => i.done);

  /// Kart değişti: zamanını güncelle.
  void touch([DateTime? now]) => updatedAt = now ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'items': items.map((e) => e.toJson()).toList(),
        'notes': notes,
        'assignedTo': assignedTo,
        'completed': completed,
        'createdAt': createdAt.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        if (deleted) 'deleted': true,
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
        if (checkedAt != null) 'checkedAt': checkedAt!.toIso8601String(),
        if (purged) 'purged': true,
        'updatedAt': updatedAt.toIso8601String(),
        'sortKey': sortKey,
        if (sortAt != null) 'sortAt': sortAt!.toIso8601String(),
      };
  factory CompanyCard.fromJson(Map<String, dynamic> j) {
    final created = DateTime.parse(j['createdAt']);
    return CompanyCard(
      id: j['id'],
      name: j['name'],
      items: (j['items'] as List)
          .map((e) => ProjectItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      notes: j['notes'] ?? '',
      assignedTo: j['assignedTo'],
      completed: j['completed'] ?? false,
      createdAt: created,
      completedAt: j['completedAt'] != null ? DateTime.parse(j['completedAt']) : null,
      deleted: j['deleted'] ?? false,
      deletedAt: j['deletedAt'] != null ? DateTime.parse(j['deletedAt']) : null,
      checkedAt: j['checkedAt'] != null ? DateTime.tryParse(j['checkedAt']) : null,
      purged: j['purged'] ?? false,
      // eski kayıt: değişim zamanı bilinmiyor → en eski sayılır (bulut kazanır)
      updatedAt: j['updatedAt'] != null
          ? DateTime.tryParse('${j['updatedAt']}')
          : DateTime.fromMillisecondsSinceEpoch(0),
      sortKey: (j['sortKey'] as num?)?.toDouble(),
      sortAt: j['sortAt'] != null ? DateTime.tryParse('${j['sortAt']}') : null,
    );
  }
}

/// Kart listesini oku. Eski kayıtlarda sıra bilgisi yoktur: listedeki yer
/// sıra sayılır (sürükleyerek verilen sıra korunur).
List<CompanyCard> parseCards(dynamic raw) {
  final list = raw is List ? raw : const [];
  final out = <CompanyCard>[];
  for (var i = 0; i < list.length; i++) {
    final j = Map<String, dynamic>.from(list[i] as Map);
    final c = CompanyCard.fromJson(j);
    if (j['sortKey'] == null) c.sortKey = i.toDouble();
    out.add(c);
  }
  return out;
}

/// Ortak askılıklarda yapılan bir işlem (Geçmiş sekmesi için).
class Activity {
  final String id;
  final DateTime at;
  final String by; // profil kimliği
  final String byName;
  final int byColor;
  final String byEmoji;
  final String boardId;
  final String boardName;
  final String action; // tick, untick, complete, reopen, add, edit, delete, restore
  final String cardId;
  final String card;
  final String item;

  const Activity({
    required this.id,
    required this.at,
    required this.by,
    required this.byName,
    required this.byColor,
    this.byEmoji = '',
    required this.boardId,
    required this.boardName,
    required this.action,
    required this.cardId,
    required this.card,
    this.item = '',
  });

  /// "Örnek Tekstil · Elektrik tiklendi"
  String get text {
    final c = card.length > 60 ? '${card.substring(0, 60)}…' : card;
    switch (action) {
      case 'tick':
        return '$c · $item tiklendi';
      case 'untick':
        return '$c · $item tiki kaldırıldı';
      case 'complete':
        return '$c tamamlandı 🎉';
      case 'reopen':
        return '$c ipe geri asıldı';
      case 'add':
        return '$c eklendi';
      case 'edit':
        return '$c düzenlendi';
      case 'delete':
        return '$c silindi';
      case 'restore':
        return '$c geri yüklendi';
      default:
        return '$c · $action';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'at': at.toIso8601String(),
        'by': by,
        'byName': byName,
        'byColor': byColor,
        'byEmoji': byEmoji,
        'boardId': boardId,
        'boardName': boardName,
        'action': action,
        'cardId': cardId,
        'card': card,
        'item': item,
      };

  factory Activity.fromJson(Map<String, dynamic> j) => Activity(
        id: '${j['id'] ?? ''}',
        at: DateTime.tryParse('${j['at']}') ?? DateTime.fromMillisecondsSinceEpoch(0),
        by: '${j['by'] ?? ''}',
        byName: '${j['byName'] ?? ''}',
        byColor: (j['byColor'] as num?)?.toInt() ?? 0xFF8B6A3E,
        byEmoji: '${j['byEmoji'] ?? ''}',
        boardId: '${j['boardId'] ?? ''}',
        boardName: '${j['boardName'] ?? ''}',
        action: '${j['action'] ?? ''}',
        cardId: '${j['cardId'] ?? ''}',
        card: '${j['card'] ?? ''}',
        item: '${j['item'] ?? ''}',
      );
}

/// Yönetim panelindeki bir kullanıcı.
class AppUser {
  final String uid;
  final String name;
  final String emoji;
  final int color;
  final String projectsAccess; // none / view / edit
  final DateTime? lastSeen;

  const AppUser({
    required this.uid,
    required this.name,
    this.emoji = '',
    this.color = 0xFF8B6A3E,
    this.projectsAccess = 'none',
    this.lastSeen,
  });

  Member get asMember => Member(id: uid, name: name, color: Color(color), emoji: emoji);

  factory AppUser.fromDoc(String id, Map<String, dynamic> d) => AppUser(
        uid: id,
        name: '${d['name'] ?? ''}',
        emoji: '${d['emoji'] ?? ''}',
        color: (d['color'] as num?)?.toInt() ?? 0xFF8B6A3E,
        projectsAccess: '${d['projectsAccess'] ?? 'none'}',
        lastSeen: _ts(d['lastSeen']),
      );
}

/// Bir kullanıcının paylaşılan askılığa katılma isteği (yönetici onaylar).
class JoinRequest {
  final String id; // <paylaşımKodu>_<uid>
  final String shareId;
  final String uid;
  final String name;
  final String emoji;
  final int color;
  final String boardName;
  final String ownerName;
  final String ownerUid;
  final String status; // pending / approved / rejected
  final DateTime? createdAt;

  const JoinRequest({
    required this.id,
    required this.shareId,
    required this.uid,
    required this.name,
    this.emoji = '',
    this.color = 0xFF8B6A3E,
    required this.boardName,
    required this.ownerName,
    this.ownerUid = '',
    required this.status,
    this.createdAt,
  });

  Member get requester => Member(id: uid, name: name, color: Color(color), emoji: emoji);

  factory JoinRequest.fromDoc(String id, Map<String, dynamic> d) => JoinRequest(
        id: id,
        shareId: '${d['shareId'] ?? ''}',
        uid: '${d['uid'] ?? ''}',
        name: '${d['name'] ?? ''}',
        emoji: '${d['emoji'] ?? ''}',
        color: (d['color'] as num?)?.toInt() ?? 0xFF8B6A3E,
        boardName: '${d['boardName'] ?? ''}',
        ownerName: '${d['ownerName'] ?? ''}',
        ownerUid: '${d['ownerUid'] ?? ''}',
        status: '${d['status'] ?? 'pending'}',
        createdAt: _ts(d['createdAt']),
      );
}

/// Firestore Timestamp / ISO metin → DateTime (bağımlılıksız).
DateTime? _ts(dynamic v) {
  if (v == null) return null;
  if (v is String) return DateTime.tryParse(v);
  try {
    // cloud_firestore Timestamp
    return (v as dynamic).toDate() as DateTime;
  } catch (_) {
    return null;
  }
}
