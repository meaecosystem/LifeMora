import 'package:flutter_test/flutter_test.dart';
import 'package:lifemora/core/utils/title_matcher.dart';

void main() {
  group('TitleMatcher', () {
    test('menganggap sama jika hanya beda besar-kecil huruf', () {
      expect(TitleMatcher.isMatch('Belajar', 'belajar'), isTrue);
      expect(TitleMatcher.isMatch('BELAJAR PYTHON', 'belajar python'), isTrue);
    });

    test('menganggap sama jika hanya beda spasi berlebih di awal/akhir', () {
      expect(TitleMatcher.isMatch('  belajar  ', 'belajar'), isTrue);
    });

    test('menganggap sama jika spasi ganda di tengah dirapikan', () {
      expect(TitleMatcher.isMatch('belajar   python', 'belajar python'),
          isTrue);
    });

    test('TIDAK menganggap sama jika ada perbedaan ejaan (typo)', () {
      // Ini adalah aturan inti yang disepakati: pencocokan sengaja ketat,
      // tanpa toleransi typo/fuzzy. Lihat docs/decisions.md.
      expect(TitleMatcher.isMatch('Belajar', 'Beajar'), isFalse);
    });

    test('TIDAK menganggap sama jika judul berbeda sebagian', () {
      expect(
        TitleMatcher.isMatch('Belajar Python Dasar', 'Belajar Python'),
        isFalse,
      );
    });

    test('findMatch mengembalikan kandidat pertama yang cocok', () {
      final candidates = {
        1: 'Bikin Aplikasi Keuangan',
        2: 'Belajar Python',
        3: 'Olahraga',
      };

      final result = TitleMatcher.findMatch('belajar python', candidates);

      expect(result, isNotNull);
      expect(result!.key, 2);
      expect(result.value, 'Belajar Python');
    });

    test('findMatch mengembalikan null jika tidak ada yang cocok', () {
      final candidates = {
        1: 'Bikin Aplikasi Keuangan',
        2: 'Belajar Python',
      };

      final result = TitleMatcher.findMatch('Belajar Pyhton', candidates);

      expect(result, isNull);
    });
  });
}
