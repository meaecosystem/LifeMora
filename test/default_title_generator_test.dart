import 'package:flutter_test/flutter_test.dart';
import 'package:lifemora/core/utils/default_title_generator.dart';

void main() {
  group('DefaultTitleGenerator', () {
    test('mengembalikan "Aktivitas 1" jika belum ada judul default sama sekali', () {
      expect(DefaultTitleGenerator.next([]), 'Aktivitas 1');
    });

    test('mengembalikan angka berikutnya jika sudah ada 1 dan 2', () {
      expect(
        DefaultTitleGenerator.next(['Aktivitas 1', 'Aktivitas 2']),
        'Aktivitas 3',
      );
    });

    test('mengisi celah angka yang kosong (bukan selalu menambah di akhir)', () {
      // Ada 1 dan 3, tapi 2 kosong (sudah dihapus) -> harus pakai 2.
      expect(
        DefaultTitleGenerator.next(['Aktivitas 1', 'Aktivitas 3']),
        'Aktivitas 2',
      );
    });

    test('kembali ke 1 jika semua judul default sebelumnya sudah dihapus', () {
      expect(DefaultTitleGenerator.next([]), 'Aktivitas 1');
    });

    test('mengabaikan judul yang tidak mengikuti pola "Aktivitas N"', () {
      expect(
        DefaultTitleGenerator.next(['Belajar Python', 'Aktivitas 1']),
        'Aktivitas 2',
      );
    });

    test('tidak terpengaruh urutan daftar input', () {
      expect(
        DefaultTitleGenerator.next(['Aktivitas 3', 'Aktivitas 1']),
        'Aktivitas 2',
      );
    });
  });
}
