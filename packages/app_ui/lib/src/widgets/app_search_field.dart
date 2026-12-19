import 'dart:async';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../app_ui.dart';

/// Search input that shares [AppTextField] styling and exposes a localized
/// clear action without owning any application copy.
class AppSearchField extends StatefulWidget {
  const AppSearchField({
    super.key,
    this.controller,
    this.focusNode,
    this.label,
    this.hint,
    this.clearTooltip,
    this.semanticLabel,
    this.autofocus = false,
    this.enabled = true,
    this.debounceDuration,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? label;
  final String? hint;
  final String? clearTooltip;
  final String? semanticLabel;
  final bool autofocus;
  final bool enabled;
  final Duration? debounceDuration;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  late TextEditingController _controller;
  late bool _ownsController;
  late bool _hasText;
  Timer? _debounceTimer;
  bool _pendingComposingFlush = false;

  bool get _isComposing =>
      _controller.value.composing.isValid &&
      !_controller.value.composing.isCollapsed;

  @override
  void initState() {
    super.initState();
    _setController(widget.controller);
  }

  @override
  void didUpdateWidget(AppSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _cancelDebounce();
      _controller.removeListener(_handleTextChanged);
      if (_ownsController) _controller.dispose();
      _setController(widget.controller);
    } else if (oldWidget.debounceDuration != null &&
        widget.debounceDuration == null) {
      _cancelDebounce();
    }
  }

  void _setController(TextEditingController? external) {
    _ownsController = external == null;
    _controller = external ?? TextEditingController();
    _hasText = _controller.text.isNotEmpty;
    _controller.addListener(_handleTextChanged);
  }

  void _cancelDebounce() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _pendingComposingFlush = false;
  }

  void _scheduleDebounce() {
    _debounceTimer?.cancel();
    _pendingComposingFlush = _isComposing;
    _debounceTimer = Timer(widget.debounceDuration!, () {
      _debounceTimer = null;
      _pendingComposingFlush = false;
      if (mounted) {
        widget.onChanged?.call(_controller.text);
      }
    });
  }

  void _handleTextChanged() {
    final hasText = _controller.text.isNotEmpty;
    if (hasText != _hasText && mounted) {
      setState(() => _hasText = hasText);
    }
    if (widget.debounceDuration != null &&
        _pendingComposingFlush &&
        !_isComposing) {
      _scheduleDebounce();
    }
  }

  void _handleOnChanged(String value) {
    if (widget.debounceDuration == null) {
      widget.onChanged?.call(value);
      return;
    }
    _scheduleDebounce();
  }

  void _handleSubmitted(String value) {
    if (_debounceTimer?.isActive ?? false) {
      _cancelDebounce();
      widget.onChanged?.call(_controller.text);
    }
    widget.onSubmitted?.call(value);
  }

  void _clear() {
    _cancelDebounce();
    _controller.clear();
    widget.onChanged?.call('');
    widget.onClear?.call();
  }

  @override
  void dispose() {
    _cancelDebounce();
    _controller.removeListener(_handleTextChanged);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final field = AppTextField(
      controller: _controller,
      focusNode: widget.focusNode,
      label: widget.label,
      hint: widget.hint,
      prefixIcon: FontAwesomeIcons.magnifyingGlass,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.search,
      onChanged: _handleOnChanged,
      onSubmitted: _handleSubmitted,
      suffix: _hasText
          ? IconButton(
              constraints: const BoxConstraints(
                minWidth: kMinInteractiveDimension,
                minHeight: kMinInteractiveDimension,
              ),
              tooltip:
                  widget.clearTooltip ??
                  MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: widget.enabled ? _clear : null,
              icon: const FaIcon(
                FontAwesomeIcons.xmark,
                size: AppIconSize.md,
              ),
            )
          : null,
    );

    if (widget.semanticLabel == null) {
      return field;
    }
    return Semantics(
      label: widget.semanticLabel,
      child: field,
    );
  }
}
