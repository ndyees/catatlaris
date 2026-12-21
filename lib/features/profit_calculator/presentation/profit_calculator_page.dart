import 'dart:convert';

import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/products/presentation/product_providers.dart';
import 'package:catat_laris/features/profit_calculator/data/profit_calculator_repository.dart';
import 'package:catat_laris/features/profit_calculator/domain/profit_calculator_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Menu Utama 4: Kalkulator Laba — Simulasi Laba, Margin, Harga Jual, Estimasi Harian & BEP (PRD §4.5).
class ProfitCalculatorPage extends ConsumerStatefulWidget {
  const ProfitCalculatorPage({super.key});

  @override
  ConsumerState<ProfitCalculatorPage> createState() =>
      _ProfitCalculatorPageState();
}

class _ProfitCalculatorPageState extends ConsumerState<ProfitCalculatorPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Kalkulator Laba',
      subtitle: 'Simulasi margin, target harga jual, keuntungan harian, dan BEP',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppInfoBanner(
            tone: StatusTone.info,
            title: 'Mode Simulasi — Bukan Laporan Aktual',
            message:
                'Seluruh hasil perhitungan di halaman ini adalah simulasi perencanaan '
                'dan terpisah dari data penjualan atau laporan keuangan aktual.',
          ),
          const SizedBox(height: AppSpacing.sm),
          TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: const [
              Tab(
                text: 'Laba & Margin',
                icon: Icon(LucideIcons.percent, size: 17),
              ),
              Tab(
                text: 'Target Harga & BEP',
                icon: Icon(LucideIcons.scale, size: 17),
              ),
              Tab(
                text: 'Simulasi Skenario',
                icon: Icon(LucideIcons.gitCompareArrows, size: 17),
              ),
              Tab(
                text: 'Riwayat Simulasi',
                icon: Icon(LucideIcons.history, size: 17),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: const [
                _ProductProfitTab(),
                _TargetAndBepTab(),
                _ScenarioSimulationTab(),
                _SimulationHistoryTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductProfitTab extends ConsumerStatefulWidget {
  const _ProductProfitTab();

  @override
  ConsumerState<_ProductProfitTab> createState() => _ProductProfitTabState();
}

class _ProductProfitTabState extends ConsumerState<_ProductProfitTab> {
  final _titleCtrl = TextEditingController();
  final _sellingCtrl = TextEditingController(text: '25.000');
  final _costCtrl = TextEditingController(text: '12.000');
  final _dailyQtyCtrl = TextEditingController(text: '30');
  final _dailyOpCostCtrl = TextEditingController(text: '100.000');

  @override
  void dispose() {
    _titleCtrl.dispose();
    _sellingCtrl.dispose();
    _costCtrl.dispose();
    _dailyQtyCtrl.dispose();
    _dailyOpCostCtrl.dispose();
    super.dispose();
  }

  void _prefillFromProduct(ProductRecord p) {
    setState(() {
      _titleCtrl.text = p.name;
      _sellingCtrl.text = CurrencyFormatter.formatPlain(p.sellingPrice);
      _costCtrl.text = p.costPrice != null
          ? CurrencyFormatter.formatPlain(p.costPrice!)
          : '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(filteredProductsStreamProvider).value ?? [];
    final selling = CurrencyFormatter.parse(_sellingCtrl.text) ?? 0;
    final cost = CurrencyFormatter.parse(_costCtrl.text) ?? 0;
    final qty = int.tryParse(_dailyQtyCtrl.text.trim()) ?? 0;
    final opCost = CurrencyFormatter.parse(_dailyOpCostCtrl.text) ?? 0;

    final profitRes = ProfitCalculatorEngine.calculateProductProfit(
      sellingPrice: selling,
      costPrice: cost,
    );
    final dailyRes = ProfitCalculatorEngine.calculateDailyAndBep(
      sellingPrice: selling,
      variableCostPerUnit: cost,
      fixedCost: opCost,
      estimatedDailyQty: qty,
      dailyOperatingCost: opCost,
    );

    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (products.isNotEmpty) ...[
                        DropdownButtonFormField<ProductRecord>(
                          decoration: const InputDecoration(
                            labelText: 'Muat Cepat dari Daftar Produk (Opsional)',
                          ),
                          items: [
                            for (final p in products)
                              DropdownMenuItem(
                                value: p,
                                child: Text(
                                  '${p.name} (${CurrencyFormatter.format(p.sellingPrice)})',
                                ),
                              ),
                          ],
                          onChanged: (p) {
                            if (p != null) _prefillFromProduct(p);
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      AppInputField(
                        label: 'Nama Menu / Simulasi',
                        controller: _titleCtrl,
                        hintText: 'Contoh: Es Kopi Susu Reguler',
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: AppCurrencyInputField(
                              key: const Key('calc_selling_field'),
                              label: 'Harga Jual per Produk',
                              controller: _sellingCtrl,
                              onAmountChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppCurrencyInputField(
                              key: const Key('calc_cost_field'),
                              label: 'Harga Modal per Produk',
                              controller: _costCtrl,
                              onAmountChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: AppInputField(
                              label: 'Estimasi Penjualan / Hari (Unit)',
                              controller: _dailyQtyCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppCurrencyInputField(
                              label: 'Biaya Operasional Harian (Opsional)',
                              controller: _dailyOpCostCtrl,
                              onAmountChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Align(
                        alignment: Alignment.centerRight,
                        child: PrimaryButton(
                          label: 'Simpan Simulasi',
                          icon: LucideIcons.bookmarkPlus,
                          onPressed: () async {
                            await ref
                                .read(profitCalculatorRepositoryProvider)
                                .saveSimulation(
                                  calculationType: 'product_profit',
                                  title: _titleCtrl.text.trim().isEmpty
                                      ? 'Simulasi Laba Produk'
                                      : _titleCtrl.text.trim(),
                                  input: {
                                    'sellingPrice': selling,
                                    'costPrice': cost,
                                    'dailyQty': qty,
                                    'dailyOperatingCost': opCost,
                                  },
                                  result: {
                                    'profitPerUnit': profitRes.profitPerUnit,
                                    'marginPercent': profitRes.marginPercent,
                                    'dailyNetProfit': dailyRes.dailyNetProfit,
                                    'monthlyNetProfit':
                                        dailyRes.monthlyNetProfit,
                                  },
                                );
                            if (context.mounted) {
                              AppSnackbar.showSuccess(
                                context,
                                'Simulasi disimpan ke Riwayat Simulasi.',
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  SizedBox(
                    width: 210,
                    child: StatisticCard.currency(
                      label: 'Laba per Produk',
                      amount: profitRes.profitPerUnit,
                      icon: LucideIcons.coins,
                      tone: profitRes.profitPerUnit >= 0
                          ? StatusTone.success
                          : StatusTone.danger,
                    ),
                  ),
                  SizedBox(
                    width: 210,
                    child: StatisticCard(
                      label: 'Margin Keuntungan',
                      value: profitRes.marginPercent != null
                          ? '${profitRes.marginPercent!.toStringAsFixed(1)}%'
                          : 'Tidak tersedia',
                      subtitle: profitRes.markupPercent != null
                          ? 'Markup ${profitRes.markupPercent!.toStringAsFixed(1)}%'
                          : null,
                      icon: LucideIcons.percent,
                      tone: StatusTone.info,
                    ),
                  ),
                  SizedBox(
                    width: 210,
                    child: StatisticCard.currency(
                      label: 'Estimasi Laba Harian',
                      amount: dailyRes.dailyNetProfit,
                      icon: LucideIcons.calendarDays,
                      tone: dailyRes.dailyNetProfit >= 0
                          ? StatusTone.success
                          : StatusTone.danger,
                      subtitle: 'Omzet ${CurrencyFormatter.format(dailyRes.dailyRevenue)}',
                    ),
                  ),
                  SizedBox(
                    width: 210,
                    child: StatisticCard.currency(
                      label: 'Estimasi Laba 30 Hari',
                      amount: dailyRes.monthlyNetProfit,
                      icon: LucideIcons.trendingUp,
                      tone: dailyRes.monthlyNetProfit >= 0
                          ? StatusTone.success
                          : StatusTone.danger,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TargetAndBepTab extends ConsumerStatefulWidget {
  const _TargetAndBepTab();

  @override
  ConsumerState<_TargetAndBepTab> createState() => _TargetAndBepTabState();
}

class _TargetAndBepTabState extends ConsumerState<_TargetAndBepTab> {
  // Target Harga Jual
  final _targetCostCtrl = TextEditingController(text: '10.000');
  final _targetMarginCtrl = TextEditingController(text: '40');

  // BEP
  final _fixedCostCtrl = TextEditingController(text: '3.000.000');
  final _bepPriceCtrl = TextEditingController(text: '25.000');
  final _bepVarCostCtrl = TextEditingController(text: '10.000');

  @override
  void dispose() {
    _targetCostCtrl.dispose();
    _targetMarginCtrl.dispose();
    _fixedCostCtrl.dispose();
    _bepPriceCtrl.dispose();
    _bepVarCostCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final targetCost = CurrencyFormatter.parse(_targetCostCtrl.text) ?? 0;
    final targetMargin =
        (double.tryParse(_targetMarginCtrl.text.replaceAll(',', '.')) ?? 0)
            .clamp(0.0, 99.0);
    final priceRes = ProfitCalculatorEngine.calculateSellingPriceFromMargin(
      costPrice: targetCost,
      targetMarginPercent: targetMargin,
    );

    final fixedCost = CurrencyFormatter.parse(_fixedCostCtrl.text) ?? 0;
    final bepPrice = CurrencyFormatter.parse(_bepPriceCtrl.text) ?? 0;
    final bepVarCost = CurrencyFormatter.parse(_bepVarCostCtrl.text) ?? 0;
    final bepRes = ProfitCalculatorEngine.calculateDailyAndBep(
      sellingPrice: bepPrice,
      variableCostPerUnit: bepVarCost,
      fixedCost: fixedCost,
    );

    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Kalkulator Harga Jual dari Target Margin
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kalkulator Harga Jual (Target Margin)',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: AppCurrencyInputField(
                              label: 'Harga Modal',
                              controller: _targetCostCtrl,
                              onAmountChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppInputField(
                              label: 'Target Margin (%)',
                              controller: _targetMarginCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              helperText: '0% sampai 99%',
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: context.semanticColors.brandWarmSurface,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Rekomendasi Harga Jual',
                                  style: theme.textTheme.labelMedium,
                                ),
                                Text(
                                  CurrencyFormatter.format(
                                    priceRes.recommendedSellingPrice,
                                  ),
                                  style: AppTypography.moneyStyle(
                                    context,
                                    fontSize: 22,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Laba per Unit',
                                  style: theme.textTheme.labelSmall,
                                ),
                                Text(
                                  CurrencyFormatter.format(
                                    priceRes.profitPerUnit,
                                  ),
                                  style: AppTypography.moneyStyle(
                                    context,
                                    fontSize: 16,
                                    color: context.semanticColors.success,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // 2. Kalkulator Break-Even Point (BEP)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Kalkulator Break-Even Point (BEP / Titik Impas)',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          SecondaryButton(
                            label: 'Simpan BEP',
                            icon: LucideIcons.bookmarkPlus,
                            onPressed: () async {
                              await ref
                                  .read(profitCalculatorRepositoryProvider)
                                  .saveSimulation(
                                    calculationType: 'bep',
                                    title: 'Simulasi BEP',
                                    input: {
                                      'fixedCost': fixedCost,
                                      'sellingPrice': bepPrice,
                                      'variableCost': bepVarCost,
                                    },
                                    result: {
                                      'bepUnits': bepRes.bepUnitsRoundedUp,
                                      'bepRevenue': bepRes.bepRevenue,
                                      'isAchievable': bepRes.isBepAchievable,
                                    },
                                  );
                              if (context.mounted) {
                                AppSnackbar.showSuccess(
                                  context,
                                  'Simulasi BEP disimpan.',
                                );
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppCurrencyInputField(
                        label: 'Biaya Tetap (Sewa, Gaji, Listrik / Periode)',
                        controller: _fixedCostCtrl,
                        onAmountChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: AppCurrencyInputField(
                              label: 'Harga Jual per Unit',
                              controller: _bepPriceCtrl,
                              onAmountChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppCurrencyInputField(
                              label: 'Biaya Variabel / Modal per Unit',
                              controller: _bepVarCostCtrl,
                              onAmountChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (!bepRes.isBepAchievable)
                        const AppInfoBanner(
                          tone: StatusTone.danger,
                          title: 'Titik Impas Tidak Tercapai',
                          message:
                              'Harga jual per unit harus lebih besar dari biaya variabel per unit agar usaha dapat mencapai BEP.',
                        )
                      else
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            SizedBox(
                              width: 240,
                              child: StatisticCard(
                                label: 'BEP (Unit Terjual)',
                                value: '${bepRes.bepUnitsRoundedUp} unit',
                                subtitle:
                                    'Eksak: ${bepRes.bepUnitsExact!.toStringAsFixed(1)} unit',
                                icon: LucideIcons.package,
                                tone: StatusTone.info,
                              ),
                            ),
                            SizedBox(
                              width: 240,
                              child: StatisticCard.currency(
                                label: 'BEP (Omzet Minimal)',
                                amount: bepRes.bepRevenue!,
                                subtitle:
                                    'Margin kontribusi ${CurrencyFormatter.format(bepRes.contributionMarginPerUnit)}/unit',
                                icon: LucideIcons.target,
                                tone: StatusTone.success,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScenarioSimulationTab extends StatefulWidget {
  const _ScenarioSimulationTab();

  @override
  State<_ScenarioSimulationTab> createState() => _ScenarioSimulationTabState();
}

class _ScenarioSimulationTabState extends State<_ScenarioSimulationTab> {
  final _curPriceCtrl = TextEditingController(text: '20.000');
  final _curCostCtrl = TextEditingController(text: '10.000');
  final _newPriceCtrl = TextEditingController(text: '23.000');
  final _newCostCtrl = TextEditingController(text: '11.000');
  final _dailyQtyCtrl = TextEditingController(text: '40');

  @override
  void dispose() {
    _curPriceCtrl.dispose();
    _curCostCtrl.dispose();
    _newPriceCtrl.dispose();
    _newCostCtrl.dispose();
    _dailyQtyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sim = ProfitCalculatorEngine.simulateScenario(
      currentSellingPrice: CurrencyFormatter.parse(_curPriceCtrl.text) ?? 0,
      currentCostPrice: CurrencyFormatter.parse(_curCostCtrl.text) ?? 0,
      newSellingPrice: CurrencyFormatter.parse(_newPriceCtrl.text) ?? 0,
      newCostPrice: CurrencyFormatter.parse(_newCostCtrl.text) ?? 0,
      dailyQty: int.tryParse(_dailyQtyCtrl.text.trim()) ?? 0,
    );

    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: AppCurrencyInputField(
                              label: 'Harga Jual Saat Ini',
                              controller: _curPriceCtrl,
                              onAmountChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppCurrencyInputField(
                              label: 'Modal Saat Ini',
                              controller: _curCostCtrl,
                              onAmountChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: AppCurrencyInputField(
                              label: 'Harga Jual Baru (Simulasi)',
                              controller: _newPriceCtrl,
                              onAmountChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppCurrencyInputField(
                              label: 'Modal Baru (Simulasi)',
                              controller: _newCostCtrl,
                              onAmountChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppInputField(
                        label: 'Estimasi Qty Terjual / Hari',
                        controller: _dailyQtyCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  SizedBox(
                    width: 260,
                    child: StatisticCard(
                      label: 'Selisih Laba / Unit',
                      value: CurrencyFormatter.format(
                        sim.profitDeltaPerUnit,
                        showPlusSign: true,
                      ),
                      subtitle:
                          'Margin: ${sim.current.marginPercent?.toStringAsFixed(1) ?? '-'}% → ${sim.simulated.marginPercent?.toStringAsFixed(1) ?? '-'}%',
                      icon: LucideIcons.arrowUpDown,
                      tone: sim.profitDeltaPerUnit >= 0
                          ? StatusTone.success
                          : StatusTone.danger,
                    ),
                  ),
                  SizedBox(
                    width: 260,
                    child: StatisticCard(
                      label: 'Dampak Laba Harian',
                      value: CurrencyFormatter.format(
                        sim.dailyProfitDelta,
                        showPlusSign: true,
                      ),
                      icon: LucideIcons.calendarDays,
                      tone: sim.dailyProfitDelta >= 0
                          ? StatusTone.success
                          : StatusTone.danger,
                    ),
                  ),
                  SizedBox(
                    width: 260,
                    child: StatisticCard(
                      label: 'Dampak Laba 30 Hari',
                      value: CurrencyFormatter.format(
                        sim.monthlyProfitDelta,
                        showPlusSign: true,
                      ),
                      icon: LucideIcons.trendingUp,
                      tone: sim.monthlyProfitDelta >= 0
                          ? StatusTone.success
                          : StatusTone.danger,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SimulationHistoryTab extends ConsumerWidget {
  const _SimulationHistoryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(savedProfitCalculationsProvider);

    return historyAsync.when(
      loading: () => const AppLoadingState(),
      error: (e, _) => AppErrorState(message: e.toString()),
      data: (items) {
        if (items.isEmpty) {
          return const AppEmptyState(
            icon: LucideIcons.calculator,
            title: 'Belum ada simulasi tersimpan',
            subtitle:
                'Simpan hasil simulasi laba atau BEP untuk membandingkan strategi harga di lain waktu.',
          );
        }
        return ListView.separated(
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
          itemBuilder: (ctx, index) {
            final row = items[index];
            Map<String, dynamic> decodedResult = {};
            try {
              decodedResult =
                  jsonDecode(row.resultJson) as Map<String, dynamic>;
            } catch (_) {}
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Theme.of(ctx).colorScheme.primaryContainer,
                  child: Icon(
                    LucideIcons.calculator,
                    size: 18,
                    color: Theme.of(ctx).colorScheme.onPrimaryContainer,
                  ),
                ),
                title: Text(row.title),
                subtitle: Text(
                  '${DateFormatter.formatDateTime(DateTime.fromMillisecondsSinceEpoch(row.createdAt))} • '
                  '${decodedResult.entries.map((e) => '${e.key}: ${e.value}').join(' • ')}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: AppIconActionButton(
                  icon: LucideIcons.trash2,
                  tooltip: 'Hapus simulasi',
                  color: Theme.of(ctx).colorScheme.error,
                  onPressed: () => ref
                      .read(profitCalculatorRepositoryProvider)
                      .deleteSimulation(row.id),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
