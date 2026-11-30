/// Файл, уже завантажений у хмарне сховище.
class StoredFile {
  const StoredFile({
    required this.url,
    required this.storagePath,
    required this.fileName,
    required this.sizeBytes,
    required this.contentType,
  });

  /// Публічне (з токеном) посилання для показу в застосунку.
  final String url;

  /// Повний шлях у bucket, напр. `users/uid/purchases/p1/1700_receipt.jpg`.
  final String storagePath;

  /// Оригінальна назва файлу, як її обрав користувач.
  final String fileName;
  final int sizeBytes;
  final String contentType;

  bool get isImage => contentType.startsWith('image/');
  bool get isVideo => contentType.startsWith('video/');
}
