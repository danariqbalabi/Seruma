import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

final rupiahDigits = NumberFormat.decimalPattern('id_ID');
int? parseRupiah(String value) =>
    int.tryParse(value.replaceAll('.', '').trim());

class RupiahInputFormatter extends TextInputFormatter {
  const RupiahInputFormatter();

  static final _nonDigit = RegExp(r'[^0-9]');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!newValue.composing.isCollapsed) return newValue;
    final input = newValue.text;
    final position = newValue.selection.extentOffset.clamp(0, input.length);
    var digits = input.replaceAll(_nonDigit, '');
    var before = input.substring(0, position).replaceAll(_nonDigit, '').length;
    if (digits == oldValue.text.replaceAll(_nonDigit, '') &&
        input.length < oldValue.text.length &&
        oldValue.selection.isCollapsed &&
        newValue.selection.isCollapsed &&
        position < oldValue.selection.extentOffset &&
        before > 0) {
      digits = digits.replaceRange(before - 1, before, '');
      before--;
    }
    if (digits.length > 10) return oldValue;
    if (digits.isEmpty) return TextEditingValue.empty;
    final formatted = rupiahDigits.format(int.parse(digits));
    before = (before - (digits.length - formatted.replaceAll('.', '').length))
        .clamp(0, formatted.length);
    var offset = 0;
    while (offset < formatted.length && before > 0) {
      if (formatted[offset] != '.') before--;
      offset++;
    }
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
