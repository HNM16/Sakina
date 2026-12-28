// MOTION: GESTURE — the cross of a search field comes with the first letter, and
// the page moves up under what is wrong with what was written.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../theme.dart';
import 'button.dart';
import 'glass.dart';
import 'icons.dart';

/// A box to write in, with what it is for over it and what is wrong with it
/// under it.
///
/// The whole box answers a finger, not only the line of words in it. The label
/// belongs to the field for a screen reader too, and an error is said the
/// moment it comes.
class SakinaField extends StatefulWidget {
  const SakinaField({
    super.key,
    this.controller,
    this.focusNode,
    this.label,
    this.hint,
    this.prefix,
    this.foot,
    this.error,
    this.maxLength,
    this.lines = 1,
    this.keyboard,
    this.capitals = TextCapitalization.none,
    this.autofill,
    this.formatters,
    this.action,
    this.autofocus = false,
    this.enabled = true,
    this.trailing,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;

  /// What is written here. It stands over the box and stays there.
  final String? label;

  /// An example inside the empty box.
  final String? hint;

  /// What always comes first and is not written: the @ of a username.
  final String? prefix;

  /// What one should know. An [error] takes its place.
  final String? foot;

  /// A sentence about what is wrong, or null.
  final String? error;
  final int? maxLength;

  /// More than one: it is as high as so many and grows to twice that.
  final int lines;
  final TextInputType? keyboard;
  final TextCapitalization capitals;
  final Iterable<String>? autofill;
  final List<TextInputFormatter>? formatters;
  final TextInputAction? action;
  final bool autofocus;
  final bool enabled;
  final Widget? trailing;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  static const double least = 52;
  static const double _side = 14;

  @override
  State<SakinaField> createState() => _SakinaFieldState();
}

class _SakinaFieldState extends State<SakinaField> {
  FocusNode? _own;
  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void didUpdateWidget(SakinaField old) {
    super.didUpdateWidget(old);
    if (widget.error != null && widget.error != old.error) {
      // Said again when it is another one; the first is a live region already.
      SemanticsService.sendAnnouncement(
        View.of(context),
        widget.error!,
        Directionality.of(context),
      );
      // What is wrong stands under the box, where the foot of the page may lie
      // over it.
      if (_focus.hasFocus) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          context.findRenderObject()?.showOnScreen(
                duration: SakinaMotion.duration(context),
                curve: SakinaMotion.settle,
              );
        });
      }
    }
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final many = widget.lines > 1;
    final wrong = widget.error != null;
    final note = widget.error ?? widget.foot;
    final ink = widget.enabled ? palette.ink : palette.inkOff;

    final writing = Semantics(
      // Without words over it the field is called by the words in it, which are
      // gone with the first letter.
      label: widget.label ?? widget.hint,
      hint: note,
      validationResult: wrong
          ? SemanticsValidationResult.invalid
          : SemanticsValidationResult.none,
      child: TextField(
        controller: widget.controller,
        focusNode: _focus,
        enabled: widget.enabled,
        autofocus: widget.autofocus,
        minLines: many ? widget.lines : 1,
        maxLines: many ? widget.lines * 2 : 1,
        keyboardType:
            widget.keyboard ?? (many ? TextInputType.multiline : null),
        textCapitalization: widget.capitals,
        autofillHints: widget.enabled ? widget.autofill : null,
        inputFormatters: [
          ...?widget.formatters,
          if (widget.maxLength != null)
            LengthLimitingTextInputFormatter(widget.maxLength),
        ],
        textInputAction: widget.action,
        style: SakinaType.body.copyWith(color: ink),
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        decoration: widget.label != null || widget.hint == null
            ? _bare(palette, widget.hint)
            : _called(_bare(palette, null), widget.hint!, palette.ink2),
      ),
    );

    // The box is what is written in, for a screen reader as for a finger.
    final box = Semantics(
      container: true,
      child: ListenableBuilder(
        listenable: _focus,
        builder: (context, child) => DecoratedBox(
          decoration: BoxDecoration(
            color: widget.enabled ? palette.field : palette.raised,
            borderRadius: BorderRadius.circular(SakinaField._side),
          ),
          position: DecorationPosition.background,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(SakinaField._side),
              border: wrong || _focus.hasFocus
                  ? Border.all(
                      width: SakinaFocusRing.width,
                      color: wrong ? palette.loss : palette.accent,
                    )
                  : null,
            ),
            position: DecorationPosition.foreground,
            child: child,
          ),
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: widget.enabled ? _focus.requestFocus : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              // The air round a line grows with it.
              minHeight: math.max(
                SakinaField.least,
                MediaQuery.textScalerOf(context).scale(16) * 2.5,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.only(
                left: SakinaField._side,
                right: widget.trailing == null ? SakinaField._side : 0,
              ),
              child: Row(
                children: [
                  if (widget.prefix != null)
                    ExcludeSemantics(
                      child: Text(
                        widget.prefix!,
                        style: SakinaType.body.copyWith(color: palette.ink2),
                      ),
                    ),
                  if (widget.prefix != null)
                    const SizedBox(width: SakinaSpace.x4),
                  Expanded(
                    child: Padding(
                      padding: many
                          ? const EdgeInsets.symmetric(
                              vertical: SakinaField._side)
                          : const EdgeInsets.symmetric(
                              vertical: SakinaSpace.x8),
                      child: writing,
                    ),
                  ),
                  if (widget.trailing != null) widget.trailing!,
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null) ...[
          ExcludeSemantics(
            child: Text(
              widget.label!,
              style: SakinaType.label.copyWith(color: palette.ink2),
            ),
          ),
          const SizedBox(height: SakinaSpace.x4),
        ],
        box,
        if (note != null) ...[
          const SizedBox(height: SakinaSpace.x4),
          ExcludeSemantics(
            excluding: !wrong,
            child: Semantics(
              liveRegion: wrong,
              child: Text(
                note,
                style: SakinaType.sub
                    .copyWith(color: wrong ? palette.lossInk : palette.ink2),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

InputDecoration _bare(SakinaPalette palette, String? hint, {Color? hintInk}) =>
    InputDecoration(
      isCollapsed: true,
      filled: false,
      constraints: const BoxConstraints(),
      contentPadding: EdgeInsets.zero,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
      hintText: hint,
      hintStyle: SakinaType.body.copyWith(color: hintInk ?? palette.ink2),
      hintMaxLines: 1,
      counterText: '',
    );

/// [hint] in an empty field that a screen reader already calls by these words.
InputDecoration _called(InputDecoration bare, String hint, Color ink) => bare.copyWith(
      hint: ExcludeSemantics(
        child: Text(
          hint,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: SakinaType.body.copyWith(color: ink),
        ),
      ),
    );

/// The field one looks for something in.
///
/// It stands in a header. On an iPhone it is a piece of glass there; on Android
/// a box of the bar's own tone. The cross that empties it comes with the first
/// letter.
class SakinaSearchField extends StatefulWidget {
  const SakinaSearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.focusNode,
    this.autofocus = false,
    this.onChanged,
    this.onCleared,
    this.inSheet = false,
  });

  final TextEditingController controller;
  final String hint;

  /// It stands on a sheet, where nothing passes under it: a plain grey box on an
  /// iPhone too.
  final bool inSheet;
  final FocusNode? focusNode;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onCleared;

  static double heightFor(BuildContext context) => isApple(context)
      ? math.max(
          SakinaIconButton.piece,
          MediaQuery.textScalerOf(context).scale(16) * 2,
        )
      : SakinaLayout.tapTarget;

  @override
  State<SakinaSearchField> createState() => _SakinaSearchFieldState();
}

class _SakinaSearchFieldState extends State<SakinaSearchField> {
  FocusNode? _own;
  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  void _clear() {
    widget.controller.clear();
    widget.onChanged?.call('');
    widget.onCleared?.call();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final height = SakinaSearchField.heightFor(context);
    // An iPhone draws it 44 high, and a finger has 48.
    final touch = math.max(height, SakinaLayout.tapTarget);
    final aside = (touch - height) / 2;
    final glass = apple && !widget.inSheet;
    final quiet = glass ? SakinaGlass.quiet(context) : palette.ink2;
    // The box of a sheet grows with its words, one in a header only for them.
    final least = widget.inSheet
        ? math.max(touch, MediaQuery.textScalerOf(context).scale(16) * 2.5 + aside * 2)
        : touch;

    final inside = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _focus.requestFocus,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: least),
        child: Row(
          children: [
            SizedBox(width: glass ? SakinaSpace.x12 : 14),
            Icon(
              SakinaIcons.search,
              size: 24,
              color: glass ? quiet : palette.mountain,
            ),
            const SizedBox(width: SakinaSpace.x8),
            Expanded(
              child: Semantics(
                label: widget.hint,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  autofocus: widget.autofocus,
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  style: SakinaType.body.copyWith(color: palette.ink),
                  onChanged: widget.onChanged,
                  decoration: _called(_bare(palette, null), widget.hint, quiet),
                ),
              ),
            ),
            ValueListenableBuilder(
              valueListenable: widget.controller,
              builder: (context, value, cross) => value.text.isEmpty
                  ? SizedBox(width: apple ? 14 : SakinaSpace.x12)
                  : cross!,
              child: _Cross(onPressed: _clear),
            ),
          ],
        ),
      ),
    );

    final corners = BorderRadius.circular(
      apple ? SakinaIconButton.piece / 2 : SakinaShape.of(context).control,
    );
    return Stack(
      children: [
        Positioned.fill(
          top: aside,
          bottom: aside,
          child: ListenableBuilder(
            listenable: _focus,
            builder: (context, child) => DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: corners,
                border: _focus.hasFocus
                    ? Border.all(
                        width: SakinaFocusRing.width,
                        color: palette.accent,
                      )
                    : null,
              ),
              child: child,
            ),
            child: glass
                ? SakinaGlass(
                    borderRadius: corners,
                    child: const SizedBox.expand(),
                  )
                : CustomPaint(
                    painter: _GroundPainter(
                      field: palette.field,
                      onBar: palette.fieldBar,
                      tone: SakinaBarTone.maybeOf(context),
                      corners: corners,
                    ),
                  ),
          ),
        ),
        Semantics(container: true, child: inside),
      ],
    );
  }
}

/// Tells a field in the header of a page how far the header has taken the tone
/// of a bar, 0 to 1.
class SakinaBarTone extends InheritedWidget {
  const SakinaBarTone({super.key, required this.tone, required super.child});

  final Animation<double> tone;

  static Animation<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SakinaBarTone>()?.tone;

  @override
  bool updateShouldNotify(SakinaBarTone old) => old.tone != tone;
}

class _GroundPainter extends CustomPainter {
  _GroundPainter({
    required this.field,
    required this.onBar,
    required this.tone,
    required this.corners,
  }) : super(repaint: tone);

  final Color field;
  final Color onBar;
  final Animation<double>? tone;
  final BorderRadius corners;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
        corners.toRRect(Offset.zero & size),
        Paint()..color = Color.lerp(field, onBar, tone?.value ?? 0)!,
      );

  @override
  bool shouldRepaint(_GroundPainter old) =>
      old.field != field ||
      old.onBar != onBar ||
      old.tone != tone ||
      old.corners != corners;
}

/// Empties the field. It fades in, and a finger finds it at once.
class _Cross extends StatefulWidget {
  const _Cross({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_Cross> createState() => _CrossState();
}

class _CrossState extends State<_Cross> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_in.isCompleted || _in.isAnimating) return;
    if (SakinaMotion.reduced(context)) {
      _in.value = 1;
    } else {
      _in.animateTo(1,
          duration: SakinaMotion.quick, curve: SakinaMotion.settle);
    }
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final apple = isApple(context);
    final button = SakinaIconButton(
      icon: SakinaIcons.close,
      label: L10n.of(context).t('kit.clear'),
      onPressed: widget.onPressed,
    );
    return FadeTransition(
      opacity: _in,
      child: apple
          ? SakinaPlateScope(plate: SakinaPlate.round, child: button)
          : button,
    );
  }
}
