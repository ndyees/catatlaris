import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/utils/validators.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:catat_laris/features/products/presentation/product_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Modal Tambah / Edit Kategori Produk.
Future<void> showCategoryFormDialog(
  BuildContext context,
  WidgetRef ref, {
  CategoryRecord? existing,
}) {
  final isEditing = existing != null;
  return AppModal.show<void>(
    context,
    title: isEditing ? 'Edit Kategori' : 'Tambah Kategori',
    body: _CategoryFormBody(existing: existing),
  );
}

class _CategoryFormBody extends ConsumerStatefulWidget {
  const _CategoryFormBody({this.existing});

  final CategoryRecord? existing;

  @override
  ConsumerState<_CategoryFormBody> createState() => _CategoryFormBodyState();
}

class _CategoryFormBodyState extends ConsumerState<_CategoryFormBody> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _sortCtrl;
  late bool _isActive;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _descCtrl = TextEditingController(text: widget.existing?.description ?? '');
    _sortCtrl = TextEditingController(
      text: (widget.existing?.sortOrder ?? 0).toString(),
    );
    _isActive = widget.existing?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _sortCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      await ref.read(productRepositoryProvider).saveCategory(
            id: widget.existing?.id,
            name: _nameCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            sortOrder: int.tryParse(_sortCtrl.text) ?? 0,
            isActive: _isActive,
          );
      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          _isEditing
              ? 'Kategori berhasil diperbarui.'
              : 'Kategori berhasil ditambahkan.',
        );
        Navigator.of(context).pop();
      }
    } on AppException catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppInputField(
            label: 'Nama Kategori',
            controller: _nameCtrl,
            hintText: 'Contoh: Minuman Kopi, Makanan Berat, Pastry',
            isRequired: true,
            validator: (v) =>
                AppValidators.requiredText(v, fieldName: 'Nama kategori'),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInputField(
            label: 'Deskripsi (Opsional)',
            controller: _descCtrl,
            maxLines: 2,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInputField(
            label: 'Urutan Tampil',
            controller: _sortCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Kategori Aktif'),
            value: _isActive,
            onChanged: (v) => setState(() => _isActive = v),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SecondaryButton(
                label: 'Batal',
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: AppSpacing.xs),
              PrimaryButton(
                label: _isEditing ? 'Simpan Perubahan' : 'Tambah Kategori',
                icon: LucideIcons.check,
                onPressed: _submit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditableModifierItem {
  _EditableModifierItem({
    this.id,
    String name = '',
    int priceDelta = 0,
    int? costDelta,
  })  : nameCtrl = TextEditingController(text: name),
        priceCtrl = TextEditingController(
          text: priceDelta > 0 ? CurrencyFormatter.formatPlain(priceDelta) : '0',
        ),
        costCtrl = TextEditingController(
          text:
              costDelta != null ? CurrencyFormatter.formatPlain(costDelta) : '',
        );

  final String? id;
  final TextEditingController nameCtrl;
  final TextEditingController priceCtrl;
  final TextEditingController costCtrl;

  void dispose() {
    nameCtrl.dispose();
    priceCtrl.dispose();
    costCtrl.dispose();
  }
}

/// Modal Tambah / Edit Grup Modifier & Daftar Pilihan Tambahannya.
Future<void> showModifierGroupFormDialog(
  BuildContext context,
  WidgetRef ref, {
  ModifierGroupWithItems? existing,
}) {
  final isEditing = existing != null;
  return AppModal.show<void>(
    context,
    title: isEditing ? 'Edit Grup Modifier' : 'Tambah Grup Modifier',
    subtitle:
        'Tambahan atau pilihan khusus seperti Topping, Level Pedas, atau Gula.',
    maxWidth: 620,
    body: _ModifierGroupFormBody(existing: existing),
  );
}

class _ModifierGroupFormBody extends ConsumerStatefulWidget {
  const _ModifierGroupFormBody({this.existing});

  final ModifierGroupWithItems? existing;

  @override
  ConsumerState<_ModifierGroupFormBody> createState() =>
      _ModifierGroupFormBodyState();
}

class _ModifierGroupFormBodyState
    extends ConsumerState<_ModifierGroupFormBody> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _maxCtrl;
  late bool _isRequired;
  late List<_EditableModifierItem> _items;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.group.name ?? '');
    _maxCtrl = TextEditingController(
      text: (widget.existing?.group.maxSelection ?? 1).toString(),
    );
    _isRequired = widget.existing?.group.isRequired ?? false;
    _items = [
      if (widget.existing != null)
        for (final item in widget.existing!.items)
          _EditableModifierItem(
            id: item.id,
            name: item.name,
            priceDelta: item.priceDelta,
            costDelta: item.costDelta,
          )
      else
        _EditableModifierItem(),
    ];
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _maxCtrl.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      final maxSel = int.tryParse(_maxCtrl.text) ?? 1;
      await ref.read(productRepositoryProvider).saveModifierGroup(
            ModifierGroupDraft(
              id: widget.existing?.group.id,
              name: _nameCtrl.text.trim(),
              isRequired: _isRequired,
              minSelection: _isRequired ? 1 : 0,
              maxSelection: maxSel,
              items: [
                for (final row in _items)
                  ModifierItemDraft(
                    id: row.id,
                    name: row.nameCtrl.text.trim(),
                    priceDelta: CurrencyFormatter.parse(row.priceCtrl.text) ?? 0,
                    costDelta: row.costCtrl.text.trim().isEmpty
                        ? null
                        : CurrencyFormatter.parse(row.costCtrl.text),
                  ),
              ],
            ),
          );
      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          _isEditing
              ? 'Grup modifier diperbarui.'
              : 'Grup modifier ditambahkan.',
        );
        Navigator.of(context).pop();
      }
    } on AppException catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, e.message);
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: AppInputField(
                  label: 'Nama Grup Modifier',
                  controller: _nameCtrl,
                  hintText: 'Contoh: Topping, Level Gula',
                  isRequired: true,
                  validator: (v) => AppValidators.requiredText(
                    v,
                    fieldName: 'Nama grup',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppInputField(
                  label: 'Maks. Pilihan',
                  controller: _maxCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => AppValidators.positiveInteger(
                    v,
                    fieldName: 'Maks. pilihan',
                  ),
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Wajib Dipilih saat Transaksi'),
            value: _isRequired,
            onChanged: (v) => setState(() => _isRequired = v),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Daftar Pilihan Tambahan',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              SecondaryButton(
                label: 'Tambah Pilihan',
                icon: LucideIcons.plus,
                onPressed: () {
                  setState(() => _items.add(_EditableModifierItem()));
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < _items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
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
                              label: 'Pilihan ${i + 1}',
                              controller: _items[i].nameCtrl,
                              hintText: 'Contoh: Extra Shot, Keju Parut',
                              isRequired: true,
                              validator: (v) => AppValidators.requiredText(
                                v,
                                fieldName: 'Nama pilihan',
                              ),
                            ),
                          ),
                          if (_items.length > 1)
                            Padding(
                              padding: const EdgeInsets.only(top: 20),
                              child: AppIconActionButton(
                                icon: LucideIcons.trash2,
                                tooltip: 'Hapus pilihan',
                                color: theme.colorScheme.error,
                                onPressed: () {
                                  setState(() {
                                    final removed = _items.removeAt(i);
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
                              label: 'Tambahan Harga',
                              controller: _items[i].priceCtrl,
                              validator: (v) => AppValidators.requiredAmount(
                                v,
                                fieldName: 'Tambahan harga',
                                allowZero: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppCurrencyInputField(
                              label: 'Tambahan Modal (Opsional)',
                              controller: _items[i].costCtrl,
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
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SecondaryButton(
                label: 'Batal',
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: AppSpacing.xs),
              PrimaryButton(
                label: _isEditing ? 'Simpan Perubahan' : 'Simpan Modifier',
                icon: LucideIcons.check,
                onPressed: _submit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
