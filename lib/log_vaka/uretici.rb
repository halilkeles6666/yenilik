# frozen_string_literal: true

module LogVaka
  # Üretilen tek log satırı. olay/kok yalnızca ölçüm içindir (log metninde görünmez).
  LogSatiri = Data.define(:id, :seviye, :sablon, :metin, :olay, :kok) do
    def hata? = seviye == :ERROR
  end

  # Gömülen olay (incident): kök neden satırları korunmuşsa "teşhis edilebilir".
  Olay = Data.define(:id, :tur, :aciklama)

  # Ödeme API'si için tohumlu (tekrarlanabilir) sentetik log akışı.
  # Aynı tohum → birebir aynı satırlar; böylece 3 politika aynı veriyle yarışır.
  class Uretici
    OLAY_TURLERI = {
      havuz_tukendi: "DB bağlantı havuzu doldu (kök neden aynı istekte, DEBUG)",
      banka_zaman_asimi: "Banka API'si 504 döndü, yeniden denemeler tükendi (kök neden aynı istekte, DEBUG)",
      yavas_sorgu: "Yavaş SQL sorgusu zaman aşımına yol açtı (kök neden aynı istekte, DEBUG)",
      hatali_config: "Yanlış timeout ayarı yüklendi, dakikalar sonra hatalar başladı (kök neden INFO, çok önce)",
      uzak_kok_neden: "Arka plan işinde banka 503 döndü, hata çok sonra başka istekte çıktı (kök neden DEBUG, çok önce)"
    }.freeze

    def initialize(veri:, tohum:, satir: veri.deger(:olcum, :satir), olay_sayisi: veri.deger(:olcum, :olay))
      @veri = veri
      @rng = Random.new(tohum)
      @hedef_satir = satir
      @olay_sayisi = olay_sayisi
      @olaylar = []
    end

    def satirlar
      @satirlar ||= uret
    end

    def olaylar
      satirlar # olaylar üretimle birlikte oluşur
      @olaylar
    end

    private

    def uret
      istekler = []
      istekler << normal_istek until istekler.sum(&:size) >= @hedef_satir
      olaylari_gom(istekler)
      sayac = 0
      istekler.flatten.map { |t| LogSatiri.new(id: (sayac += 1), **t) }
    end

    # Normal trafik: gürültü ağırlıklı (sağlık kontrolü, statik dosya, kalp atışı), arada ödeme istekleri.
    def normal_istek
      case @rng.rand(100)
      when 0...30 then [satir(:saglik)]
      when 30...50 then [satir(:statik)]
      when 50...62 then [satir(:kalp_atisi), satir(:metrik), satir(:gc)]
      when 62...63 then [satir(:etiketsiz)]
      when 63...64 then [satir(:ham_dokum)]
      when 64...65 then [satir(:dolandiricilik)]
      else odeme_istegi
      end
    end

    def odeme_istegi(banka: { durum: 200 }, ek: [], son: nil)
      satirlar = [satir(:istek_parametre)]
      satirlar << satir(:onbellek_iska) if @rng.rand < 0.4
      satirlar << satir(:db_havuz, bekleyen: 0)
      satirlar << satir(:yavas_sorgu, ms: @rng.rand(2..40))
      satirlar.concat(ek)
      satirlar << satir(:banka_yaniti, **banka)
      satirlar << (son || satir(:istek_bitti, durum: 200))
    end

    def olaylari_gom(istekler)
      turler = OLAY_TURLERI.keys
      # Olaylar akışın %20–%95 arasına yayılır (uzak kök nedenlere geride yer kalsın); konumlar benzersiz.
      aralik = (istekler.size * 0.20).to_i...(istekler.size * 0.95).to_i
      konumlar = aralik.to_a.sample(@olay_sayisi, random: @rng).sort
      @dolu = konumlar.to_h { |k| [k, true] }
      konumlar.each_with_index do |konum, i|
        tur = turler[i % turler.size]
        olay = Olay.new(id: i + 1, tur:, aciklama: OLAY_TURLERI.fetch(tur))
        @olaylar << olay
        gom(istekler, konum, olay)
      end
    end

    # İndeksler hiç kaymaz: ekleme yok, yalnızca normal bir isteğin yerine yazılır.
    def gom(istekler, konum, olay)
      o = olay.id
      hata = satir(:odeme_hatasi, olay: o, sebep: "timeout")
      case olay.tur
      in :havuz_tukendi
        istekler[konum] = odeme_istegi(ek: [satir(:db_havuz, olay: o, kok: true, aktif: 20, bekleyen: 37)], son: hata)
      in :banka_zaman_asimi
        denemeler = (1..3).map { |d| satir(:yeniden_deneme, olay: o, deneme: d) }
        istekler[konum] = odeme_istegi(banka: { durum: 504, ms: 3012, olay: o, kok: true }, ek: denemeler, son: hata)
      in :yavas_sorgu
        istekler[konum] = odeme_istegi(ek: [satir(:yavas_sorgu, olay: o, kok: true, ms: 4800)], son: hata)
      in :hatali_config
        istekler[bos_yer(konum - 120)] = [satir(:config_degisti, olay: o, kok: true, ms: 50)] # ~120 istek önce
        istekler[konum] = odeme_istegi(son: hata)
      in :uzak_kok_neden
        istekler[bos_yer(konum - 400)] = [satir(:banka_yaniti, olay: o, kok: true, durum: 503, ms: 9)] # tampon dışı
        istekler[konum] = odeme_istegi(son: hata)
      end
    end

    def bos_yer(aday)
      aday -= 1 while aday.positive? && @dolu.key?(aday)
      aday = [aday, 0].max
      @dolu[aday] = true
      aday
    end

    def satir(kod, olay: nil, kok: false, **alanlar)
      sablon = @veri.sablon(kod)
      metin = sablon.metin.gsub(/%\{(\w+)\}/) { alanlar.fetch(Regexp.last_match(1).to_sym) { doldur(Regexp.last_match(1).to_sym) } }
      { seviye: sablon.seviye, sablon: kod, metin: "#{sablon.seviye.to_s.ljust(5)} #{metin}", olay:, kok: }
    end

    def doldur(alan)
      case alan
      when :siparis then "ORD-#{@rng.rand(100_000..999_999)}"
      when :sebep then %w[timeout declined].sample(random: @rng)
      when :host then "db-#{@rng.rand(1..3)}"
      when :n then @rng.rand(1..5000)
      when :ms then @rng.rand(1..900)
      when :surum then "v2.#{@rng.rand(1..40)}.0"
      when :kullanici then "u#{@rng.rand(1000..9999)}"
      when :skor then @rng.rand(80..99)
      when :aktif then @rng.rand(1..20)
      when :bekleyen then 0
      when :durum then 200
      when :deneme then 1
      when :tutar then format("%.2f", @rng.rand(10.0..5000.0))
      when :hash, :hex then @rng.bytes(4).unpack1("H*")
      else raise KeyError, "doldurulamayan alan: #{alan}"
      end
    end
  end
end
