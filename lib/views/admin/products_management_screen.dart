import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../core/utils/web_image_picker.dart';
import '../../data/models/product_model.dart';
import '../../data/repositories/salon_repository.dart';
import '../../view_models/admin_viewmodel.dart';
import '../shared/local_asset_image.dart';
import '../shared/public_layout.dart';

/// Quản lý sản phẩm — Figma chưa có frame riêng nên dùng cùng bố cục với
/// `Quản lý bảng giá` (bảng trên desktop, thẻ trên mobile).
class ProductsManagementScreen extends StatelessWidget {
  const ProductsManagementScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (context) =>
            AdminViewModel(context.read<SalonRepository>())..load(),
        child: const _ProductsManagementBody(),
      );
}

class _ProductsManagementBody extends StatelessWidget {
  const _ProductsManagementBody();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PublicLayout(
      admin: true,
      currentRoute: '/admin/products',
      showFooter: false,
      child: Consumer<AdminViewModel>(builder: (context, model, _) {
        if (model.isLoading && model.products.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (model.error != null && model.products.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(strings.t('errorGeneric')),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: model.load,
                    child: Text(strings.t('retry')),
                  ),
                ],
              ),
            ),
          );
        }
        final wide = MediaQuery.sizeOf(context).width > 760;
        return ListView(children: [
          SiteContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.t('productsEyebrow'),
                  style: const TextStyle(
                    color: AppColors.brand,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    letterSpacing: 1.3,
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(builder: (context, constraints) {
                  final compact = constraints.maxWidth < 560;
                  final heading = SectionHeading(
                    title: strings.t('adminProductsTitle'),
                    body: strings.t('adminProductsBody'),
                  );
                  final addButton = FilledButton.icon(
                    onPressed: () => _edit(context, model),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(strings.t('addProduct')),
                  );
                  return compact
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            heading,
                            const SizedBox(height: 12),
                            addButton,
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: heading),
                            const SizedBox(width: 12),
                            addButton,
                          ],
                        );
                }),
                const SizedBox(height: 24),
                if (model.products.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: AppColors.soft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Text(
                      strings.t('noProductsAdmin'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  )
                else if (wide)
                  _DesktopProductTable(
                    model: model,
                    onEdit: (product) => _edit(context, model, product),
                    onDelete: (product) => _delete(context, model, product),
                  )
                else
                  ...model.products.map((product) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _MobileProductCard(
                          product: product,
                          onEdit: () => _edit(context, model, product),
                          onDelete: () => _delete(context, model, product),
                          onToggle: () => model.toggleProduct(product),
                        ),
                      )),
              ],
            ),
          ),
        ]);
      }),
    );
  }

  Future<void> _edit(BuildContext context, AdminViewModel model,
      [ProductModel? product]) async {
    final strings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final key = GlobalKey<FormState>();
    var name = product?.name ?? '';
    var description = product?.description ?? '';
    var category = product?.category ?? 'Chăm sóc tóc';
    var price = product?.price.toString() ?? '';
    final categories = <String>{
      'Tạo kiểu',
      'Chăm sóc tóc',
      'Chăm sóc râu',
      'Phụ kiện',
      category,
    }.toList();
    var imageUrl = product?.imageUrl ?? '';
    String? imageError;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title:
              Text(strings.t(product == null ? 'addProduct' : 'editProduct')),
          content: SizedBox(
            width: 520,
            child: Form(
              key: key,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextFormField(
                    initialValue: name,
                    decoration:
                        InputDecoration(labelText: strings.t('productName')),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? strings.t('invalidProductName')
                        : null,
                    onChanged: (value) => name = value,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: description,
                    decoration:
                        InputDecoration(labelText: strings.t('description')),
                    maxLines: 2,
                    onChanged: (value) => description = value,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: InputDecoration(
                        labelText: strings.t('productCategory')),
                    items: categories
                        .map((value) =>
                            DropdownMenuItem(value: value, child: Text(value)))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) category = value;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: price,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: strings.t('price')),
                    validator: (value) {
                      final parsed = int.tryParse(value ?? '');
                      return parsed != null && parsed > 0
                          ? null
                          : strings.t('invalidPrice');
                    },
                    onChanged: (value) => price = value,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            setDialogState(() => imageError = null);
                            final picked = await pickImageAsDataUrl();
                            if (picked != null) {
                              setDialogState(() => imageUrl = picked);
                            }
                          } catch (e) {
                            setDialogState(() => imageError =
                                e.toString().replaceFirst('Exception: ', ''));
                          }
                        },
                        icon: const Icon(Icons.upload_file_rounded, size: 18),
                        label: Text(imageUrl.isEmpty ? 'Chọn ảnh' : 'Đổi ảnh'),
                      ),
                      if (imageUrl.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => setDialogState(() => imageUrl = ''),
                          child: const Text('Xoá ảnh',
                              style: TextStyle(color: AppColors.error)),
                        ),
                      ],
                    ],
                  ),
                  if (imageError != null) ...[
                    const SizedBox(height: 6),
                    Text(imageError!,
                        style: const TextStyle(
                            color: AppColors.error, fontSize: 12)),
                  ],
                  if (imageUrl.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    LocalAssetImage(
                      imagePath: imageUrl,
                      height: 120,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ],
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(strings.t('cancel'))),
            FilledButton(
              onPressed: () {
                if (!key.currentState!.validate()) return;
                Navigator.pop(dialogContext, true);
              },
              child: Text(strings.t('apply')),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    final updated = ProductModel(
      id: product?.id ?? 'sp-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      description: description.trim(),
      category: category,
      price: int.parse(price),
      imageUrl: imageUrl,
      isActive: product?.isActive ?? true,
    );
    final ok = await model.saveProduct(updated);
    messenger.showSnackBar(SnackBar(
      content: Text(strings.t(ok ? 'savedProduct' : 'errorGeneric')),
    ));
  }

  Future<void> _delete(
      BuildContext context, AdminViewModel model, ProductModel product) async {
    final strings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.t('deleteProductTitle')),
        content: Text('${product.name}\n\n${strings.t('deleteProductBody')}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(strings.t('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(strings.t('delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await model.removeProduct(product);
    messenger.showSnackBar(SnackBar(
      content: Text(strings.t(ok ? 'deletedProduct' : 'errorGeneric')),
    ));
  }
}

class _DesktopProductTable extends StatelessWidget {
  const _DesktopProductTable(
      {required this.model, required this.onEdit, required this.onDelete});
  final AdminViewModel model;
  final ValueChanged<ProductModel> onEdit;
  final ValueChanged<ProductModel> onDelete;
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Container(
      decoration: BoxDecoration(
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(children: [
            Expanded(
                flex: 4,
                child: Text(strings.t('productName'),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            Expanded(
                flex: 2,
                child: Text(strings.t('productCategory'),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            Expanded(
                child: Text(strings.t('price'),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            Expanded(
                flex: 2,
                child: Text(strings.t('visible'),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            const SizedBox(width: 96),
          ]),
        ),
        const Divider(height: 1),
        ...model.products.map((product) => Column(children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(children: [
                  Expanded(
                    flex: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        if (product.description.isNotEmpty)
                          Text(
                            product.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: AppColors.muted, fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                  Expanded(flex: 2, child: Text(product.category)),
                  Expanded(child: MoneyText(product.price)),
                  Expanded(
                      flex: 2,
                      child: Switch(
                          value: product.isActive,
                          onChanged: (_) => model.toggleProduct(product))),
                  IconButton(
                      tooltip: strings.t('edit'),
                      onPressed: () => onEdit(product),
                      icon: const Icon(Icons.edit_outlined)),
                  IconButton(
                      tooltip: strings.t('delete'),
                      onPressed: () => onDelete(product),
                      icon: const Icon(Icons.delete_outline)),
                ]),
              ),
              const Divider(height: 1),
            ])),
      ]),
    );
  }
}

class _MobileProductCard extends StatelessWidget {
  const _MobileProductCard(
      {required this.product,
      required this.onEdit,
      required this.onDelete,
      required this.onToggle});
  final ProductModel product;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggle;
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(product.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text(product.category, style: const TextStyle(color: AppColors.muted)),
        if (product.description.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(product.description,
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
        ],
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: MoneyText(product.price, emphasized: true)),
          Text(strings.t('visible')),
          Switch(value: product.isActive, onChanged: (_) => onToggle()),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(strings.t('edit'))),
          TextButton.icon(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, size: 18),
              label: Text(strings.t('delete'))),
        ]),
      ]),
    );
  }
}
