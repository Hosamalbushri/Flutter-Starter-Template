import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

/// Display layout options for [WorkspaceHubScreen].
enum WorkspaceHubViewMode { grid, list }

/// Hub screen displaying large, tactile service tiles with solid tonal
/// surfaces, icon halos, watermark accents, inline and top-bar search,
/// and a grid/list layout toggle.
class WorkspaceHubScreen extends StatefulWidget {
  const WorkspaceHubScreen({
    required this.entries,
    required this.title,
    required this.emptyMessage,
    this.allTabLabel,
    this.searchHint,
    this.heroTitle,
    this.heroSubtitle,
    this.featuredLabel,
    this.gridViewTooltip,
    this.listViewTooltip,
    this.initialViewMode = WorkspaceHubViewMode.grid,
    super.key,
  });

  final List<FeatureHubEntry> entries;
  final String title;
  final String emptyMessage;
  final String? allTabLabel;
  final String? searchHint;
  final String? heroTitle;
  final String? heroSubtitle;
  final String? featuredLabel;
  final String? gridViewTooltip;
  final String? listViewTooltip;
  final WorkspaceHubViewMode initialViewMode;

  @override
  State<WorkspaceHubScreen> createState() => _WorkspaceHubScreenState();
}

class _WorkspaceHubScreenState extends State<WorkspaceHubScreen> {
  final _searchController = TextEditingController();
  late WorkspaceHubViewMode _viewMode = widget.initialViewMode;
  bool _isSearching = false;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    setState(() {
      _isSearching = false;
      _query = '';
      _searchController.clear();
    });
  }

  void _activateEntry(BuildContext context, FeatureHubEntry entry) {
    if (entry.onTap != null) {
      entry.onTap!(context);
    } else if (entry.routePath != null) {
      context.push<void>(entry.routePath!);
    } else if (entry.contentBuilder != null) {
      Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute<void>(builder: entry.contentBuilder!),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sorted = List<FeatureHubEntry>.of(widget.entries)
      ..sort((a, b) => a.order.compareTo(b.order));
    final trimmed = _query.trim().toLowerCase();
    final filtered = trimmed.isEmpty
        ? sorted
        : sorted
              .where((entry) {
                final title = entry.titleBuilder(context).toLowerCase();
                final sub =
                    entry.subtitleBuilder?.call(context).toLowerCase() ?? '';
                return title.contains(trimmed) || sub.contains(trimmed);
              })
              .toList(growable: false);

    final canSearch = widget.searchHint != null && sorted.length > 1;
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);

    return AppScaffold(
      appBar: _isSearching
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: _clearSearch,
              ),
              title: TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: widget.searchHint,
                  border: InputBorder.none,
                ),
              ),
              actions: [
                if (_query.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() {
                      _query = '';
                      _searchController.clear();
                    }),
                  ),
              ],
            )
          : AppTopBar(
              title: widget.title,
              centerTitle: false,
              actions: [
                if (sorted.isNotEmpty)
                  IconButton(
                    tooltip: _viewMode == WorkspaceHubViewMode.grid
                        ? widget.listViewTooltip
                        : widget.gridViewTooltip,
                    icon: Icon(
                      _viewMode == WorkspaceHubViewMode.grid
                          ? Icons.view_agenda_rounded
                          : Icons.grid_view_rounded,
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _viewMode = _viewMode == WorkspaceHubViewMode.grid
                            ? WorkspaceHubViewMode.list
                            : WorkspaceHubViewMode.grid;
                      });
                    },
                  ),
                if (canSearch)
                  IconButton(
                    tooltip: widget.searchHint,
                    icon: const Icon(Icons.search_rounded),
                    onPressed: () => setState(() => _isSearching = true),
                  ),
              ],
            ),
      padding: EdgeInsets.zero,
      backgroundColor: context.colorScheme.surfaceContainerLow,
      body: sorted.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Text(
                  widget.emptyMessage,
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                112,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!_isSearching && widget.heroTitle != null) ...[
                        _HubHeroBanner(
                          title: widget.heroTitle!,
                          subtitle: widget.heroSubtitle,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (filtered.isEmpty)
                        _EmptySearchState(
                          message:
                              l10n?.homeNoMatchingItems ?? 'No matching items.',
                          resetLabel: l10n?.homeFilterAll ?? 'All',
                          onReset: _clearSearch,
                        )
                      else
                        AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : AppDurations.fast,
                          child: _viewMode == WorkspaceHubViewMode.grid
                              ? LayoutBuilder(
                                  key: const ValueKey(
                                    WorkspaceHubViewMode.grid,
                                  ),
                                  builder: (context, constraints) {
                                    final width = constraints.maxWidth;
                                    final columns = width >= 600 ? 3 : 2;
                                    return GridView.builder(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: columns,
                                            crossAxisSpacing: AppSpacing.md,
                                            mainAxisSpacing: AppSpacing.md,
                                            mainAxisExtent: 164,
                                          ),
                                      itemCount: filtered.length,
                                      itemBuilder: (context, index) {
                                        final entry = filtered[index];
                                        return _CreativeServiceTile(
                                          entry: entry,
                                          accentIndex: index,
                                          onTap: () =>
                                              _activateEntry(context, entry),
                                        );
                                      },
                                    );
                                  },
                                )
                              : _ProfileStyleServiceList(
                                  key: const ValueKey(
                                    WorkspaceHubViewMode.list,
                                  ),
                                  entries: filtered,
                                  onActivate: (entry) =>
                                      _activateEntry(context, entry),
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

class _CreativeServiceTile extends StatefulWidget {
  const _CreativeServiceTile({
    required this.entry,
    required this.accentIndex,
    required this.onTap,
  });

  final FeatureHubEntry entry;
  final int accentIndex;
  final VoidCallback onTap;

  @override
  State<_CreativeServiceTile> createState() => _CreativeServiceTileState();
}

class _CreativeServiceTileState extends State<_CreativeServiceTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final isDark = context.isDark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final subtitle = widget.entry.subtitleBuilder?.call(context);

    final (containerBg, containerFg) = switch (widget.accentIndex % 3) {
      0 => (scheme.primaryContainer, scheme.onPrimaryContainer),
      1 => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      _ => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
    };

    return AnimatedScale(
      scale: _pressed ? 0.96 : 1.0,
      duration: reduceMotion ? Duration.zero : AppDurations.fast,
      curve: Curves.easeOutCubic,
      child: Material(
        clipBehavior: Clip.antiAlias,
        color: isDark ? scheme.surfaceContainerHigh : scheme.surface,
        elevation: isDark ? AppElevation.none : AppElevation.sm,
        shadowColor: scheme.shadow.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        child: InkWell(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTapUp: (_) => setState(() => _pressed = false),
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onTap();
          },
          child: Stack(
            children: [
              PositionedDirectional(
                bottom: -14,
                start: -14,
                child: Icon(
                  widget.entry.icon,
                  size: 84,
                  color: containerFg.withValues(alpha: 0.05),
                ),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.md,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: containerBg.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                        ),
                        child: Icon(
                          widget.entry.icon,
                          size: AppIconSize.lg,
                          color: containerFg,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        widget.entry.titleBuilder(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: context.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (subtitle != null && subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: context.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontSize: 11.5,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (widget.entry.badgeCount case final badge?)
                PositionedDirectional(
                  top: AppSpacing.sm,
                  end: AppSpacing.sm,
                  child: ValueListenableBuilder<int>(
                    valueListenable: badge,
                    builder: (context, count, _) => count > 0
                        ? Badge.count(count: count)
                        : const SizedBox.shrink(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileStyleServiceList extends StatelessWidget {
  const _ProfileStyleServiceList({
    required this.entries,
    required this.onActivate,
    super.key,
  });

  final List<FeatureHubEntry> entries;
  final ValueChanged<FeatureHubEntry> onActivate;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
          width: AppBorderWidth.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: entries.length,
        separatorBuilder: (_, _) => Divider(
          height: 1,
          thickness: 1,
          indent: 66,
          endIndent: AppSpacing.lg,
          color: scheme.outlineVariant.withValues(alpha: 0.35),
        ),
        itemBuilder: (context, index) {
          final entry = entries[index];
          return _ProfileStyleServiceRow(
            entry: entry,
            accentIndex: index,
            onTap: () {
              HapticFeedback.selectionClick();
              onActivate(entry);
            },
          );
        },
      ),
    );
  }
}

class _ProfileStyleServiceRow extends StatelessWidget {
  const _ProfileStyleServiceRow({
    required this.entry,
    required this.accentIndex,
    required this.onTap,
  });

  final FeatureHubEntry entry;
  final int accentIndex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final subtitle = entry.subtitleBuilder?.call(context);
    final (badgeBg, badgeFg) = switch (accentIndex % 3) {
      0 => (scheme.primary, scheme.onPrimary),
      1 => (scheme.secondary, scheme.onSecondary),
      _ => (scheme.tertiary, scheme.onTertiary),
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 12,
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(entry.icon, size: 17, color: badgeFg),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    entry.titleBuilder(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: context.semanticColors.mutedForeground,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (entry.badgeCount case final badge?)
              ValueListenableBuilder<int>(
                valueListenable: badge,
                builder: (context, count, _) => count > 0
                    ? Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: AppSpacing.sm,
                        ),
                        child: Badge.count(count: count),
                      )
                    : const SizedBox.shrink(),
              ),
            const SizedBox(width: AppSpacing.sm),
            FaIcon(
              Directionality.of(context) == TextDirection.rtl
                  ? FontAwesomeIcons.chevronLeft
                  : FontAwesomeIcons.chevronRight,
              size: 14,
              color: context.semanticColors.mutedForeground,
            ),
          ],
        ),
      ),
    );
  }
}

class _HubHeroBanner extends StatelessWidget {
  const _HubHeroBanner({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;

    return Material(
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(AppRadius.xl),
      color: scheme.primaryContainer,
      child: Stack(
        children: [
          PositionedDirectional(
            top: -18,
            end: -12,
            child: Icon(
              Icons.widgets_rounded,
              size: 108,
              color: scheme.onPrimaryContainer.withValues(alpha: 0.08),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.textTheme.titleMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    subtitle!,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: scheme.onPrimaryContainer.withValues(
                        alpha: 0.85,
                      ),
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySearchState extends StatelessWidget {
  const _EmptySearchState({
    required this.message,
    required this.resetLabel,
    required this.onReset,
  });

  final String message;
  final String resetLabel;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 48,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: onReset,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(resetLabel),
          ),
        ],
      ),
    );
  }
}
