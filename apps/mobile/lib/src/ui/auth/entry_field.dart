// MOTION: ТОБ — the light crosses the box of a code once, when the server has
// taken it.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../theme.dart';
import '../motion_primitives.dart';

/// Refuses every change while [locked] says so, and keeps the keyboard up.
class LockedWhile extends TextInputFormatter {
  LockedWhile(this.locked);

  final bool Function() locked;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue before, TextEditingValue after) =>
      locked() ? before : after;
}

/// The box of an address or a code, as the shared field draws it, with what
/// sign-in needs beyond it: no correction, large figures for a code, a label
/// that can be heard without being seen, and a closed look for a dead code.
class EntryField extends StatefulWidget {
  const EntryField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.label,
    this.showLabel = true,
    this.placeholder,
    this.foot,
    this.error,
    this.code = false,
    this.dead = false,
    this.passed = false,
    this.keyboard,
    this.capitals = TextCapitalization.none,
    this.autofill,
    this.formatters,
    this.action,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final bool showLabel;
  final String? placeholder;

  /// What one should know, under the box. An [error] takes its place.
  final String? foot;
  final String? error;

  /// Large letters, set apart, so that they can be read back aloud.
  final bool code;

  /// Nothing more can be written here: still readable.
  final bool dead;

  /// Turns true once, when the server has taken what was written.
  final bool passed;

  final TextInputType? keyboard;
  final TextCapitalization capitals;
  final Iterable<String>? autofill;
  final List<TextInputFormatter>? formatters;
  final TextInputAction? action;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;

  static const double _least = 52;
  static const double _corner = 14;

  @override
  State<EntryField> createState() => _EntryFieldState();
}

class _EntryFieldState extends State<EntryField> {
  @override
  void didUpdateWidget(EntryField old) {
    super.didUpdateWidget(old);
    final error = widget.error;
    if (error != null && error != old.error) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        error,
        Directionality.of(context),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final wrong = widget.error != null;
    final note = widget.error ?? widget.foot;
    final style = (widget.code ? SakinaType.code : SakinaType.body)
        .copyWith(color: widget.dead ? palette.inkOff : palette.ink);

    final writing = Semantics(
      label: widget.label,
      hint: note,
      validationResult: wrong
          ? SemanticsValidationResult.invalid
          : SemanticsValidationResult.none,
      child: TextField(
        controller: widget.controller,
        focusNode: widget.focusNode,
        enabled: !widget.dead,
        autofocus: !widget.dead,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: widget.keyboard,
        textCapitalization: widget.capitals,
        autofillHints: widget.dead ? null : widget.autofill,
        inputFormatters: widget.formatters,
        textInputAction: widget.action,
        style: style,
        onChanged: widget.onChanged,
        // The keyboard stays up: the page says what happens next.
        onEditingComplete: widget.onSubmitted,
        decoration: InputDecoration(
          isCollapsed: true,
          filled: false,
          constraints: const BoxConstraints(),
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          hintText: widget.placeholder,
          hintStyle: style.copyWith(color: palette.ink2),
          hintMaxLines: 1,
        ),
      ),
    );

    final box = Semantics(
      container: true,
      child: ListenableBuilder(
        listenable: widget.focusNode,
        builder: (context, child) => DecoratedBox(
          decoration: BoxDecoration(
            color: widget.dead ? palette.bar : palette.field,
            borderRadius: BorderRadius.circular(EntryField._corner),
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(EntryField._corner),
              border: !widget.dead && (wrong || widget.focusNode.hasFocus)
                  ? Border.all(
                      width: SakinaFocusRing.width,
                      color: wrong ? palette.loss : palette.accent,
                    )
                  : null,
            ),
            child: child,
          ),
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: widget.dead ? null : widget.focusNode.requestFocus,
          child: ConstrainedBox(
            // The box grows with the letters in it.
            constraints: BoxConstraints(
              minHeight: math.max(
                EntryField._least,
                MediaQuery.textScalerOf(context).scale(40),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: EntryField._corner,
                vertical: SakinaSpace.x4,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                heightFactor: 1,
                child: writing,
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
        if (widget.showLabel) ...[
          ExcludeSemantics(
            child: Text(
              widget.label,
              style: SakinaType.label.copyWith(color: palette.ink2),
            ),
          ),
          const SizedBox(height: SakinaSpace.x4),
        ],
        widget.code
            ? LightPass(
                passed: widget.passed,
                borderRadius: EntryField._corner,
                ground: LightGround.page,
                child: box,
              )
            : box,
        if (note != null) ...[
          const SizedBox(height: SakinaSpace.x4),
          if (wrong)
            Semantics(
              liveRegion: true,
              child: Text(
                note,
                style: SakinaType.sub.copyWith(color: palette.lossInk),
              ),
            )
          else
            ExcludeSemantics(
              child: Text(note, style: SakinaType.sub.copyWith(color: palette.ink2)),
            ),
        ],
      ],
    );
  }
}
