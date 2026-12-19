import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../../core/utils/csv_builder.dart';
import 'export_tables.dart';

/// Menulis [ExportTable] ke format file yang enak dibaca manusia.
class ExportWriters {
  const ExportWriters._();

  /// Satu file CSV (UTF-8 + BOM) untuk satu tabel.
  static Uint8List csv(ExportTable table, {String delimiter = ';'}) {
    final text = CsvBuilder.build(
      table.headers,
      table.rows,
      delimiter: delimiter,
    );
    return Uint8List.fromList(utf8.encode(text));
  }

  /// Satu workbook XLSX; tiap tabel menjadi satu sheet. Header ditebalkan
  /// dan angka ditulis sebagai sel angka (bisa dijumlah/diurutkan).
  static Uint8List xlsx(List<ExportTable> tables) {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();

    for (var t = 0; t < tables.length; t++) {
      final table = tables[t];
      final sheetName = _sheetName(table.name);
      if (t == 0 && defaultSheet != null) {
        excel.rename(defaultSheet, sheetName);
      }
      final sheet = excel[sheetName];

      sheet.appendRow([for (final h in table.headers) TextCellValue(h)]);
      for (var c = 0; c < table.headers.length; c++) {
        final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0),
        );
        cell.cellStyle = CellStyle(bold: true);
        sheet.setColumnWidth(c, _width(table, c));
      }
      for (final row in table.rows) {
        sheet.appendRow([for (final v in row) _cell(v)]);
      }
    }

    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('Gagal membuat file XLSX.');
    }
    return Uint8List.fromList(bytes);
  }

  static CellValue? _cell(Object? value) {
    if (value == null) return null;
    if (value is int) return IntCellValue(value);
    if (value is double) return DoubleCellValue(value);
    return TextCellValue(value.toString());
  }

  /// Lebar kolom kira-kira sesuai isi (dibatasi supaya tidak ekstrem).
  static double _width(ExportTable table, int column) {
    var longest = table.headers[column].length;
    for (final row in table.rows) {
      final length = row[column]?.toString().length ?? 0;
      if (length > longest) longest = length;
    }
    return (longest + 2).clamp(10, 50).toDouble();
  }

  /// Nama sheet Excel: maksimal 31 karakter dan tanpa : \ / ? * [ ].
  static String _sheetName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[:\\/?*\[\]]'), ' ').trim();
    return cleaned.length > 31 ? cleaned.substring(0, 31) : cleaned;
  }
}
