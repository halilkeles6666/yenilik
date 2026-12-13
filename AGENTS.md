# AGENTS.md — Vaka #6: Log ayrıntı düzeyi (Ruby 3.4)

## Komutlar
- Anahtar: PowerShell `$env:TYPESAFE_API_KEY="..."`, bash `export TYPESAFE_API_KEY=...`
- Ölçüm (canlı Jev + 5 koşu önce/sonra): `ruby log_ornekleyici.rb`
- README tablosunu gerçek ölçümle güncelle: `ruby log_ornekleyici.rb --readme`
- Oyun (sen vs Jev): `ruby log_ornekleyici.rb oyun` · seçenekler: `--satir N`, `--kosu K` (README için K ≥ 5)
- Test: `rake test` (ağa çıkmaz; `SahteJev` ve sahte `tasiyici` kullanılır)
- Önceki ödev: `ruby yenilik.rb` (testleri aynı süitte)

## Vaka kuralları
- Tek problem: log ayrıntı düzeyi. Genel bir "TRIZ sihirbazı" EKLEME.
- Çelişki kodda ölçülür: teşhis edilen olay (%), kritik korunma (%), disk (KB), maliyet ($/ay), yazma (ms). Kullanıcıya sorulmaz.
- Jev'in seçenekleri yalnızca `data/vaka.yml` dosyasındadır ve "hicbiri" içermek zorundadır. Olasılıklar yalnızca Jev'den gelir: `rand`, sabit olasılık veya sohbet modeline "yüzde ver" dedirtmek YASAK.
- Jev "Hiçbiri" derse, güven eşiğin altında kalırsa ya da ağ hatası olursa sınıf UYDURULMAZ; satır olduğu gibi yazılır. ERROR satırı hiçbir politikada atılmaz.
- `data/sablonlar.yml` içindeki `gercek` alanı yalnızca değerlendirme içindir; Jev'e gönderilmez.
- README'deki ölçüm tablosu elle yazılmaz; `--readme` ile en az 5 koşudan üretilir.
- Maliyet sayısının kaynağı `data/vaka.yml` dosyasında durur; varsayımlar "VARSAYIM" diye işaretlenir.

## Ruby kuralları (YZM379 cookbook)
- Ruby 3.4 + yalnızca standart kütüphane (net/http, uri, json, yaml, minitest). Yeni gem ekleme.
- API anahtarı `ENV.fetch` + `abort` ile okunur; koda, teste, README'ye veya git geçmişine yazılmaz.
- YAML `YAML.safe_load_file(..., symbolize_names: true)`; `YAML.load` YASAK. Değer nesnesi `Data.define`; `OpenStruct` YASAK.
- Kullanıcı girdisi `Integer(s, 10, exception: false)`; `to_i` YASAK. İlk eşleşme `detect`; sıralama `sort_by` / `max_by`.
- Süre ölçümü `Process.clock_gettime(Process::CLOCK_MONOTONIC, ...)`; `Time.now` farkı YASAK.
- Sessiz nil yerine `fetch` / `dig` / `&.`; bilinmeyen anahtar `KeyError` fırlatmalı.
- **Monkey patch ve `method_missing` YASAK.**
- Ağa çıkan her sınıf bağımlılığını `initialize`'da parametre alır (testte sahte model).
- Politika, ölçüm veya veri değişirse `test/` güncellenir ve `rake test` yeşil olmalıdır.
