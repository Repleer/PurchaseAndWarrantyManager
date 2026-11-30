import 'dart:typed_data';

/// Тип файлів, які дозволено обрати в конкретному місці UI.
enum PickKind {
  /// Чек або гарантійний талон: JPG, PNG, PDF (ФВ-4).
  document(['jpg', 'jpeg', 'png', 'pdf'], 10 * 1024 * 1024),

  /// Фото профілю: JPG, PNG (ФВ-2).
  image(['jpg', 'jpeg', 'png'], 5 * 1024 * 1024),

  /// Фото / відео дефекту: JPG, PNG, MP4, MOV (ФВ-6).
  media(['jpg', 'jpeg', 'png', 'mp4', 'mov'], 50 * 1024 * 1024);

  const PickKind(this.extensions, this.maxBytes);

  final List<String> extensions;
  final int maxBytes;
}

/// Файл, обраний користувачем, разом із байтами для завантаження.
class PickedFile {
  const PickedFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  int get sizeBytes => bytes.length;

  String get extension {
    final int dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }

  /// MIME-тип для метаданих Storage і перевірки в Storage Rules.
  String get contentType => contentTypeFor(extension);

  bool get isVideo => contentType.startsWith('video/');
}

/// MIME-тип за розширенням файлу.
String contentTypeFor(String extension) => switch (extension.toLowerCase()) {
  'jpg' || 'jpeg' => 'image/jpeg',
  'png' => 'image/png',
  'pdf' => 'application/pdf',
  'mp4' => 'video/mp4',
  'mov' => 'video/quicktime',
  _ => 'application/octet-stream',
};
