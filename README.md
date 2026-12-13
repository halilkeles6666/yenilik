# Vaka #6: Ödeme API'si — log ayrıntı düzeyi (Jev + kara kutu)

| | |
|---|---|
| **Problem** | Üretimde log düzeyi sabit. DEBUG açıkken her şey yazılıyor: disk ve fatura büyüyor, uygulama yavaşlıyor. WARN'a çekilince olay anında kök nedeni gösteren satırlar hiç yazılmamış oluyor. |
| **Kim acı çekiyor?** | Gece olaya bakan nöbetçi mühendis (kök nedeni bulamıyor) ve log faturasını ödeyen ekip |
| **↑ İyileşen** | Gözlemlenebilirlik: **teşhis edilebilen olay oranı (%)** ve kritik satır korunma oranı (%) |
| **↓ Bozulan** | **Disk (KB / 20 000 satır)**, **maliyet ($/ay)**, **performans: yazma süresi (ms)** |
| **TRIZ** | **#15 Dinamiklik + koşulda ayırma:** ayrıntı düzeyi sabit değil. Tanılama satırları bellekteki bir halkada bekliyor ve **yalnızca hata anında** diske dökülüyor (uçak kara kutusu). Ayrıca **#10 Ön eylem:** Jev her satıra değil, her log *şablonuna* bir kez karar veriyor. |
| **Jev karar noktası** | *"Bu log satırı türü üretimde nasıl ele alınmalı?"* → **[Kritik, Tanılama, Gürültü, Hiçbiri]**. Hiçbiri, emin değil (< %50) veya ağ hatası durumunda sınıf uydurulmaz, satır olduğu gibi yazılır. |

### Öncesi / sonrası ölçüm (5 koşu, her koşu 20 000 satır + 12 gömülü olay)

<!-- OLCUM:BASLA -->
_Son ölçüm: 2026-12-13 22:26 · `ruby log_ornekleyici.rb --readme` · model: jev-latest · 5 koşu (tohum 1, 2, 3, 4, 5)_

| Ölçüm (5 koşu ort. ± std) | Önce: sabit DEBUG | Önce: sabit WARN | Sonra: Jev + kara kutu |
|---|---|---|---|
| ↑ Gözlemlenebilirlik: teşhis edilen olay (%) | 100 ± 0 | 0 ± 0 | 92 ± 8 |
| ↑ Kritik satır korunma (%) | 100 ± 0 | 98 ± 0 | 100 ± 0 |
| ↓ Disk (KB / 20054 satır) | 859.4 ± 2.3 | 3.7 ± 0.2 | 210.9 ± 17.1 |
| ↓ Maliyet ($/ay, varsayım: 2000 satır/sn) | 106.0 ± 0.3 | 0.5 ± 0.0 | 26.0 ± 2.1 |
| ↓ Performans: yazma süresi (ms) | 16.0 ± 1.4 | 2.3 ± 0.3 | 8.2 ± 0.3 |
| Jev karar süresi (ms, ort.) | — | — | 166 |

<details><summary>Koşu koşu ayrıntı</summary>

| Koşu (tohum) | Politika | Teşhis | Kritik korunan | Disk (KB) | $/ay | Yazma (ms) |
|---|---|---|---|---|---|---|
| 1 | Önce: sabit DEBUG | 12/12 | %100 | 859.9 | 106.0 | 13.7 |
| 1 | Önce: sabit WARN | 0/12 | %98 | 3.8 | 0.5 | 1.8 |
| 1 | Sonra: Jev + kara kutu | 10/12 | %100 | 209.9 | 25.9 | 7.7 |
| 2 | Önce: sabit DEBUG | 12/12 | %100 | 856.5 | 105.7 | 17.5 |
| 2 | Önce: sabit WARN | 0/12 | %98 | 3.6 | 0.4 | 2.5 |
| 2 | Sonra: Jev + kara kutu | 12/12 | %100 | 188.6 | 23.3 | 8.1 |
| 3 | Önce: sabit DEBUG | 12/12 | %100 | 858.3 | 105.9 | 16.9 |
| 3 | Önce: sabit WARN | 0/12 | %98 | 3.5 | 0.4 | 2.6 |
| 3 | Sonra: Jev + kara kutu | 12/12 | %100 | 229.6 | 28.3 | 8.4 |
| 4 | Önce: sabit DEBUG | 12/12 | %100 | 859.3 | 106.0 | 15.8 |
| 4 | Önce: sabit WARN | 0/12 | %98 | 4.0 | 0.5 | 2.5 |
| 4 | Sonra: Jev + kara kutu | 10/12 | %100 | 225.7 | 27.8 | 8.6 |
| 5 | Önce: sabit DEBUG | 12/12 | %100 | 862.8 | 106.5 | 16.0 |
| 5 | Önce: sabit WARN | 0/12 | %98 | 3.4 | 0.4 | 2.1 |
| 5 | Sonra: Jev + kara kutu | 11/12 | %100 | 200.7 | 24.8 | 8.1 |

</details>

Jev: 18/20 şablon doğru · Hiçbiri/düşük güven: `ham_dokum`
<!-- OLCUM:BITIR -->

**Bulgular (13 Aralık 2026, gerçek Jev ile):**
- **Çelişki kırıldı ama bedavaya değil.** Kara kutu, DEBUG'a göre diski ve maliyeti ~%75 azalttı ve kritik satırların %100'ünü korudu. Teşhis oranı %100'den %92'ye indi.
- **Kaybolan %8'in tamamı tek bir senaryodan geliyor.** Olay türüne göre (5 koşu): DB havuzu 15/15, banka 504 15/15, yavaş sorgu 10/10, yanlış config 10/10, **uzak kök neden 5/10**. Kök neden 400 satırlık tamponun dışında kaldığında kaçıyor. Yakalanan 5'i ise araya giren başka bir hata tamponu boşalttığı için kurtuldu.
- **Jev 20 şablonun 18'ini doğru sınıfladı.** `onbellek_iska` satırına "gürültü" dedi (beklenen: tanılama). Bu satır hiçbir olayın kök nedeni olmadığı için teşhisi etkilemedi. Anlamsız `etiketsiz` satırına ise %71 güvenle "gürültü" dedi (beklenen: Hiçbiri); bu yüzden 5 koşuda 353 anlamsız satır atıldı. Bunlar bilgi taşımadığı için zararı yok, ama Jev'in "Hiçbiri"yi az kullandığını gösteriyor.
- **Fail-closed çalıştı.** `ham_dokum` (anlamsız hex dökümü) için Jev %43 ile kararsız kaldı. Program sınıf uydurmadı ve satırı olduğu gibi yazdı.
- **WARN gerçekten kör:** 60 olayın hiçbirinin kök nedeni diske yazılmadı (teşhis %0).

### Çalıştırma

```powershell
$env:TYPESAFE_API_KEY="..."            # bash: export TYPESAFE_API_KEY=...   (koda/git'e girmez)
ruby log_ornekleyici.rb                # canlı Jev kararları (ms) + 5 koşu önce/sonra ölçümü + rozetler
ruby log_ornekleyici.rb --readme       # aynı ölçüm, yukarıdaki tabloyu günceller
ruby log_ornekleyici.rb oyun           # sen vs Jev: 8 şablonu sen sınıflandır, politikan simülasyonda yarışsın
rake test                              # ağa çıkmayan Minitest (sahte Jev)
```

### Yapamadıklarım

- **Gerçek üretim logu yok.** Log akışı sentetik: 20 şablon, tohumlu üretici, her koşuda kök nedeni bilinen 12 olay. Gerçek bir sistemin loguyla ölçmedim.
- **Teşhis ölçütü basit.** Bir olayı "teşhis edilebilir" saymak için hata satırının ve en az bir kök neden satırının diskte olması yetiyor. Bir insanın kök nedeni gerçekten bulup bulmadığını ölçmedim.
- **Uzak kök neden kaçabiliyor.** Kök neden tampondan (400 tanılama satırı) daha önce yazıldıysa kara kutu onu kaçırabiliyor. Bu bilinçli bir senaryo; tamponu büyütmek de yeni bir çelişki (bellek). Tamponun RAM maliyetini ölçmedim.
- **Maliyet bir tahmin.** Log hızı bir varsayım (2 000 satır/sn). Sadece CloudWatch'ın alım (ingest) fiyatını kullandım; depolama, sorgu ve sıkıştırma hesaba katılmadı.
- **Şablon çıkarma yok.** Simülasyon her satırın hangi şablondan geldiğini biliyor. Gerçek loglarda satırı şablona çevirmek (log parsing) ayrı bir iş ve yapılmadı. Kararı olmayan yeni bir şablon gelirse satır güvenli tarafta kalıyor (yazılıyor), ama çalışma anında Jev'e yeniden sorulmuyor.
- **Yazma süresi tek makinede, Ruby içinden ölçüldü.** İşletim sisteminin disk önbelleği sonuçları etkileyebilir. Uygulamanın uçtan uca gecikmesini ölçmedim.
- **Jev doğruluğu 20 şablonla sınırlı.** Olasılıkların kalibrasyonunu ayrıca ölçmedim.

---

## Nasıl çalışıyor?

```
Ödeme API'si (sentetik)                      Jev (System 1)
 └─ log satırı ──► şablon kodu ──► sınıf tablosu ◄── 20 şablon × 1 karar (canlı ms)
                                    │
     ┌──────────────┬───────────────┼───────────────────┬─────────────────────┐
  Kritik        Gürültü          Tanılama            Hiçbiri / emin değil   ERROR (emniyet kemeri)
  → diske       → atılır         → bellekte halka    → olduğu gibi diske    → tamponu diske döker,
                                   (400 satır)         (uydurma yok)          40 satır "ayrıntı açık"
```

**Üç politika, aynı veri.** Her koşuda aynı tohumla üretilen log akışı üç politikadan geçiyor ve her biri gerçekten diske yazıyor:

| Politika | Ne yapar? | Beklenen |
|---|---|---|
| Önce: sabit DEBUG | Her satırı yazar | Teşhis yüksek, disk/maliyet/süre yüksek |
| Önce: sabit WARN | Yalnızca WARN ve ERROR'u yazar | Disk düşük, ama kök neden (DEBUG/INFO) kaybolur |
| Sonra: Jev + kara kutu | Jev sınıfına göre yazar; tanılamayı hata anına kadar bellekte tutar | İkisinin iyi tarafı |

**Gömülü olaylar** (`lib/log_vaka/uretici.rb`):

| Olay | Kök neden satırı | Nerede? |
|---|---|---|
| DB havuzu doldu | `db pool stats ... waiting=37` (DEBUG) | Aynı istekte |
| Banka 504, yeniden denemeler tükendi | `bank-api responded status=504` (DEBUG) | Aynı istekte |
| Yavaş sorgu | `query took 4800ms` (DEBUG) | Aynı istekte |
| Yanlış timeout ayarı | `config reloaded: payment.timeout_ms=50` (INFO) | ~120 istek önce |
| Uzak kök neden | `bank-api responded status=503` (DEBUG) | ~400 istek önce (tampon dışı) |

**TRIZ gerekçesi.** Çelişki fiziksel bir çelişki: ayrıntı *hem olmalı* (olay anında kök neden lazım) *hem olmamalı* (her an yazılırsa disk ve fatura büyür). Altshuller'in ayırma ilkesi şunu söylüyor: iki gereksinimi aynı anda değil, **farklı koşullarda** karşıla. Kara kutuda ayrıntı her zaman *üretiliyor* ama yalnızca *hata koşulunda* kalıcı hale geliyor. Düzey de sabit değil, çalışma anında değişiyor: hata olunca açılıyor, pencere bitince kapanıyor (#15 Dinamiklik). Bu, sınıftaki "ani frende kilitlenen emniyet kemeri" örneğinin log karşılığı.

**Jev neden burada?** Hangi satırın kritik, hangisinin gürültü olduğu kuralla yazılmadı; Jev, `data/vaka.yml` dosyasındaki kapalı seçenek kümesinden olasılıkla seçiyor. Satır başına sormak 20 000 çağrı demek olurdu. Şablon başına bir kez sorup sonucu tabloya yazmak (#10 Ön eylem) bunu ~20 çağrıya indiriyor. Karar süresi (ms) her şablonda canlı gösteriliyor.

**Fail-closed.** Jev "Hiçbiri" derse, en güçlü seçenek %50'nin altında kalırsa veya ağ hatası olursa program sınıf uydurmuyor; satır olduğu gibi yazılıyor (bilgi kaybetmek yerine disk harcanıyor). ERROR satırları, Jev ne derse desin hiçbir zaman atılmıyor.

**Maliyet kaynağı.** Amazon CloudWatch'ta uygulama ve özel log alımı GB başına $0.50 (US East, N. Virginia): [CloudWatch pricing](https://aws.amazon.com/cloudwatch/omni/pricing/). Log hızı (2 000 satır/sn) bir varsayım; `data/vaka.yml` dosyasından değiştirilebilir.

## Oyun: sen vs Jev

`ruby log_ornekleyici.rb oyun` komutu 8 log şablonunu sana sorar; sen düşünürken Jev aynı şablona arka planda (Thread) karar verir. Karnede:

- **Ceza:** Jev'in dağılımında kaçıncı sıradaki seçeneği seçtiğine göre ceza puanı alırsın. Jev emin değilse veya Hiçbiri dediyse ceza yok.
- **Yarış:** Senin etiketlerinle kurulan kara kutu, Jev'inkiyle 5 koşuda yarışır (teşhis %, kritik satır korunma %, KB, $/ay).
- **Rozetler:** Kritik Kaçıran (önce bu kontrol edilir: güvenlik/config uyarısı kaybolduysa disk tasarrufu sayılmaz) · Jev'i Geçtin · Cimri Pilot · Jev'in İkizi · Kör Pilot · Disk Canavarı
- **Örnek:** Her şeye "Tanılama" diyen oyuncu teşhiste Jev'le aynı (%92) kaldı ve %5 daha az disk kullandı, ama kritik satırların yalnızca %39'unu korudu (5 koşuda 264 dolandırıcılık/config/deploy uyarısı kayıp). Bu, çelişkinin oyundaki hali: disk tasarrufu ↔ kritik bilgi kaybı.

## Proje yapısı

```
log_ornekleyici.rb            # giriş: ölçüm / --readme / oyun
data/vaka.yml                 # Jev seçenekleri (+ Hiçbiri), güven eşiği, tampon, koşu tohumları, maliyet (kaynaklı)
data/sablonlar.yml            # 20 log şablonu (gercek etiketi yalnızca değerlendirme için, Jev'e gitmez)
lib/log_vaka/veri.rb          # YAML.safe_load_file + Data.define
lib/log_vaka/uretici.rb       # tohumlu sentetik log akışı + gömülü olaylar
lib/log_vaka/siniflandirici.rb# Jev kararı: ayrıştırma, Hiçbiri, düşük güven, hata (pattern matching)
lib/log_vaka/politikalar.rb   # Önce: HepsiniYaz, SabitSeviye · Sonra: KaraKutu
lib/log_vaka/olcum.rb         # gerçek dosyaya yazma, KB, ms (CLOCK_MONOTONIC), teşhis, $/ay, ort ± std
lib/log_vaka/rapor.rb         # tablolar, Jev karnesi, rozetler
lib/log_vaka/uygulama.rb      # CLI akışları (ölçüm, oyun, README güncelleme)
lib/yenilik/                  # önceki ödevden: Jev istemcisi (Net::HTTP + JSON), Karar, Renk (#24 Aracı)
test/log_vaka_test.rb         # ağsız: karar ayrıştırma, Hiçbiri, kara kutu mantığı, ölçüm, oyun
```

**Önceki ödev** (7 Aralık, genel TRIZ akışı): [docs/onceki_odev_yenilik_algoritmasi.md](docs/onceki_odev_yenilik_algoritmasi.md). Kodu (`ruby yenilik.rb`) ve testleri hâlâ çalışıyor.

**Kaynaklar:** K. Rea, *TRIZ and Software — 40 Principle Analogies*, TRIZ Journal, 2001 ([Bölüm 1](https://metodolog.ru/triz-journal/archives/2001/09/e/index.htm), [Bölüm 2](https://metodolog.ru/triz-journal/archives/2001/11/e/index.htm)) · Jev Choice API: [docs.typesafe.ai](https://docs.typesafe.ai/primitives/choice) · Jev + TRIZ fikri: YZM379, Dr. Nurettin ŞENYER
