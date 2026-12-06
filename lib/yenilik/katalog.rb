# frozen_string_literal: true

module Yenilik
  # Sabit seçenek kümeleri. Karar modeli (System 1) SADECE bu kümelerden seçer;
  # serbest metin üretmez. Her kümede fail-closed için :diger_yok vardır.
  module Katalog
    DIGER_YOK = :diger_yok

    Secenek = Data.define(:anahtar, :etiket, :tanim)

    def self.secenek(anahtar, etiket, tanim) = Secenek.new(anahtar:, etiket:, tanim:)

    DIGER_YOK_SECENEGI = secenek(
      DIGER_YOK, "Diğer / Hiçbiri",
      "Listedeki seçeneklerin hiçbiri duruma uymuyor; doğru cevap bu kümede yok."
    )

    # Adım 2 — İyileştirilecek problem (TRIZ: iyileştirilen parametre)
    PROBLEMLER = [
      secenek(:performans, "Performans / Yanıt süresi",
              "Uygulama, sayfa, sorgu veya API yavaş; gecikme (latency) yüksek."),
      secenek(:olceklenebilirlik, "Ölçeklenebilirlik",
              "Kullanıcı veya trafik arttığında sistem çöküyor ya da yük taşıyamıyor."),
      secenek(:gelistirme_hizi, "Geliştirme / Teslim hızı",
              "Özellik teslimi yavaş; AI ile hızlı kod üretmek veya daha sık sürüm çıkarmak isteniyor."),
      secenek(:guvenilirlik, "Güvenilirlik / Hata oranı",
              "Sık hata, kesinti, flaky test, üretimde (production) beklenmedik çökme."),
      secenek(:guvenlik, "Güvenlik",
              "Zafiyet, sızıntı, yetkisiz erişim, gizli anahtar (secret) ifşası riski."),
      DIGER_YOK_SECENEGI
    ].freeze

    # Adım 3a — Çözerken bozulan parametre (TRIZ: kötüleşen parametre / çelişki)
    BOZULANLAR = [
      secenek(:kaynak_maliyeti, "Bellek / Altyapı maliyeti",
              "RAM, CPU, sunucu veya bulut faturası artar."),
      secenek(:karmasiklik, "Kod karmaşıklığı / Bakım yükü",
              "Kod daha karmaşık, okunması ve bakımı zor hale gelir."),
      secenek(:review_darbogazi, "Code review ve teknik hakimiyet",
              "İnceleme kuyruğu büyür, ekip kodu anlamakta ve denetlemekte zorlanır."),
      secenek(:tutarlilik, "Veri tutarlılığı / Doğruluk",
              "Bayat veri, yarış durumu (race condition), tutarsız sonuç riski artar."),
      secenek(:bagimlilik, "Dış bağımlılık / Vendor lock-in",
              "Üçüncü parti kütüphane veya servise bağımlılık ve kilitlenme artar."),
      DIGER_YOK_SECENEGI
    ].freeze

    # Adım 3b — TRIZ ilkesinin yazılım mühendisliği karşılığı
    COZUMLER = [
      secenek(:onbellekleme, "Önbellekleme (TRIZ #10 Ön Eylem)",
              "Sonucu önceden hesapla ve sakla: cache, memoization, CDN, ön hesaplama."),
      secenek(:paralellestirme, "Paralelleştirme (TRIZ #1 Bölümleme)",
              "İşi bağımsız parçalara böl ve eşzamanlı çalıştır: thread, worker, sharding."),
      secenek(:asenkron_kuyruk, "Asenkron kuyruk (TRIZ #20 Faydalı Eylemin Sürekliliği)",
              "Ağır işi kuyruğa at, arka planda sürekli işle: message queue, background job."),
      secenek(:kademeli_dogrulama, "Kademeli doğrulama (TRIZ #23 Geri Besleme)",
              "Katmanlı kontrol: lint → test → System 1 ön-inceleme → insan review; hızlı geri besleme."),
      secenek(:soyutlama, "Soyutlama / Aracı katman (TRIZ #24 Aracı)",
              "Arayüz, adaptör veya gateway ile bağımlılığı ve karmaşıklığı izole et."),
      secenek(:modulerlestirme, "Modülerleştirme (TRIZ #1 Bölümleme)",
              "Sistemi küçük, bağımsız sorumluluklara ayır: modül, servis, bounded context."),
      secenek(:replikasyon, "Replikasyon (TRIZ #26 Kopyalama)",
              "Ucuz kopyalar kullan: read replica, yedek düğüm, staging/sandbox kopyası."),
      secenek(:onceden_yastiklama, "Önceden yastıklama (TRIZ #11)",
              "Hataya önceden hazırlan: circuit breaker, fallback, retry, timeout, rollback planı."),
      secenek(:dinamiklik, "Dinamiklik (TRIZ #15)",
              "Davranışı çalışma anında ayarlanabilir yap: feature flag, config, kademeli açılış."),
      secenek(:toplu_isleme, "Toplu işleme (TRIZ #5 Birleştirme)",
              "Benzer işleri birleştir: batching, bulk insert, istekleri gruplama."),
      secenek(:self_servis, "Kendi kendine hizmet (TRIZ #25)",
              "Sistem kendini denetlesin: otomasyon, policy-as-code, otomatik düzeltme."),
      DIGER_YOK_SECENEGI
    ].freeze

    def self.bul(kume, anahtar)
      kume.find { |s| s.anahtar == anahtar } or raise KeyError, "Bilinmeyen seçenek: #{anahtar.inspect}"
    end

    def self.etiket(kume, anahtar) = bul(kume, anahtar).etiket

    # Jev Choice isteği için criteria: { "anahtar" => "tanım" } (String anahtar — JSON sınırı)
    def self.kriterler(kume) = kume.to_h { |s| [s.anahtar.to_s, "#{s.etiket}: #{s.tanim}"] }
  end
end
