import 'package:flutter_test/flutter_test.dart';
import 'package:lifemora/core/utils/csv_builder.dart';

void main() {
  group('CsvBuilder', () {
    test('diawali BOM, baris CRLF, pemisah sesuai pilihan', () {
      final csv = CsvBuilder.build(
        ['A', 'B'],
        [
          [1, 'x'],
        ],
        delimiter: ';',
      );
      expect(csv, '\uFEFFA;B\r\n1;x\r\n');
    });

    test('nilai dengan pemisah, kutip, atau baris baru dibungkus kutip', () {
      final csv = CsvBuilder.build(
        ['T'],
        [
          ['a,b'],
          ['dia bilang "hai"'],
          ['baris1\nbaris2'],
        ],
      );
      expect(csv, contains('"a,b"'));
      expect(csv, contains('"dia bilang ""hai"""'));
      expect(csv, contains('"baris1\nbaris2"'));
    });

    test('null jadi kosong dan teks berawalan = diberi apostrof', () {
      final csv = CsvBuilder.build(
        ['A', 'B'],
        [
          [null, '=1+1'],
        ],
      );
      expect(csv, contains(",'=1+1"));
      expect(csv, contains('\r\n,'));
    });

    test('angka negatif asli tidak diberi apostrof', () {
      final csv = CsvBuilder.build(
        ['N'],
        [
          [-5],
        ],
      );
      expect(csv, contains('-5'));
      expect(csv, isNot(contains("'-5")));
    });
  });
}
