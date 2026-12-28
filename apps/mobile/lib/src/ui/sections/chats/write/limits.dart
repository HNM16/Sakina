// What one message holds, counted as the server counts it: in the code units of
// UTF-16, which is what `length` gives (packages/protocol/src/message.ts).
import 'dart:math' as math;

import 'package:flutter/services.dart';

/// The words of a message.
const textLimit = 4096;

/// What is written with a photo, a video or a file.
const captionLimit = 1024;

/// So many before the end the letters left are counted aloud: from 3900 in a
/// message.
const warnBefore = 196;

/// Takes no more than [most] units, and never half of a sign.
class UnitLimit extends TextInputFormatter {
  const UnitLimit(this.most);

  final int most;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.length <= most) return newValue;
    if (oldValue.text.length == most && newValue.selection.isCollapsed) return oldValue;
    var end = most;
    final unit = newValue.text.codeUnitAt(end - 1);
    if (unit >= 0xD800 && unit <= 0xDBFF) end -= 1;
    return TextEditingValue(
      text: newValue.text.substring(0, end),
      selection: TextSelection.collapsed(
        offset: math.min(end, math.max(0, newValue.selection.end)),
      ),
    );
  }
}
