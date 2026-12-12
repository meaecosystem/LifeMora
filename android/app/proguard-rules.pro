# Aturan ProGuard/R8 untuk build release LifeMora.
# Flutter dan plugin yang dipakai (drift/sqlite3) umumnya sudah menyertakan
# aturan konsumen (consumer rules) sendiri, jadi file ini sengaja dibiarkan
# minimal. Tambahkan pengecualian di sini jika ada crash pada build release
# yang berhubungan dengan obfuscation.
