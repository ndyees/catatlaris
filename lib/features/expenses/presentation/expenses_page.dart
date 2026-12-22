import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/utils/validators.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/finance/data/finance_repository.dart';
import 'package:catat_laris/features/finance/domain/finance_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class _ExpenseFilter {
  const _ExpenseFilter({
    this.preset = FinancePeriodPreset.month,
    this.categoryId,
    this.customStart,
    this.customEnd,
  });

  final FinancePeriodPreset preset;
  final String? categoryId;
  final DateTime? customStart;
  final DateTime? customEnd;

  (DateTime, DateTime) resolveRange() {
    final now = DateTime.now();
    return switch (preset) {
      FinancePeriodPreset.today => (
          DateFormatter.startOfDay(now),
          DateFormatter.endOfDay(now),
        ),
      FinancePeriodPreset.week => (
          DateFormatter.startOfWeek(now),
          DateFormatter.endOfWeek(now),
        ),
      FinancePeriodPreset.month => (
          DateFormatter.startOfMonth(now),
          DateFormatter.endOfMonth(now),
        ),
      FinancePeriodPreset.custom => (
          DateFormatter.startOfDay(customStart ?? DateFormatter.startOfMonth(now)),
          DateFormatter.endOfDay(customEnd ?? now),
        ),
    };
  }

  _ExpenseFilter copyWith({
    FinancePeriodPreset? preset,
    String? categoryId,
    bool clearCategory = false,
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    return _ExpenseFilter(
      preset: preset ?? this.preset,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      customStart: customStart ?? this.customStart,
      customEnd: customEnd ?? this.customEnd,
    );
  }
}

final _expenseFilterProvider =
    NotifierProvider<_ExpenseFilterNotifier, _ExpenseFilter>(
  _ExpenseFilterNotifier.new,
);

class _ExpenseFilterNotifier extends Notifier<_ExpenseFilter> {
  @override
  _ExpenseFilter build() => const _ExpenseFilter();

  void setPreset(FinancePeriodPreset p) => state = state.copyWith(preset: p);
  void setCustomRange(DateTime start, DateTime end) => state = state.copyWith(
        preset: FinancePeriodPreset.custom,
        customStart: start,
        customEnd: end,
      );
  void setCategory(String? id) => state = id == null
      ? state.copyWith(clearCategory: true)
      : state.copyWith(categoryId: id);
}

final expenseCategoriesStreamProvider =
    StreamProvider<List<ExpenseCategoryRecord>>((ref) {
  return ref.watch(financeDaoProvider).watchExpenseCategories();
});

final _expensesListStreamProvider = StreamProvider<List<ExpenseRecord>>((ref) {
  final filter = ref.watch(_expenseFilterProvider);
  final (start, end) = filter.resolveRange();
  return ref.watch(financeDaoProvider).watchExpensesInRange(
        startMs: start.millisecondsSinceEpoch,
        endMs: end.millisecondsSinceEpoch,
        categoryId: filter.categoryId,
      );
});

/// Halaman Pengelolaan Pengeluaran Operasional Usaha (PRD §4.4.3).
class ExpensesPage extends ConsumerWidget {
  const ExpensesPage({super.key});

  Future<void> _openForm(
    BuildContext context,
    WidgetRef ref, {
    required List<ExpenseCategoryRecord> categories,
    ExpenseRecord? existing,
  }) {
    return AppModal.show<void>(
      context,
      title: existing == null ? 'Catat Pengeluaran' : 'Edit Pengeluaran',
      body: _ExpenseFormBody(
        categories: categories,
        existing: existing,
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    ExpenseRecord expense,
  ) async {
    final ok = await AppConfirmationDialog.show(
      context,
      title: 'Hapus Pengeluaran',
      message:
          'Hapus "${expense.title}" (${CurrencyFormatter.format(expense.amount)})? Laporan keuangan periode terkait akan diperbarui otomatis.',
      confirmLabel: 'Hapus',
      isDestructive: true,
    );
    if (!ok || !context.mounted) return;
    await ref.read(financeRepositoryProvider).deleteExpense(expense.id);
    if (context.mounted) {
      AppSnackbar.showSuccess(context, 'Pengeluaran dihapus.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(_expenseFilterProvider);
    final filterNotifier = ref.read(_expenseFilterProvider.notifier);
    final categories = ref.watch(expenseCategoriesStreamProvider).value ?? [];
    final expensesAsync = ref.watch(_expensesListStreamProvider);
    final categoryNames = {for (final c in categories) c.id: c.name};

    final totalExpense = (expensesAsync.value ?? []).fold<int>(
      0,
      (sum, e) => sum + e.amount,
    );

    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    return ModuleScaffold(
      title: 'Pengeluaran',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: LayoutBuilder(
                builder: (ctx, box) {
                  final isCompact = box.maxWidth < 520;
                  final summaryInfo = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                        child: Icon(
                          LucideIcons.banknoteArrowDown,
                          size: 20,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Total (${filter.preset.label})',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: semantic.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            CurrencyFormatter.format(totalExpense),
                            style: AppTypography.moneyStyle(
                              ctx,
                              fontSize: 22,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                  final addButton = PrimaryButton(
                    label: 'Tambah Pengeluaran',
                    icon: LucideIcons.plus,
                    expanded: isCompact,
                    onPressed: () =>
                        _openForm(context, ref, categories: categories),
                  );

                  if (isCompact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        summaryInfo,
                        const SizedBox(height: AppSpacing.md),
                        addButton,
                      ],
                    );
                  }
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      summaryInfo,
                      addButton,
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<FinancePeriodPreset>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: FinancePeriodPreset.today,
                label: Text('Hari Ini', maxLines: 1),
              ),
              ButtonSegment(
                value: FinancePeriodPreset.week,
                label: Text('Minggu Ini', maxLines: 1),
              ),
              ButtonSegment(
                value: FinancePeriodPreset.month,
                label: Text('Bulan Ini', maxLines: 1),
              ),
              ButtonSegment(
                value: FinancePeriodPreset.custom,
                label: Text('Khusus', maxLines: 1),
              ),
            ],
            selected: {filter.preset},
            onSelectionChanged: (sel) async {
              final next = sel.first;
              if (next == FinancePeriodPreset.custom) {
                final range = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (range != null) {
                  filterNotifier.setCustomRange(range.start, range.end);
                }
              } else {
                filterNotifier.setPreset(next);
              }
            },
          ),
          if (categories.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: ChoiceChip(
                      label: const Text('Semua Kategori'),
                      selected: filter.categoryId == null,
                      onSelected: (_) => filterNotifier.setCategory(null),
                    ),
                  ),
                  for (final cat in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: ChoiceChip(
                        label: Text(cat.name),
                        selected: filter.categoryId == cat.id,
                        onSelected: (_) => filterNotifier.setCategory(cat.id),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: expensesAsync.when(
              loading: () =>
                  const AppLoadingState(message: 'Memuat pengeluaran...'),
              error: (e, _) => AppErrorState(message: e.toString()),
              data: (items) => items.isEmpty
                  ? const AppEmptyState(
                      title: 'Belum ada catatan pengeluaran',
                    )
                  : SingleChildScrollView(
                      child: AppDataTable<ExpenseRecord>(
                        items: items,
                        onRowTap: (e) => _openForm(
                          context,
                          ref,
                          categories: categories,
                          existing: e,
                        ),
                  columns: [
                    AppTableColumn<ExpenseRecord>(
                      label: 'Pengeluaran',
                      flex: 3,
                      cellBuilder: (ctx, e) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.title,
                            style: Theme.of(ctx).textTheme.titleSmall,
                          ),
                          if (e.notes != null)
                            Text(
                              e.notes!,
                              style: Theme.of(ctx).textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    AppTableColumn<ExpenseRecord>(
                      label: 'Kategori',
                      flex: 2,
                      cellBuilder: (_, e) => StatusBadge(
                        label: categoryNames[e.expenseCategoryId] ?? 'Lainnya',
                        tone: StatusTone.neutral,
                        compact: true,
                      ),
                    ),
                    AppTableColumn<ExpenseRecord>(
                      label: 'Tanggal',
                      flex: 2,
                      cellBuilder: (_, e) => Text(
                        DateFormatter.formatDate(
                          DateTime.fromMillisecondsSinceEpoch(e.expenseDate),
                        ),
                      ),
                    ),
                    AppTableColumn<ExpenseRecord>(
                      label: 'Nominal',
                      flex: 2,
                      numeric: true,
                      cellBuilder: (ctx, e) => Text(
                        CurrencyFormatter.format(e.amount),
                        style: AppTypography.moneyStyle(
                          ctx,
                          fontSize: 14,
                          color: ctx.semanticColors.danger,
                        ),
                      ),
                    ),
                    AppTableColumn<ExpenseRecord>(
                      label: 'Aksi',
                      flex: 1,
                      alignment: Alignment.centerRight,
                      cellBuilder: (ctx, e) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppIconActionButton(
                            icon: LucideIcons.pencil,
                            tooltip: 'Edit',
                            onPressed: () => _openForm(
                              ctx,
                              ref,
                              categories: categories,
                              existing: e,
                            ),
                          ),
                          AppIconActionButton(
                            icon: LucideIcons.trash2,
                            tooltip: 'Hapus',
                            color: Theme.of(ctx).colorScheme.error,
                            onPressed: () => _confirmDelete(ctx, ref, e),
                          ),
                        ],
                      ),
                    ),
                  ],
                  mobileCardBuilder: (ctx, e) => Card(
                    child: ListTile(
                      title: Text(e.title),
                      subtitle: Text(
                        '${categoryNames[e.expenseCategoryId] ?? 'Lainnya'} • '
                        '${DateFormatter.formatDate(DateTime.fromMillisecondsSinceEpoch(e.expenseDate))}',
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            CurrencyFormatter.format(e.amount),
                            style: AppTypography.moneyStyle(
                              ctx,
                              fontSize: 14,
                              color: ctx.semanticColors.danger,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpenseFormBody extends ConsumerStatefulWidget {
  const _ExpenseFormBody({
    required this.categories,
    this.existing,
  });

  final List<ExpenseCategoryRecord> categories;
  final ExpenseRecord? existing;

  @override
  ConsumerState<_ExpenseFormBody> createState() => _ExpenseFormBodyState();
}

class _ExpenseFormBodyState extends ConsumerState<_ExpenseFormBody> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _notesCtrl;
  String? _selectedCategoryId;
  late DateTime _selectedDate;
  String _paymentMethod = 'Tunai';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _amountCtrl = TextEditingController(
      text: e != null ? CurrencyFormatter.formatPlain(e.amount) : '',
    );
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _selectedCategoryId = e?.expenseCategoryId ??
        (widget.categories.isNotEmpty ? widget.categories.first.id : null);
    _selectedDate = e != null
        ? DateTime.fromMillisecondsSinceEpoch(e.expenseDate)
        : DateTime.now();
    _paymentMethod = e?.paymentMethod ?? 'Tunai';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _selectedCategoryId == null) {
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(financeRepositoryProvider).saveExpense(
            id: widget.existing?.id,
            expenseCategoryId: _selectedCategoryId!,
            title: _titleCtrl.text.trim(),
            amount: CurrencyFormatter.parse(_amountCtrl.text) ?? 0,
            expenseDate: _selectedDate,
            paymentMethod: _paymentMethod,
            notes: _notesCtrl.text.trim(),
          );
      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          widget.existing == null
              ? 'Pengeluaran dicatat.'
              : 'Pengeluaran diperbarui.',
        );
        Navigator.of(context).pop();
      }
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppInputField(
            key: const Key('expense_title_field'),
            label: 'Keterangan Pengeluaran',
            controller: _titleCtrl,
            isRequired: true,
            hintText: 'Contoh: Belanja Biji Kopi & Susu',
            validator: (v) =>
                AppValidators.requiredText(v, fieldName: 'Keterangan'),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('Kategori Pengeluaran', style: theme.textTheme.labelLarge),
          const SizedBox(height: AppSpacing.xs - 2),
          DropdownButtonFormField<String>(
            initialValue: widget.categories.any((c) => c.id == _selectedCategoryId)
                ? _selectedCategoryId
                : null,
            isExpanded: true,
            items: [
              for (final cat in widget.categories)
                DropdownMenuItem(value: cat.id, child: Text(cat.name)),
            ],
            onChanged: (v) => setState(() => _selectedCategoryId = v),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCurrencyInputField(
            key: const Key('expense_amount_field'),
            label: 'Nominal Pengeluaran',
            controller: _amountCtrl,
            isRequired: true,
            validator: (v) =>
                AppValidators.requiredAmount(v, fieldName: 'Nominal'),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tanggal', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 4),
                    SecondaryButton(
                      label: DateFormatter.formatDate(_selectedDate),
                      icon: LucideIcons.calendar,
                      expanded: true,
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setState(() => _selectedDate = picked);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Metode Bayar', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 4),
                    DropdownButtonFormField<String>(
                      initialValue: _paymentMethod,
                      items: const [
                        DropdownMenuItem(value: 'Tunai', child: Text('Tunai')),
                        DropdownMenuItem(
                          value: 'Transfer Bank',
                          child: Text('Transfer Bank'),
                        ),
                        DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _paymentMethod = v);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInputField(
            label: 'Catatan (Opsional)',
            controller: _notesCtrl,
            maxLines: 2,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SecondaryButton(
                label: 'Batal',
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: AppSpacing.xs),
              PrimaryButton(
                label: 'Simpan Pengeluaran',
                icon: LucideIcons.check,
                isLoading: _saving,
                onPressed: _submit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
