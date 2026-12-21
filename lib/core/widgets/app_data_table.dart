import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/core/widgets/app_states.dart';
import 'package:material_ui/material_ui.dart';

/// Definisi kolom pada [AppDataTable].
class AppTableColumn<T> {
  const AppTableColumn({
    required this.label,
    required this.cellBuilder,
    this.flex = 1,
    this.alignment = Alignment.centerLeft,
    this.numeric = false,
  });

  final String label;
  final Widget Function(BuildContext context, T item) cellBuilder;
  final int flex;
  final Alignment alignment;
  final bool numeric;
}

/// Tabel data responsif:
/// - Desktop & Tablet (`>= 600px`): tabel terstruktur dengan header hangat & klik baris.
/// - Mobile (`< 600px`): otomatis beralih menjadi daftar kartu rapi tanpa overflow horizontal.
class AppDataTable<T> extends StatelessWidget {
  const AppDataTable({
    super.key,
    required this.items,
    required this.columns,
    required this.mobileCardBuilder,
    this.onRowTap,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    this.emptyTitle = 'Belum ada data',
    this.emptySubtitle,
    this.emptyActionLabel,
    this.onEmptyAction,
  });

  final List<T> items;
  final List<AppTableColumn<T>> columns;
  final Widget Function(BuildContext context, T item) mobileCardBuilder;
  final ValueChanged<T>? onRowTap;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final String emptyTitle;
  final String? emptySubtitle;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const AppLoadingState(message: 'Memuat data...');
    }
    if (errorMessage != null) {
      return AppErrorState(
        message: errorMessage!,
        onRetry: onRetry,
      );
    }
    if (items.isEmpty) {
      return AppEmptyState(
        title: emptyTitle,
        subtitle: emptySubtitle,
        actionLabel: emptyActionLabel,
        onAction: onEmptyAction,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (AppSpacing.isMobile(constraints.maxWidth)) {
          return ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
            itemBuilder: (context, index) {
              final item = items[index];
              final card = mobileCardBuilder(context, item);
              if (onRowTap == null) return card;
              return InkWell(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                onTap: () => onRowTap!(item),
                child: card,
              );
            },
          );
        }

        final theme = Theme.of(context);
        final semantic = context.semanticColors;

        return Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                color: semantic.surfaceSubtle,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    for (final col in columns)
                      Expanded(
                        flex: col.flex,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                          ),
                          child: Align(
                            alignment: col.numeric
                                ? Alignment.centerRight
                                : col.alignment,
                            child: Text(
                              col.label,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return InkWell(
                    onTap: onRowTap != null ? () => onRowTap!(item) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          for (final col in columns)
                            Expanded(
                              flex: col.flex,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                ),
                                child: Align(
                                  alignment: col.numeric
                                      ? Alignment.centerRight
                                      : col.alignment,
                                  child: col.cellBuilder(context, item),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
