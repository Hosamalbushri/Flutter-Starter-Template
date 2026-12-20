import 'dart:async';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_border_width.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'app_search_field.dart';

/// Opens a modal bottom sheet allowing the user to pick either a built-in
/// preset font (such as offline PDF fonts) or any family from Google Fonts.
Future<String?> showAppFontPickerSheet(
  BuildContext context, {
  required String selected,
  List<String> presetFonts = const <String>[],
  String? title,
  String? searchHint,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.sizeOf(sheetContext).height * 0.84,
      child: AppFontPickerSheet(
        selected: selected,
        presetFonts: presetFonts,
        title: title,
        searchHint: searchHint,
      ),
    ),
  );
}

/// Searchable, lazily paginated font picker supporting built-in presets and
/// the full Google Fonts catalog.
class AppFontPickerSheet extends StatefulWidget {
  const AppFontPickerSheet({
    super.key,
    required this.selected,
    this.presetFonts = const <String>[],
    this.title,
    this.searchHint,
  });

  final String selected;
  final List<String> presetFonts;
  final String? title;
  final String? searchHint;

  @override
  State<AppFontPickerSheet> createState() => _AppFontPickerSheetState();
}

class _AppFontPickerSheetState extends State<AppFontPickerSheet> {
  static const int _pageSize = 30;

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounce;

  late final List<String> _allGoogleFonts;
  List<String> _filteredPresets = const <String>[];
  List<String> _filteredGoogleFonts = const <String>[];
  int _visibleGoogleCount = _pageSize;

  @override
  void initState() {
    super.initState();
    _allGoogleFonts = GoogleFonts.asMap().keys.toList(growable: false);
    _applyFilter('');
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 240 &&
        _visibleGoogleCount < _filteredGoogleFonts.length) {
      setState(() {
        _visibleGoogleCount = (_visibleGoogleCount + _pageSize).clamp(
          0,
          _filteredGoogleFonts.length,
        );
      });
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      _applyFilter(value);
    });
  }

  void _applyFilter(String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    final presetSet = widget.presetFonts.map((e) => e.toLowerCase()).toSet();

    setState(() {
      _filteredPresets = widget.presetFonts
          .where(
            (font) => query.isEmpty || font.toLowerCase().contains(query),
          )
          .toList(growable: false);
      _filteredGoogleFonts = _allGoogleFonts
          .where(
            (font) =>
                !presetSet.contains(font.toLowerCase()) &&
                (query.isEmpty || font.toLowerCase().contains(query)),
          )
          .toList(growable: false);
      _visibleGoogleCount = _pageSize.clamp(0, _filteredGoogleFonts.length);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final colorScheme = context.colorScheme;
    final visibleGoogle = _filteredGoogleFonts
        .take(_visibleGoogleCount)
        .toList(growable: false);
    final totalCount = _filteredPresets.length + visibleGoogle.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title ??
                    (isRtl ? 'اختر نوع الخط' : 'Choose Font Family'),
                style: AppTypography.sectionTitle(context.textTheme),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppSearchField(
                controller: _searchController,
                hint:
                    widget.searchHint ??
                    (isRtl
                        ? 'ابحث عن أي خط (مثل Cairo, Tajawal, Roboto)...'
                        : 'Search any font (e.g. Cairo, Tajawal, Roboto)...'),
                onChanged: _onSearchChanged,
                onClear: () {
                  _searchController.clear();
                  _applyFilter('');
                },
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: totalCount == 0
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Text(
                      isRtl
                          ? 'لم يتم العثور على خطوط مطابقة'
                          : 'No matching fonts found',
                      style:
                          AppTypography.secondaryBody(
                            context.textTheme,
                          )?.copyWith(
                            color: context.semanticColors.mutedForeground,
                          ),
                    ),
                  ),
                )
              : ListView.separated(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  itemCount: totalCount,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final isPreset = index < _filteredPresets.length;
                    final family = isPreset
                        ? _filteredPresets[index]
                        : visibleGoogle[index - _filteredPresets.length];
                    final isSelected =
                        family.toLowerCase() == widget.selected.toLowerCase();

                    return _FontOptionTile(
                      family: family,
                      isPreset: isPreset,
                      isSelected: isSelected,
                      isRtl: isRtl,
                      colorScheme: colorScheme,
                      onTap: () => Navigator.of(context).pop(family),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _FontOptionTile extends StatelessWidget {
  const _FontOptionTile({
    required this.family,
    required this.isPreset,
    required this.isSelected,
    required this.isRtl,
    required this.colorScheme,
    required this.onTap,
  });

  final String family;
  final bool isPreset;
  final bool isSelected;
  final bool isRtl;
  final ColorScheme colorScheme;
  final VoidCallback onTap;

  TextStyle? _previewStyle(BuildContext context) {
    final baseStyle = AppTypography.secondaryBody(context.textTheme)?.copyWith(
      color: context.semanticColors.mutedForeground,
    );
    if (isPreset) {
      return baseStyle;
    }
    try {
      return GoogleFonts.getFont(
        family,
        textStyle: baseStyle,
      );
    } on Exception {
      return baseStyle;
    }
  }

  @override
  Widget build(BuildContext context) {
    final badgeLabel = isPreset
        ? (isRtl ? 'مدمج · سريع' : 'Built-in · Fast')
        : 'Google Fonts';

    return Material(
      color: isSelected
          ? colorScheme.primaryContainer.withValues(alpha: 0.45)
          : colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm + 2,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: isSelected
                  ? colorScheme.primary
                  : colorScheme.outlineVariant.withValues(alpha: 0.45),
              width: isSelected
                  ? AppBorderWidth.emphasized
                  : AppBorderWidth.hairline,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            family,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                AppTypography.cardTitle(
                                  context.textTheme,
                                )?.copyWith(
                                  color: isSelected
                                      ? colorScheme.primary
                                      : colorScheme.onSurface,
                                ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isPreset
                                ? colorScheme.secondaryContainer.withValues(
                                    alpha: 0.7,
                                  )
                                : colorScheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                          child: Text(
                            badgeLabel,
                            style:
                                AppTypography.caption(
                                  context.textTheme,
                                )?.copyWith(
                                  color: isPreset
                                      ? colorScheme.onSecondaryContainer
                                      : context.semanticColors.mutedForeground,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isRtl
                          ? 'أبجد هوز · تجربة الطباعة 123'
                          : 'Abc Xyz · Print Preview 123',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _previewStyle(context),
                    ),
                  ],
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: AppSpacing.sm),
                FaIcon(
                  FontAwesomeIcons.circleCheck,
                  size: 18,
                  color: colorScheme.primary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
