# frozen_string_literal: true

module LogVaka
  # Bir log politikası: her satır için diske yazılacak satırları döndürür (0, 1 veya tampondan birçok satır).
  # Ortak arayüz: #ad, #isle(satir) → [LogSatiri], #bitir → [LogSatiri]

  # ÖNCE-1: Sabit DEBUG — her şey yazılır. Gözlemlenebilirlik tam, disk/maliyet en yüksek.
  class HepsiniYaz
    def ad = "Önce: sabit DEBUG"
    def isle(satir) = [satir]
    def bitir = []
  end

  # ÖNCE-2: Sabit WARN — üretimdeki yaygın ayar. Disk düşük ama kök neden satırları (DEBUG/INFO) kaybolur.
  class SabitSeviye
    def initialize(esik: :WARN) = @esik = SEVIYELER.index(esik)
    def ad = "Önce: sabit #{SEVIYELER[@esik]}"
    def isle(satir) = SEVIYELER.index(satir.seviye) >= @esik ? [satir] : []
    def bitir = []
  end

  # SONRA: Kara kutu (uçak kara kutusu gibi).
  # TRIZ #15 Dinamiklik: ayrıntı düzeyi çalışma anında değişir (hata olunca açılır, pencere bitince kapanır).
  # Koşulda ayırma: tanılama ayrıntısı YALNIZCA hata koşulunda diske gider; normalde bellekteki halkada bekler.
  # Jev kararları (şablon → sınıf) satır anında Hash'ten okunur: ağ çağrısı yok.
  class KaraKutu
    attr_reader :bosaltma_sayisi

    def initialize(siniflar:, tampon_satir:, hata_sonrasi_pencere:)
      @siniflar = siniflar # { sablon_kodu => :kritik | :tanilama | :gurultu | :hicbiri }
      @tampon_boyu = tampon_satir
      @pencere_boyu = hata_sonrasi_pencere
      @tampon = []
      @pencere = 0
      @bosaltma_sayisi = 0
    end

    def ad = "Sonra: Jev + kara kutu"

    def isle(satir)
      # Emniyet kemeri: ERROR asla atılmaz (Jev yanlış sınıflasa bile) ve tamponu boşaltır.
      return hata_ani(satir) if satir.hata?

      case sinif(satir)
      in :kritik | :hicbiri then [satir] # Hiçbiri: sınıf uydurulmaz, kayıp riskine girilmez → olduğu gibi yaz
      in :gurultu then []
      in :tanilama then tanilama(satir)
      end
    end

    def bitir = []

    private

    def sinif(satir) = @siniflar.fetch(satir.sablon) { :hicbiri } # kararı olmayan şablon da güvenli tarafta

    def hata_ani(satir)
      @bosaltma_sayisi += 1
      @pencere = @pencere_boyu
      bosalan = @tampon
      @tampon = []
      bosalan + [satir]
    end

    def tanilama(satir)
      if @pencere.positive?
        @pencere -= 1
        return [satir]
      end

      @tampon << satir
      @tampon.shift if @tampon.size > @tampon_boyu
      []
    end
  end
end
