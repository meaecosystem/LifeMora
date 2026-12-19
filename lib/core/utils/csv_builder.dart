/// Penyusun CSV sederhana yang aman dibuka di Excel/Google Sheets.
///
/// - Nilai yang mengandung pemisah, tanda kutip, atau baris baru dibungkus
///   tanda kutip (tanda kutip di dalamnya digandakan).
/// - Baris diakhiri CRLF (standar CSV).
/// - Diawali BOM UTF-8 supaya huruf non-ASCII terbaca benar di Excel.
class CsvBuilder {
  const CsvBuilder._();

  static const String bom = '\uFEFF';

  /// [delimiter] umumnya ',' atau ';' (Excel berlokal Indonesia biasanya
  /// memakai ';').
  static String build(
    List<String> headers,
    List<List<Object?>> rows, {
    String delimiter = ',',
  }) {
    final buffer = StringBuffer(bom);
    buffer.write(_line(headers, delimiter));
    for (final row in rows) {
      buffer.write(_line(row, delimiter));
    }
    return buffer.toString();
  }

  static String _line(List<Object?> values, String delimiter) =>
      '${values.map((v) => _cell(v, delimiter)).join(delimiter)}\r\n';

  static String _cell(Object? value, String delimiter) {
    if (value == null) return '';
    var text = value.toString();
    // Cegah "formula injection" saat dibuka di spreadsheet: teks yang
    // diawali = + - @ diberi apostrof. Angka negatif asli tidak disentuh.
    if (value is String && text.isNotEmpty && '=+-@'.contains(text[0])) {
      text = "'$text";
    }
    final needsQuote = text.contains(delimiter) ||
        text.contains('"') ||
        text.contains('\n') ||
        text.contains('\r');
    if (!needsQuote) return text;
    return '"${text.replaceAll('"', '""')}"';
  }
}
