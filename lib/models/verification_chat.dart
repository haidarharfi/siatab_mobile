import 'dart:convert';

/// Percakapan verifikasi (`verify_note`) — port dari
/// `siatab-frontend/src/modules/verificationChat.js` supaya format yang
/// disimpan mobile identik dengan website (id pesan, urutan, separator).
///
/// Server menimpa `verify_note` utuh di setiap update dan menolak perubahan
/// pada pesan milik role lain, jadi pesan lama harus dikirim balik apa adanya
/// (id, timestamp, teks, lampiran) dan dalam urutan yang sama.
const verificationChatEndText = 'Percakapan Berakhir';

class ChatAttachment {
  const ChatAttachment({
    required this.url,
    this.name = 'Gambar percakapan',
    this.mimeType = 'image/*',
    this.size = 0,
  });

  final String url;
  final String name;
  final String mimeType;
  final int size;

  static ChatAttachment? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final url = '${raw['url'] ?? ''}'.trim();
    if (url.isEmpty) return null;
    final name = '${raw['name'] ?? raw['filename'] ?? 'Gambar percakapan'}'
        .trim();
    final mime = '${raw['mimeType'] ?? raw['mime_type'] ?? 'image/*'}'.trim();
    final size = raw['size'];
    return ChatAttachment(
      url: url,
      name: name,
      mimeType: mime,
      size: size is num ? size.toInt() : int.tryParse('$size') ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'url': url,
    'name': name,
    'mimeType': mimeType,
    'size': size,
  };
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.kind,
    required this.timestamp,
    required this.text,
    this.attachments = const [],
  });

  final String id;

  /// `verifikator` | `operator` | `system`.
  final String role;

  /// `message` | `separator`.
  final String kind;
  final String timestamp;
  final String text;
  final List<ChatAttachment> attachments;

  bool get isSeparator => kind == 'separator';

  String get label => switch (role) {
    'operator' => 'Operator',
    'system' => '',
    _ => 'Verifikator',
  };

  ChatMessage copyWith({String? text}) => ChatMessage(
    id: id,
    role: role,
    kind: kind,
    timestamp: timestamp,
    text: text ?? this.text,
    attachments: attachments,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'role': role,
    'kind': kind,
    'timestamp': timestamp,
    'text': text,
    'attachments': [for (final a in attachments) a.toJson()],
  };
}

/// Hash string ala JS (`hash = ((hash << 5) - hash) + charCode; hash |= 0`).
int _jsHash(String raw) {
  var hash = 0;
  for (final unit in raw.codeUnits) {
    hash = (((hash << 5).toSigned(32) - hash) + unit).toSigned(32);
  }
  return hash.abs();
}

String _createMessageId({
  required String? id,
  required String role,
  required String kind,
  required String timestamp,
  required String text,
  required List<ChatAttachment> attachments,
  required int index,
}) {
  final existing = (id ?? '').trim();
  if (existing.isNotEmpty) return existing;
  final parts = [
    role.toLowerCase(),
    kind.toLowerCase(),
    timestamp.trim(),
    text.trim(),
    for (final a in attachments) a.url.trim(),
    '$index',
  ];
  return 'msg_${_jsHash(parts.join('|'))}_$index';
}

String _str(Object? value) => value == null ? '' : '$value';

ChatMessage normalizeChatMessage(
  Map<String, dynamic> raw, {
  String fallbackTimestamp = '-',
  int index = 0,
}) {
  final roleRaw = _str(raw['role']);
  final role = (roleRaw.isEmpty ? 'verifikator' : roleRaw).toLowerCase();
  final rawAttachments = raw['attachments'] is List
      ? raw['attachments'] as List
      : raw['attachment'] != null
      ? [raw['attachment']]
      : const [];
  final attachments = [
    for (final item in rawAttachments) ?ChatAttachment.fromJson(item),
  ];
  final kindRaw = _str(raw['kind']);
  final kind =
      (kindRaw.isEmpty ? (role == 'system' ? 'separator' : 'message') : kindRaw)
          .toLowerCase();
  final text = _str(raw['text']).trim();
  final tsRaw = _str(raw['timestamp']);
  final ts = (tsRaw.isEmpty ? fallbackTimestamp : tsRaw).trim();

  return ChatMessage(
    id: _createMessageId(
      id: _str(raw['id']),
      role: role,
      kind: kind,
      timestamp: tsRaw,
      text: text,
      attachments: attachments,
      index: index,
    ),
    role: role,
    kind: kind,
    timestamp: ts.isEmpty ? '-' : ts,
    text: text,
    attachments: attachments,
  );
}

bool _keep(ChatMessage m) =>
    m.isSeparator || m.text.isNotEmpty || m.attachments.isNotEmpty;

/// Tanggal pesan, format `dd/MM/yyyy` (sama dengan Intl id-ID di website).
String formatChatDate([DateTime? value]) {
  final d = value ?? DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

List<ChatMessage> parseVerificationChat(
  String? note, {
  String fallbackTimestamp = '-',
}) {
  final rawNote = (note ?? '').trim();
  if (rawNote.isEmpty) return const [];

  try {
    final parsed = jsonDecode(rawNote);
    if (parsed is List) {
      final out = <ChatMessage>[];
      for (var i = 0; i < parsed.length; i++) {
        final item = parsed[i];
        final message = normalizeChatMessage(
          item is Map ? Map<String, dynamic>.from(item) : const {},
          fallbackTimestamp: fallbackTimestamp,
          index: i,
        );
        if (_keep(message)) out.add(message);
      }
      return out;
    }
  } catch (_) {
    // Format lama berbasis teks biasa.
  }

  final blocks = rawNote
      .split(RegExp(r'\n\s*\n'))
      .map((b) => b.trim())
      .where((b) => b.isNotEmpty)
      .toList();
  final normalized = blocks.isEmpty ? [rawNote] : blocks;
  final bracket = RegExp(
    r'^\[(verifikator|operator)(?:\|([^\]]+))?\]\s*([\s\S]*)$',
    caseSensitive: false,
  );
  final prefixed = RegExp(
    r'^(verifikator|operator)\s*:\s*([\s\S]+)$',
    caseSensitive: false,
  );

  return [
    for (var i = 0; i < normalized.length; i++)
      () {
        final block = normalized[i];
        final b = bracket.firstMatch(block);
        if (b != null) {
          return normalizeChatMessage(
            {
              'role': b.group(1)!.toLowerCase(),
              'timestamp': (b.group(2) ?? fallbackTimestamp).trim(),
              'text': b.group(3)!.trim(),
            },
            fallbackTimestamp: fallbackTimestamp,
            index: i,
          );
        }
        final p = prefixed.firstMatch(block);
        if (p != null) {
          return normalizeChatMessage(
            {
              'role': p.group(1)!.toLowerCase(),
              'timestamp': fallbackTimestamp,
              'text': p.group(2)!.trim(),
            },
            fallbackTimestamp: fallbackTimestamp,
            index: i,
          );
        }
        return normalizeChatMessage(
          {
            'role': i.isEven ? 'verifikator' : 'operator',
            'timestamp': fallbackTimestamp,
            'text': block,
          },
          fallbackTimestamp: fallbackTimestamp,
          index: i,
        );
      }(),
  ];
}

/// Pesan baru (belum punya id) dari verifikator.
Map<String, dynamic> newVerifierMessage(
  String text, {
  List<ChatAttachment> attachments = const [],
  DateTime? now,
}) => {
  'role': 'verifikator',
  'text': text,
  'timestamp': formatChatDate(now),
  'attachments': [for (final a in attachments) a.toJson()],
};

/// [messages] berisi [ChatMessage] atau map pesan baru.
String serializeVerificationChat(List<Object> messages) {
  final out = <Map<String, dynamic>>[];
  for (var i = 0; i < messages.length; i++) {
    final item = messages[i];
    final raw = item is ChatMessage
        ? item.toJson()
        : Map<String, dynamic>.from(item as Map);
    final message = normalizeChatMessage(raw, index: i);
    if (_keep(message)) out.add(message.toJson());
  }
  return jsonEncode(out);
}

bool isVerificationChatClosed(List<ChatMessage> messages) {
  if (messages.isEmpty) return false;
  final last = messages.last;
  return last.isSeparator && last.text == verificationChatEndText;
}

/// Menambah separator "Percakapan Berakhir" (dipakai saat disetujui).
List<Object> closeVerificationChat(
  List<ChatMessage> messages, {
  DateTime? now,
}) {
  if (messages.isEmpty || isVerificationChatClosed(messages)) {
    return List<Object>.of(messages);
  }
  return [
    ...messages,
    {
      'role': 'system',
      'kind': 'separator',
      'timestamp': formatChatDate(now),
      'text': verificationChatEndText,
    },
  ];
}

bool canManageChatMessage(
  ChatMessage message, {
  required String actorRole,
  required bool isSuperadmin,
}) {
  if (message.isSeparator) return false;
  if (isSuperadmin) return true;
  return message.role == actorRole.toLowerCase();
}
