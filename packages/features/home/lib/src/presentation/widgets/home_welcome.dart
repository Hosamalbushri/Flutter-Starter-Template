part of 'home_widgets.dart';

class _SearchSection extends StatelessWidget {
  const _SearchSection({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.homeSearchTitle,
          style: context.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: context.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          context.l10n.homeSearchSubtitle,
          style: context.textTheme.bodySmall?.copyWith(
            color: context.colorScheme.onSurfaceVariant,
            height: 1.35,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Material(
          clipBehavior: Clip.antiAlias,
          color: context.colorScheme.surface,
          elevation: context.isDark ? AppElevation.none : AppElevation.md,
          shadowColor: context.colorScheme.shadow.withValues(alpha: 0.08),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: TextField(
            key: const ValueKey('home-search-field'),
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: context.l10n.homeSearchHint,
              prefixIcon: const Center(
                widthFactor: 1,
                child: FaIcon(
                  FontAwesomeIcons.magnifyingGlass,
                  size: AppIconSize.sm,
                ),
              ),
              suffixIcon: controller.text.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                      icon: const FaIcon(
                        FontAwesomeIcons.xmark,
                        size: AppIconSize.sm,
                      ),
                      tooltip: context.l10n.bookmarksSearchClear,
                    )
                  : null,
              filled: true,
              fillColor: context.colorScheme.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.lg,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                borderSide: BorderSide(
                  color: context.colorScheme.primary,
                  width: 2,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onNotifications,
    required this.onDocuments,
    required this.onProfile,
  });

  final VoidCallback onNotifications;
  final VoidCallback onDocuments;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    return Row(
      children: [
        Expanded(
          child: _QuickActionTile(
            icon: FontAwesomeIcons.bell,
            label: context.l10n.notificationsAppBarTitle,
            onTap: onNotifications,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _QuickActionTile(
            icon: FontAwesomeIcons.fileLines,
            label: isAr ? 'المستندات' : 'Documents',
            onTap: onDocuments,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _QuickActionTile(
            icon: FontAwesomeIcons.user,
            label: context.l10n.navProfile,
            onTap: onProfile,
          ),
        ),
      ],
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final FaIconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      clipBehavior: Clip.antiAlias,
      color: context.colorScheme.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(
          color: context.colorScheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 80),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FaIcon(
                  icon,
                  size: AppIconSize.lg,
                  color: context.colorScheme.primary,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: context.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: context.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({
    required this.filters,
    required this.selectedId,
    required this.onSelected,
  });

  final List<_HomeFilter> filters;
  final String selectedId;
  final ValueChanged<_HomeFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final (index, filter) in filters.indexed) ...[
            if (index > 0) const SizedBox(width: AppSpacing.sm),
            ChoiceChip(
              label: Text(filter.label),
              selected: filter.id == selectedId,
              onSelected: (_) => onSelected(filter),
              labelStyle: context.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              shape: StadiumBorder(
                side: BorderSide(
                  color: filter.id == selectedId
                      ? context.colorScheme.primary
                      : context.colorScheme.outlineVariant,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SuggestedItemsSection extends StatelessWidget {
  const _SuggestedItemsSection({required this.items});

  final List<DashboardItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(title: isAr ? 'عناصر مقترحة' : 'Suggested'),
        const SizedBox(height: AppSpacing.md),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final (index, item) in items.take(3).indexed) ...[
                if (index > 0) const SizedBox(width: AppSpacing.md),
                SizedBox(
                  width: 240,
                  child: _SuggestedItemCard(item: item),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SuggestedItemCard extends StatelessWidget {
  const _SuggestedItemCard({required this.item});

  final DashboardItem item;

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    final label = item.tags.isNotEmpty
        ? item.tags.first
        : (isAr ? 'عنصر' : 'Item');

    return _ElevatedSurface(
      child: InkWell(
        onTap: item.routePath == null
            ? null
            : () => context.push<void>(item.routePath!),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ItemVisual(
              icon: FontAwesomeIcons.clockRotateLeft,
              label: label,
              height: 96,
              linkUrl: item.subtitle,
              fallbackImageUrl: item.fallbackThumbnailUrl,
              colors: [
                context.colorScheme.tertiaryContainer,
                context.colorScheme.secondaryContainer,
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.colorScheme.onSurface,
                    ),
                  ),
                  if (item.subtitle.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.labelSmall?.copyWith(
                        color: context.colorScheme.outline,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedCategoriesSection extends StatelessWidget {
  const _FeaturedCategoriesSection({required this.categories});

  final List<DashboardCategory> categories;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(title: isAr ? 'التصنيفات' : 'Categories'),
        const SizedBox(height: AppSpacing.md),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final (index, cat) in categories.indexed) ...[
                if (index > 0) const SizedBox(width: AppSpacing.md),
                CollectionCard(
                  collection: CollectionSummary(
                    id: cat.id,
                    name: cat.name,
                    icon: cat.iconToken,
                    color: cat.color,
                    itemCount: cat.itemCount,
                  ),
                  onTap: cat.routePath == null
                      ? () {}
                      : () => context.push<void>(cat.routePath!),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryDigestPanel extends StatelessWidget {
  const _SummaryDigestPanel({
    required this.totalCount,
    required this.recentCount,
    required this.onPressed,
  });

  final int totalCount;
  final int recentCount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    return Material(
      clipBehavior: Clip.antiAlias,
      color: context.colorScheme.secondaryContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            top: -16,
            end: -8,
            child: FaIcon(
              FontAwesomeIcons.wandMagicSparkles,
              size: 112,
              color: context.colorScheme.onSecondaryContainer.withValues(
                alpha: 0.08,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr ? 'ملخص النشاط' : 'ACTIVITY SUMMARY',
                  style: context.textTheme.labelSmall?.copyWith(
                    color: context.colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  isAr ? 'نظرة عامة على مساحة العمل' : 'Workspace Overview',
                  style: context.textTheme.titleLarge?.copyWith(
                    color: context.colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  isAr
                      ? 'إجمالي العناصر: $totalCount • العناصر الحديثة: $recentCount'
                      : 'Total items: $totalCount • Recent items: $recentCount',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: context.colorScheme.onSecondaryContainer.withValues(
                      alpha: 0.78,
                    ),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: onPressed,
                  child: Text(context.l10n.commonRetry),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: context.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w800,
        color: context.colorScheme.onSurface,
      ),
    );
  }
}

class _ElevatedSurface extends StatelessWidget {
  const _ElevatedSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      clipBehavior: Clip.antiAlias,
      color: context.colorScheme.surface,
      elevation: context.isDark ? AppElevation.none : AppElevation.md,
      shadowColor: context.colorScheme.shadow.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(
          color: context.colorScheme.outlineVariant.withValues(alpha: 0.24),
        ),
      ),
      child: child,
    );
  }
}

class _ItemVisual extends StatelessWidget {
  const _ItemVisual({
    required this.icon,
    required this.label,
    required this.height,
    required this.colors,
    required this.linkUrl,
    this.fallbackImageUrl,
  });

  final FaIconData icon;
  final String label;
  final double height;
  final List<Color> colors;
  final String linkUrl;
  final String? fallbackImageUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AppLinkPreviewThumbnail(
              url: linkUrl,
              fallbackImageUrl: fallbackImageUrl,
              semanticLabel: label,
              fallbackBuilder: (context) => Center(
                child: FaIcon(
                  icon,
                  size: AppIconSize.xl,
                  color: context.colorScheme.primary.withValues(alpha: 0.7),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0),
                      Colors.black.withValues(alpha: 0.24),
                    ],
                  ),
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: AppSpacing.sm,
            end: AppSpacing.sm,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: context.colorScheme.surface.withValues(alpha: 0.82),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: context.colorScheme.outlineVariant.withValues(
                    alpha: 0.5,
                  ),
                ),
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textTheme.labelSmall?.copyWith(
                  color: context.colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
