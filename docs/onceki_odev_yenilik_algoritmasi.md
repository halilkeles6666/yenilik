# (Önceki ödev, 7 Aralık) Yazılım Mühendisliği için Yenilik Algoritması — TRIZ × System 1 (TypeSafe Jev)

Terminalde çalışan Ruby 3.4 CLI. Kullanıcı bir yazılım mühendisliği niyeti/problemi girer; her adımda **kendi seçimini** yaparken
**TypeSafe Jev** (System 1 karar modeli) **aynı sabit seçenek kümesinden, paralelde** kalibreli olasılık dağılımıyla seçer.
Sonunda iki taraf bir **karnede** karşılaştırılır: olasılık tabanlı puan/ceza, seviye, rozet ve **canlı ms ölçümü**.

```
Adım 1  Niyet / problem girişi (hazır senaryo veya serbest metin)
Adım 2  İyileştirilecek problem           → Sen vs. Jev (paralel, kör)
Adım 3  Bozulan parametre (TRIZ çelişkisi) → Sen vs. Jev
        TRIZ çözüm adayları (çelişki matrisinden) → Sen vs. Jev
Adım 4  Karne: olasılıklar, ceza, seviye, rozet, Jev ms vs. LLM 5–11 sn
```

## Kurulum ve çalıştırma

Ruby 3.4 (`.ruby-version`), sadece standart kütüphane (net/http, uri, json, minitest). Gem kurulumu gerekmez.

```powershell
# Windows PowerShell
$env:TYPESAFE_API_KEY="..."   # console.typesafe.ai/keys — koda ve git'e ASLA yazılmaz
ruby yenilik.rb
rake test
```

```bash
# macOS / Linux
export TYPESAFE_API_KEY=...
ruby yenilik.rb
rake test        # veya: ruby -Ilib -Itest -e 'Dir["test/*_test.rb"].each { |f| require_relative f }'
```

> Program `.env` dosyası okumaz; anahtar yalnızca ortam değişkeninden (`ENV.fetch`) gelir. `.env.example` sadece hangi değişkenlerin olduğunu gösterir, `.env` ise `.gitignore` içindedir.
> Ağ hatası, 401 vb. durumda program rastgele cevap üretmez: o adım "Model cevap veremedi — fail-closed (sebep)" olarak işaretlenir ve puanlanmaz.

| Ortam değişkeni | Zorunlu | Varsayılan | Açıklama |
|---|---|---|---|
| `TYPESAFE_API_KEY` | evet | — | `ENV.fetch` ile okunur; yoksa program sahte cevap üretmeden çıkar |
| `JEV_API_URL` | hayır | `https://api.typesafe.ai/v1/systemone` | OpenRouter için: `https://openrouter.ai/api/v1/systemone` |
| `JEV_MODEL` | hayır | `jev-latest` | OpenRouter için: `typesafe/jev-1.14` |
| `NO_COLOR` | hayır | — | Renkli çıktıyı kapatır |

İstek şekli TypeSafe'in Choice dokümanını izler: `POST /v1/systemone`, gövde `{ model, state, questions: { karar: { type: "choice", instructions, criteria: { secenek => tanim } } } }`,
yanıttan `answers.karar.probabilities` ve `confidence` okunur ([Choice primitive](https://docs.typesafe.ai/primitives/choice), [Quickstart](https://docs.typesafe.ai/introduction/quickstart)).

## 1) Araştırma: Fortune 500 + TypeSafe Jev kullanım senaryosu

### Şirket: **Workday** (Fortune 500) — Sana / "Workday Home" dinamik arayüzü

- **Fortune 500 mi?** Evet. Workday 2024'te Fortune 500 listesine ilk kez girdi ([Fortune, 5 Haz 2024](https://fortune.com/2024/06/05/fortune-500-workday-hr-software-company-debut/); [Workday blog](https://blog.workday.com/en-us/workday-hits-new-milestone-conversation-with-carl-eschenbach.html); [Fortune şirket profili](https://fortune.com/company/workday/fortune500/)).
- **Ne duyuruldu?** 13 Ekim 2026'da Workday, yapay zekâ asistanı Sana'yı yeni Workday ana ekranı yaptı; resmi basın bülteni bu dinamik deneyimin **TypeSafe AI'ın Jev modeliyle** çalıştığını açıkça yazıyor ([Workday Newsroom, 13 Eki 2026](https://newsroom.workday.com/2026-10-13-Sana-Is-the-New-Workday-Home-A-Dynamic-Agentic-Experience-Built-to-Finish-the-Work,-Not-Just-Answer-Questions)).
- **Hangi problemi çözüyor?** Çalışan yazdıkça ekranın o anki niyete göre kurulması. Örnek: maaş sorusunda tutarı tıklamayla açılan bir bordro kartı, izin talebinde tarih seçici geliyor ve formun geri kalanını Sana dolduruyor. Jev bunu, Workday'in **önceden tasarlayıp verdiği UI bileşenleri** arasından seçim yaparak yapıyor; ekrana yalnızca Workday'in tasarım sistemindeki bileşenler gelebiliyor ([The New Stack](https://thenewstack.io/workday-is-using-typesafes-jev-to-build-user-interfaces-on-the-fly/)). Workday'in baş yapay zekâ sorumlusu (chief AI officer) Joel Hellermark'a göre her tuş vuruşunda bir karar modeli uygun bileşenleri seçiyor ([iTWire](https://itwire.com/business-it-news/data/workdays-joel-hellermark-on-jev-meta-work-and-why-ai-agents-need-deterministic-guardrails)).
- **Neden LLM değil de Jev?**
  1. **Hız:** Hellermark, arayüzün tamamını bir modele üretken (generative) şekilde ürettirmenin yavaş olduğunu, hazır bileşenlerden seçmenin ise anında olduğunu söylüyor; demoda bordro kartı o daha yazmayı bitirmeden ekrana geldi ([The New Stack](https://thenewstack.io/workday-is-using-typesafes-jev-to-build-user-interfaces-on-the-fly/)).
  2. **Sınırlı, doğrulanmış çıktı (type-safe):** Jev metin üretmez; tanımlı seçenekler arasından olasılıklı seçim döndürür. Hellermark'a göre bileşenlerden seçen bir sınıflandırma modeli arayüzü anında oluşturabiliyor ve seçim mantığının hiçbir kısmı elle kodlanmadı ([The New Stack](https://thenewstack.io/workday-is-using-typesafes-jev-to-build-user-interfaces-on-the-fly/)). İkincil bir değerlendirme, bordro/muhasebe gibi düzenlemeye tabi alanlarda serbest üretilmiş koda göre bunun öngörülebilirlik sağladığını vurguluyor ([SaaS Brief Daily](https://saasbriefdaily.com/projects/workday-typesafe-jev-ui-integration)).
  3. **Gecikme bütçesi:** TypeSafe, Jev'in uçtan uca yanıt süresini 70–500 ms olarak açıklıyor; aynı yazıda öncü LLM'ler için 3–329 saniye veriliyor ([TypeSafe lansman yazısı](https://typesafe.ai/blog/introducing-system-one-models-and-jev)). Her tuş vuruşunda karar vermek ancak bu hızla mümkün.
- **Bu projeyle bağlantısı:** Workday'de ekran bileşeni seçimi bir *Choice* problemi; bu projede de problem → çelişki → TRIZ çözümü adımları birer Choice sorusu. Jev'e serbest metin yazdırmıyoruz, sabit kümeden olasılık istiyoruz.

### Dikkat edilmesi gerekenler (kaynakçalı, uydurma yok)

- Fortune 500 genel benimseme oranı **satıcı beyanıdır**: TypeSafe "yaklaşık üçte bir" derken, yatırımcı a16z kendi duyurusunda **%25** diyor ([a16z](https://a16z.com/announcement/investing-in-typesafe-ai/); farkı tartışan haber: [Implicator](https://www.implicator.ai/typesafe-ai-raises-870-million-for-jev-as-openai-amazon-and-cloudflare-ship-rivals/)). TypeSafe müşteri isimlerini açıklamıyor. Bu yüzden README'de **ismi birincil kaynakta (Workday Newsroom) geçen** örnek seçildi.
- Bağımsız değerlendirmeler, Jev'in kalibrasyonunun göreve göre değiştiğini gösteriyor: Vals AI'ın testinde beklenen kalibrasyon hatası (ECE) iddia doğrulamada 0,011 iken LegalBench'te 0,108'e çıktı ([Vals AI](https://vals.ai/blogs/independent-evaluation-of-jev); özet: [Magica](https://magica.com/news/vals-ai-jev-claim-verification-legal-reasoning-tradeoff)). Projedeki **fail-closed eşiği** (en güçlü aday < %40 ise puanlama yok, insan incelemesi) bu yüzden var.

## 2) Oyunlaştırma ve puanlama

| Durum | Koşul | Puan | Ceza |
|---|---|---|---|
| Refleks uyumu | Seçimin = modelin 1. adayı | `round(p × 10)` | 0 |
| Sapma | Seçimin modelin k. adayı | `round(p_senin × 10)` | `(k − 1) × 2` (en çok 8) |
| Fail-closed | Model "Diğer/Hiçbiri" diyor **veya** en güçlü aday < %40 **veya** API hatası | 0 | 0 → insan incelemesi uyarısı |
| Bekçi bonusu | Model fail-closed **ve** sen de "Diğer/Hiçbiri" dedin | +5 | 0 |

Fail-closed veya model hatası olan adımlar puanlanmaz ve azami puana da eklenmez (skor haksız yere düşmez).

Ödevdeki örnek birebir test edildi (`test/puanlama_test.rb`): model %80 Önbellekleme, 2. güçlü %15 Paralelleştirme, sen Paralelleştirme → **2 ceza puanı**.

- **Seviye** (toplam / azami): ≥%80 Refleks Ustası, ≥%50 TRIZ Kalfası, ≥%20 TRIZ Çırağı, altı Çaylak Mühendis.
- **Rozetler:** 🎯 Tam Refleks, ⚔ Çelişki Avcısı, 🛡 Fail-Closed Bekçisi, 🏎 Hız Avcısı (ortalama < 500 ms).
- **Çoklu tur:** 5 hazır senaryo + serbest niyet; turlar arası genel skor tutulur.
- **Fail-closed akış:** Problem veya çelişkide hem sen hem model "Diğer/Hiçbiri" derse tur tahminle sürdürülmez, durdurulur ve kısmi karne basılır. Sen "Diğer" deyip model eminse akış modelin seçimiyle sürer (ekranda yazar).

### TRIZ çelişki matrisi (yazılım uyarlaması)

5 iyileştirilen problem × 5 kötüleşen parametre = 25 hücre (`lib/yenilik/celiski_matrisi.rb`). Her hücre 3 öncelikli TRIZ ilkesini işaret eder; aday listesi 5 güçlü adaya tamamlanır ve sonuna "Diğer/Hiçbiri" eklenir.
Kullanılan ilkeler: #1 Bölümleme (paralelleştirme, modülerleştirme), #5 Birleştirme (toplu işleme), #10 Ön Eylem (önbellekleme), #11 Önceden Yastıklama (circuit breaker/fallback), #15 Dinamiklik (feature flag), #20 Faydalı Eylemin Sürekliliği (asenkron kuyruk), #23 Geri Besleme (kademeli doğrulama), #24 Aracı (soyutlama), #25 Kendi Kendine Hizmet (otomasyon), #26 Kopyalama (replikasyon).

## 3) Örnek terminal karnesi (gerçek Jev çağrısı)

> 7 Aralık 2026'da Windows PowerShell'de `ruby yenilik.rb` ile gerçek TypeSafe Jev API'sine karşı alınan çıktı (senaryo 1).
> Kullanıcı bilerek modelden farklı seçimler yaptı; ceza mekanizması ve olasılık dağılımı bu yüzden görünür.

```text
════════════════════════════════════════════════════════════════════════════════════════════════════════════
  🧾 YENİLİK KARNESİ — Sen vs. System 1 (Jev)
  Niyet: AI ile günde 10.000 satır kod üretiyoruz, code review darboğaz oldu.
════════════════════════════════════════════════════════════════════════════════════════════════════════════
Adım              │ Model 1. aday              │ Model 2. aday          │ Sen                    │ Süre     │ Net
──────────────────┼────────────────────────────┼────────────────────────┼────────────────────────┼──────────┼──────
Adım 2 (Problem)  │ %84 Geliştirme / Teslim h… │ %9 Diğer / Hiçbiri     │ Güvenilirlik / Hata o… │ 1374 ms  │ -6
Adım 3 (Çelişki)  │ %67 Code review ve teknik… │ %24 Kod karmaşıklığı … │ Dış bağımlılık / Vend… │ 719 ms   │ -8
Adım 3 (Çözüm)    │ %87 Soyutlama / Aracı kat… │ %10 Önceden yastıklam… │ Soyutlama / Aracı kat… │ 709 ms   │ +9
──────────────────┼────────────────────────────┼────────────────────────┼────────────────────────┼──────────┼──────

  Ayrıntı:
  • Adım 2 (Problem): Model %84 Geliştirme / Teslim hızı dedi (2. güçlü: %9 Diğer / Hiçbiri). Sen Güvenilirlik / Hata oranı dedin (model sende %3) → 6 ceza puanı [+0 / -6]
  • Adım 3 (Çelişki): Model %67 Code review ve teknik hakimiyet dedi (2. güçlü: %24 Kod karmaşıklığı / Bakım yükü). Sen Dış bağımlılık / Vendor lock-in dedin (model sende %1) → 8 ceza puanı [+0 / -8]
  • Adım 3 (Çözüm): Model %87 Soyutlama / Aracı katman (TRIZ #24 Aracı) dedi (2. güçlü: %10 Önceden yastıklama (TRIZ #11)). Sen Soyutlama / Aracı katman (TRIZ #24 Aracı) dedin (model sende %87) → Refleks uyumu ✓ [+9 / -0]

  ⏱ Hız ölçümü (canlı, uçtan uca HTTP dahil):
    Jev çağrıları: 1374 ms, 719 ms, 709 ms  → ortalama 934 ms, en yavaş 1374 ms
    Generative LLM (System 2) referansı: 5–11 sn/cevap → bu turda Jev ≈ 5.4×–11.8× daha hızlı.
    Not: Ölçüm ağ gecikmesini içerir; TypeSafe kendi ölçümünü 70–500 ms olarak açıklar.

  Toplam: -5 / 30   Seviye: Çaylak Mühendis 🐣
  Rozetler: —
════════════════════════════════════════════════════════════════════════════════════════════════════════════
📈 Genel (tüm turlar): -5 / 30 — Çaylak Mühendis 🐣
```

**Okuma notu:** İlk çağrı 1374 ms (bağlantı kurulumu dahil), sonraki çağrılar ~710 ms. Ölçüm Türkiye'den uçtan uca HTTP süresidir;
TypeSafe'in açıkladığı 70–500 ms sunucu tarafı aralığından yüksek olması ağ gecikmesinden kaynaklanır. Yine de aynı karar için
5–11 sn süren generative LLM'e göre ≈5–12× daha hızlıdır.

## Proje yapısı

```
yenilik.rb                    # giriş noktası (ENV kontrolü, fail-closed çıkış)
lib/yenilik.rb                # require listesi
lib/yenilik/katalog.rb        # sabit seçenek kümeleri (problem, çelişki, çözüm) + diger_yok
lib/yenilik/celiski_matrisi.rb# TRIZ çelişki matrisi
lib/yenilik/jev_istemcisi.rb  # Net::HTTP + JSON Jev Choice istemcisi, ms ölçümü, enjekte edilebilir taşıyıcı
lib/yenilik/karar.rb          # Karar (Data): olasılıklar, sıralama, süre
lib/yenilik/puanlama.rb       # puan/ceza/seviye/rozet (saf fonksiyonlar)
lib/yenilik/karne.rb          # renkli tablo karne + hız notu
lib/yenilik/oyun.rb           # 4 adımlı akış, Thread ile paralel model çağrısı
lib/yenilik/senaryolar.rb     # hazır senaryolar
test/                         # Minitest — ağsız (fake taşıyıcı / sahte istemci)
```
