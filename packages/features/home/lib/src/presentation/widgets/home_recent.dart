part of 'home_widgets.dart';

class _RecentItemsSection extends StatelessWidget {
  const _RecentItemsSection({
    required this.recentItems,
    required this.isEmpty,
    required this.hasMatches,
    required this.animationDelay,
  });

  final List<DashboardItem> recentItems;
  final bool isEmpty;
  final bool hasMatches;
  final Duration animationDelay;

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    if (isEmpty || !hasMatches) {
      return _EmptyItemsPanel(
        message: isEmpty
            ? (isAr
                  ? 'لا توجد عناصر بعد. ابدأ بإضافة محتوى من ميزاتك.'
                  : 'No items yet. Start adding content from your features.')
            : (isAr ? 'لا توجد نتائج مطابقة.' : 'No matching items.'),
      ).animateFadeIn(delay: animationDelay);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: isAr ? 'أحدث العناصر' : 'Recent Items',
        ).animateFadeIn(delay: animationDelay),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoColumns = constraints.maxWidth >= 620;
            if (!twoColumns) {
              return Column(
                children: [
                  for (final (index, item) in recentItems.indexed) ...[
                    if (index > 0) const SizedBox(height: AppSpacing.md),
                    _DashboardFeedCard(
                      item: item,
                      featured: index == 0,
                    ),
                  ],
                ],
              ).animateFadeIn(delay: animationDelay + 160.ms);
            }

            return Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [
                for (final (index, item) in recentItems.indexed)
                  SizedBox(
                    width: index == 0
                        ? constraints.maxWidth
                        : (constraints.maxWidth - AppSpacing.md) / 2,
                    child: _DashboardFeedCard(
                      item: item,
                      featured: index == 0,
                    ),
                  ),
              ],
            ).animateFadeIn(delay: animationDelay + 160.ms);
          },
        ),
      ],
    );
  }
}

class _EmptyItemsPanel extends StatelessWidget {
  const _EmptyItemsPanel({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return _ElevatedSurface(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Row(
          children: [
            FaIcon(
              FontAwesomeIcons.shapes,
              color: context.colorScheme.outline,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                message,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardFeedCard extends StatelessWidget {
  const _DashboardFeedCard({
    required this.item,
    required this.featured,
  });

  final DashboardItem item;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    final visibleTags = item.tags.take(3).toList();
    final hiddenCount = item.tags.length - visibleTags.length;
    final tagLabel = visibleTags.isNotEmpty
        ? visibleTags.first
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
              icon: featured
                  ? FontAwesomeIcons.layerGroup
                  : FontAwesomeIcons.cube,
              label: tagLabel,
              height: featured ? 192 : 144,
              linkUrl: item.subtitle,
              fallbackImageUrl: item.fallbackThumbnailUrl,
              colors: featured
                  ? [
                      context.colorScheme.primaryContainer,
                      context.colorScheme.tertiaryContainer,
                    ]
                  : [
                      context.colorScheme.surfaceContainerHigh,
                      context.colorScheme.secondaryContainer,
                    ],
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        (featured
                                ? context.textTheme.titleLarge
                                : context.textTheme.titleMedium)
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: context.colorScheme.onSurface,
                            ),
                  ),
                  if (item.description.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      item.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: context.colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (item.subtitle.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.labelSmall?.copyWith(
                        color: context.colorScheme.outline,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (visibleTags.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final tag in visibleTags) _RecentTag(label: tag),
                        if (hiddenCount > 0) _RecentTag(label: '+$hiddenCount'),
                      ],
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

class _RecentTag extends StatelessWidget {
  const _RecentTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: context.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: context.colorScheme.outlineVariant.withValues(alpha: 0.54),
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.textTheme.labelSmall?.copyWith(
          color: context.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
