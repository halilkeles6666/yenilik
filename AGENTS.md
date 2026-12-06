# AGENTS.md — Yenilik Algoritması (Ruby 3.4)

## Komutlar
- Çalıştır: önce anahtarı ortam değişkeni yap (PowerShell: `$env:TYPESAFE_API_KEY="..."`, bash: `export TYPESAFE_API_KEY=...`), sonra `ruby yenilik.rb` (yardım: `ruby yenilik.rb --yardim`)
- Test: `rake test` — alternatif: `ruby -Ilib -Itest -e 'Dir["test/*_test.rb"].each { |f| require_relative f }'`
- Testler ağa ÇIKMAZ: `JevIstemcisi`'ne sahte `tasiyici`, `Oyun`'a `SahteIstemci` verilir.

## Kurallar
- Ruby 3.4 + yalnızca standart kütüphane (net/http, uri, json, minitest). Yeni gem ekleme.
- API anahtarı sadece `ENV.fetch("TYPESAFE_API_KEY")` ile okunur. Koda, teste, README'ye veya git geçmişine gerçek anahtar yazma; `.env` git'e girmez.
- Karar modeli yerine `rand`, sabit cevap veya serbest metin üreten chatbot KULLANMA. Model cevap veremezse `Karar.hata` → fail-closed (puanlanmaz, uyarı basılır).
- Sessiz nil tuzaklarına karşı `fetch` / `dig` / `&.` kullan; bilinmeyen anahtar `KeyError` fırlatmalı.
- İç veri Symbol anahtarlı; JSON sınırında (istek/yanıt) String anahtar. Dönüşüm yalnızca `JevIstemcisi` içinde ve sabit kümeye göre filtrelenerek yapılır.
- Enumerable/blok tercih et (`sort_by`, `max_by`, `select`, `to_h`).
- **Monkey patch ve `method_missing` YASAK** (renk için `Renk` sınıfı var, `String`'e dokunma).
- Her seçenek kümesi `Katalog::DIGER_YOK_SECENEGI` ile bitmeli (fail-closed).
- Matris veya puanlama değişirse `test/` güncellenmeli ve `rake test` yeşil olmalı.
