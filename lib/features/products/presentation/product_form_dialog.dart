import 'dart:io';

import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/services/file_storage_service.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/utils/validators.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:catat_laris/features/products/presentation/product_providers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Membuka modal form Tambah / Edit Produk lengkap (foto lokal, harga modal opsional,
/// pelacakan stok opsional, varian produk, dan grup modifier).
Future<bool> showProductFormDialog(
  BuildContext context,
  WidgetRef ref, {
  ProductDetails? existing,
  required List<CategoryRecord> categories,
  required List<ModifierGroupWithItems> modifierGroups,
}) async {
  final isEditing = existing?.product != null;
  final result = await AppModal.show<bool>(
    context,
    title: isEditing ? 'Edit Produk' : 'Tambah Produk Baru',
    subtitle:
        'Harga modal bersifat opsional — produk tetap bisa dijual meski harga modal dikosongkan.',
    maxWidth: 680,
    body: _ProductFormBody(
      existing: existing,
      categories: categories,
      modifierGroups: modifierGroups,
    ),
  );
  return result ?? false;
}

class _EditableVariantRow {
  _EditableVariantRow({
    this.id,
    String name = '',
    int? sellingPrice,
    int? costPrice,
  })  : nameCtrl = TextEditingController(text: name),
        sellingCtrl = TextEditingController(
          text: sellingPrice != null
              ? CurrencyFormatter.formatPlain(sellingPrice)
              : '',
        ),
        costCtrl = TextEditingController(
          text: costPrice != null
              ? CurrencyFormatter.formatPlain(costPrice)
              : '',
        );

  final String? id;
  final TextEditingController nameCtrl;
  final TextEditingController sellingCtrl;
  final TextEditingController costCtrl;

  void dispose() {
    nameCtrl.dispose();
    sellingCtrl.dispose();
    costCtrl.dispose();
  }
}

class _ProductFormBody extends ConsumerStatefulWidget {
  const _ProductFormBody({
    this.existing,
    required this.categories,
    required this.modifierGroups,
  });

  final ProductDetails? existing;
  final List<CategoryRecord> categories;
  final List<ModifierGroupWithItems> modifierGroups;

  @override
  ConsumerState<_ProductFormBody> createState() => _ProductFormBodyState();
}

class _ProductFormBodyState extends ConsumerState<_ProductFormBody> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _sellingCtrl;
  late final TextEditingController _costCtrl;
  late final TextEditingController _initialStockCtrl;
  late final TextEditingController _minStockCtrl;
  late final TextEditingController _unitCtrl;

  String? _selectedCategoryId;
  String? _relativeImagePath;
  String? _resolvedImagePath;
  late bool _isActive;
  late bool _trackStock;
  late Set<String> _selectedModifierIds;
  late List<_EditableVariantRow> _variantRows;
  bool _isSaving = false;

  bool get _isEditing => widget.existing?.product != null;

  @override
  void initState() {
    super.initState();
    final product = widget.existing?.product;
    _nameCtrl = TextEditingController(text: product?.name ?? '');
    _skuCtrl = TextEditingController(text: product?.sku ?? '');
    _descCtrl = TextEditingController(text: product?.description ?? '');
    _sellingCtrl = TextEditingController(
      text: product != null
          ? CurrencyFormatter.formatPlain(product.sellingPrice)
          : '',
    );
    _costCtrl = TextEditingController(
      text: product?.costPrice != null
          ? CurrencyFormatter.formatPlain(product!.costPrice!)
          : '',
    );
    _initialStockCtrl = TextEditingController(
      text: product != null ? product.currentStock.toString() : '0',
    );
    _minStockCtrl = TextEditingController(
      text: product != null ? product.minStock.toString() : '5',
    );
    _unitCtrl = TextEditingController(text: product?.unit ?? 'porsi');

    _selectedCategoryId = product?.categoryId;
    _relativeImagePath = product?.imagePath;
    _isActive = product?.isActive ?? true;
    _trackStock = product?.trackStock ?? false;
    _selectedModifierIds = {...?widget.existing?.modifierGroupIds};
    _variantRows = [
      if (widget.existing != null)
        for (final v in widget.existing!.variants)
          _EditableVariantRow(
            id: v.id,
            name: v.name,
            sellingPrice: v.sellingPrice,
            costPrice: v.costPrice,
          ),
    ];

    if (_relativeImagePath != null) {
      _resolveExistingPhoto(_relativeImagePath!);
    }
  }

  Future<void> _resolveExistingPhoto(String relPath) async {
    final abs =
        await ref.read(fileStorageServiceProvider).resolveRelativePath(relPath);
    if (mounted) {
      setState(() => _resolvedImagePath = abs);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _descCtrl.dispose();
    _sellingCtrl.dispose();
    _costCtrl.dispose();
    _initialStockCtrl.dispose();
    _minStockCtrl.dispose();
    _unitCtrl.dispose();
    for (final row in _variantRows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      File? pickedFile;
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
        final picker = ImagePicker();
        final xfile = await picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1200,
          imageQuality: 85,
        );
        if (xfile != null) pickedFile = File(xfile.path);
      } else {
        final files = await FilePicker.pickFiles(
          type: FileType.image,
          dialogTitle: 'Pilih Foto Produk',
        );
        final path = files.isNotEmpty ? files.first.path : null;
        if (path != null) pickedFile = File(path);
      }

      if (pickedFile == null) return;
      final storage = ref.read(fileStorageServiceProvider);
      final savedRel = await storage.saveImageToLocalPhotos(pickedFile);
      final absPath = await storage.resolveRelativePath(savedRel);
      if (mounted) {
        setState(() {
          _relativeImagePath = savedRel;
          _resolvedImagePath = absPath;
        });
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Gagal memilih foto produk: $e');
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final sellingPrice = CurrencyFormatter.parse(_sellingCtrl.text) ?? 0;
      final costPrice = _costCtrl.text.trim().isEmpty
          ? null
          : CurrencyFormatter.parse(_costCtrl.text);

      final variants = [
        for (final row in _variantRows)
          VariantDraft(
            id: row.id,
            name: row.nameCtrl.text.trim(),
            sellingPrice: CurrencyFormatter.parse(row.sellingCtrl.text) ?? 0,
            costPrice: row.costCtrl.text.trim().isEmpty
                ? null
                : CurrencyFormatter.parse(row.costCtrl.text),
          ),
      ];

      await ref.read(productRepositoryProvider).saveProduct(
            ProductDraft(
              id: widget.existing?.product.id,
              name: _nameCtrl.text.trim(),
              categoryId: _selectedCategoryId,
              sku: _skuCtrl.text.trim(),
              description: _descCtrl.text.trim(),
              imagePath: _relativeImagePath,
              sellingPrice: sellingPrice,
              costPrice: costPrice,
              isActive: _isActive,
              trackStock: _trackStock,
              initialStock: int.tryParse(_initialStockCtrl.text) ?? 0,
              minStock: int.tryParse(_minStockCtrl.text) ?? 0,
              unit: _unitCtrl.text.trim(),
              variants: variants,
              modifierGroupIds: _selectedModifierIds.toList(),
            ),
          );

      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          _isEditing
              ? 'Produk berhasil diperbarui.'
              : 'Produk baru berhasil ditambahkan.',
        );
        Navigator.of(context).pop(true);
      }
    } on AppException catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, e.message);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Foto Produk
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                child: SizedBox(
                  width: 76,
                  height: 76,
                  child: _resolvedImagePath != null &&
                          File(_resolvedImagePath!).existsSync()
                      ? Image.file(
                          File(_resolvedImagePath!),
                          fit: BoxFit.cover,
                        )
                      : ColoredBox(
                          color: semantic.brandWarmSurface,
                          child: Icon(
                            LucideIcons.imagePlus,
                            size: 28,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Foto Produk (Opsional)',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        SecondaryButton(
                          label: _relativeImagePath == null
                              ? 'Pilih Foto'
                              : 'Ganti Foto',
                          icon: LucideIcons.upload,
                          onPressed: _pickPhoto,
                        ),
                        if (_relativeImagePath != null)
                          SecondaryButton(
                            label: 'Hapus Foto',
                            isDestructive: true,
                            onPressed: () {
                              setState(() {
                                _relativeImagePath = null;
                                _resolvedImagePath = null;
                              });
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Nama & SKU
          AppInputField(
            key: const Key('product_name_field'),
            label: 'Nama Produk',
            controller: _nameCtrl,
            hintText: 'Contoh: Es Kopi Susu Gula Aren',
            isRequired: true,
            validator: (v) =>
                AppValidators.requiredText(v, fieldName: 'Nama produk'),
          ),
          const SizedBox(height: AppSpacing.sm),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Kategori', style: theme.textTheme.labelLarge),
                    const SizedBox(height: AppSpacing.xs - 2),
                    DropdownButtonFormField<String?>(
                      initialValue: widget.categories
                              .any((c) => c.id == _selectedCategoryId)
                          ? _selectedCategoryId
                          : null,
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Tanpa kategori'),
                        ),
                        for (final cat in widget.categories)
                          DropdownMenuItem<String?>(
                            value: cat.id,
                            child: Text(
                              cat.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _selectedCategoryId = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppInputField(
                  key: const Key('product_sku_field'),
                  label: 'SKU / Kode (Opsional)',
                  controller: _skuCtrl,
                  hintText: 'KOP-001',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Harga Jual & Harga Modal Opsional (PRD §4.3.1)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppCurrencyInputField(
                  key: const Key('product_selling_price_field'),
                  label: 'Harga Jual',
                  controller: _sellingCtrl,
                  isRequired: true,
                  validator: (v) => AppValidators.requiredAmount(
                    v,
                    fieldName: 'Harga jual',
                    allowZero: true,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppCurrencyInputField(
                  key: const Key('product_cost_price_field'),
                  label: 'Harga Modal (Opsional)',
                  controller: _costCtrl,
                  hintText: 'Kosongkan jika belum tahu',
                  helperText:
                      'Biarkan kosong jika belum diketahui (tidak dianggap Rp 0).',
                  validator: AppValidators.optionalCostAmount,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          AppInputField(
            label: 'Deskripsi (Opsional)',
            controller: _descCtrl,
            maxLines: 2,
            hintText: 'Catatan singkat menu atau komposisi',
          ),
          const SizedBox(height: AppSpacing.sm),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Produk Aktif di Kasir'),
            subtitle: const Text('Nonaktifkan jika menu sedang tidak dijual.'),
            value: _isActive,
            onChanged: (v) => setState(() => _isActive = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Aktifkan Pelacakan Stok'),
            subtitle: const Text(
              'Opsional. Jika nonaktif, penjualan tidak dibatasi oleh stok.',
            ),
            value: _trackStock,
            onChanged: (v) => setState(() => _trackStock = v),
          ),
          if (_trackStock) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!_isEditing) ...[
                  Expanded(
                    child: AppInputField(
                      label: 'Stok Awal',
                      controller: _initialStockCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) => AppValidators.nonNegativeInteger(
                        v,
                        fieldName: 'Stok awal',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Expanded(
                  child: AppInputField(
                    label: 'Stok Minimum',
                    controller: _minStockCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) => AppValidators.nonNegativeInteger(
                      v,
                      fieldName: 'Stok minimum',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppInputField(
                    label: 'Satuan',
                    controller: _unitCtrl,
                    hintText: 'porsi, cup, pcs',
                  ),
                ),
              ],
            ),
          ],

          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Divider(),
          ),

          // Varian Produk
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Varian Produk (Opsional)',
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      'Contoh: Reguler, Large, Pedas, Tanpa Es.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              SecondaryButton(
                label: 'Tambah Varian',
                icon: LucideIcons.plus,
                onPressed: () {
                  setState(() => _variantRows.add(_EditableVariantRow()));
                },
              ),
            ],
          ),
          if (_variantRows.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            for (var i = 0; i < _variantRows.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Card(
                  color: semantic.surfaceSubtle,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: AppInputField(
                                label: 'Nama Varian ${i + 1}',
                                controller: _variantRows[i].nameCtrl,
                                hintText: 'Contoh: Large',
                                isRequired: true,
                                validator: (v) => AppValidators.requiredText(
                                  v,
                                  fieldName: 'Nama varian',
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Padding(
                              padding: const EdgeInsets.only(top: 20),
                              child: AppIconActionButton(
                                icon: LucideIcons.trash2,
                                tooltip: 'Hapus varian',
                                color: theme.colorScheme.error,
                                onPressed: () {
                                  setState(() {
                                    final removed = _variantRows.removeAt(i);
                                    removed.dispose();
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          children: [
                            Expanded(
                              child: AppCurrencyInputField(
                                label: 'Harga Jual Varian',
                                controller: _variantRows[i].sellingCtrl,
                                isRequired: true,
                                validator: (v) => AppValidators.requiredAmount(
                                  v,
                                  fieldName: 'Harga jual varian',
                                  allowZero: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: AppCurrencyInputField(
                                label: 'Modal Varian (Opsional)',
                                controller: _variantRows[i].costCtrl,
                                hintText: 'Opsional',
                                validator: AppValidators.optionalCostAmount,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],

          // Grup Modifier Terkait
          if (widget.modifierGroups.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Divider(),
            ),
            Text(
              'Grup Modifier / Tambahan (Opsional)',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final mg in widget.modifierGroups)
                  FilterChip(
                    label: Text('${mg.group.name} (${mg.items.length})'),
                    selected: _selectedModifierIds.contains(mg.group.id),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedModifierIds.add(mg.group.id);
                        } else {
                          _selectedModifierIds.remove(mg.group.id);
                        }
                      });
                    },
                  ),
              ],
            ),
          ],

          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SecondaryButton(
                label: 'Batal',
                onPressed: () => Navigator.of(context).pop(false),
              ),
              const SizedBox(width: AppSpacing.xs),
              PrimaryButton(
                label: _isEditing ? 'Simpan Perubahan' : 'Simpan Produk',
                icon: LucideIcons.check,
                isLoading: _isSaving,
                onPressed: _submit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
