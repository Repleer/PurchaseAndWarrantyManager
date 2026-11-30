import '../../purchases/domain/purchase.dart';

/// Категорія товару з довідника `categories/{id}`.
class ProductCategory {
  const ProductCategory({
    required this.id,
    required this.name,
    required this.iconName,
  });

  /// Збігається з [PurchaseCategory.name], щоб покупки посилалися на довідник.
  final String id;
  final String name;
  final String iconName;

  /// Базовий довідник, що зберігається локально (ЛР2: «базовий довідник
  /// зберігається локально»), — використовується, поки хмарний не завантажено.
  static List<ProductCategory> get defaults => [
    for (final PurchaseCategory category in PurchaseCategory.values)
      ProductCategory(
        id: category.name,
        name: category.label,
        iconName: _icons[category] ?? 'category',
      ),
  ];

  static const Map<PurchaseCategory, String> _icons = {
    PurchaseCategory.electronics: 'devices',
    PurchaseCategory.appliances: 'kitchen',
    PurchaseCategory.computers: 'computer',
    PurchaseCategory.phones: 'smartphone',
    PurchaseCategory.furniture: 'chair',
    PurchaseCategory.other: 'category',
  };
}
