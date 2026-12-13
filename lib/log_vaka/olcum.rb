# frozen_string_literal: true

require "tmpdir"

module LogVaka
  # Bir politikanın bir koşudaki ölçümü. Hepsi kodun içinde ölçülür; kullanıcıya sorulmaz.
  KosuSonucu = Data.define(:politika, :tohum, :satir, :yazilan, :bayt, :yazma_ms, :teshis, :olay, :kritik_korunan, :kritik_toplam) do
    def teshis_orani = olay.zero? ? 0.0 : teshis.fdiv(olay)
    def kritik_orani = kritik_toplam.zero? ? 1.0 : kritik_korunan.fdiv(kritik_toplam)
    def kb = bayt / 1024.0
  end

  class Olcum
    SANIYE_AY = 30 * 24 * 3600
    GB = 1024**3

    def initialize(veri:, saat: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond) })
      @veri = veri
      @saat = saat
    end

    # Politikayı satırlara uygular, gerçekten diske yazar, iki parametreyi de ölçer.
    def kos(politika, uretici, tohum:)
      satirlar = uretici.satirlar
      korunan = {}
      yol = File.join(Dir.tmpdir, "log_vaka_#{Process.pid}_#{tohum}_#{politika.class.name.split('::').last}.log")
      basla = @saat.call
      # "wb": Windows metin modu her satıra \r ekler; ikili mod her işletim sisteminde aynı baytı yazar.
      File.open(yol, "wb") do |dosya|
        satirlar.each { |s| politika.isle(s).each { |y| yaz(dosya, y, korunan) } }
        politika.bitir.each { |y| yaz(dosya, y, korunan) }
      end
      yazma_ms = @saat.call - basla
      sonuc(politika, tohum, satirlar, uretici.olaylar, korunan, File.size(yol), yazma_ms)
    ensure
      File.delete(yol) if yol && File.exist?(yol)
    end

    # Bayt → aylık maliyet (varsayılan log hızı ve kaynaklı GB fiyatıyla; bkz. data/vaka.yml).
    def usd_ay(sonuc)
      bayt_satir = sonuc.bayt.fdiv(sonuc.satir)
      gb_ay = bayt_satir * @veri.deger(:maliyet, :satir_per_saniye) * SANIYE_AY / GB
      gb_ay * @veri.deger(:maliyet, :usd_per_gb)
    end

    private

    def yaz(dosya, satir, korunan)
      dosya.write(satir.metin, "\n")
      korunan[satir.id] = true
    end

    def sonuc(politika, tohum, satirlar, olaylar, korunan, bayt, yazma_ms)
      teshis = olaylar.count { |o| teshis_edilir?(o, satirlar, korunan) }
      kritikler = satirlar.select { |s| @veri.sablon(s.sablon).gercek == :kritik }
      KosuSonucu.new(politika: politika.ad, tohum:, satir: satirlar.size, yazilan: korunan.size, bayt:,
                     yazma_ms: yazma_ms.round(1), teshis:, olay: olaylar.size,
                     kritik_korunan: kritikler.count { |s| korunan.key?(s.id) }, kritik_toplam: kritikler.size)
    end

    # Teşhis = hata satırı VE en az bir kök neden satırı diskte. Ölçüt üreticinin bildiği gerçektir, Jev'in değil.
    def teshis_edilir?(olay, satirlar, korunan)
      ilgili = satirlar.select { |s| s.olay == olay.id }
      hata = ilgili.select(&:hata?)
      kokler = ilgili.select(&:kok)
      hata.any? { |s| korunan.key?(s.id) } && kokler.any? { |s| korunan.key?(s.id) }
    end
  end

  # 5 koşunun ortalaması ve standart sapması.
  module Istatistik
    module_function

    def ortalama(sayilar) = sayilar.sum.fdiv(sayilar.size)

    def sapma(sayilar)
      return 0.0 if sayilar.size < 2

      ort = ortalama(sayilar)
      Math.sqrt(sayilar.sum { |x| (x - ort)**2 } / (sayilar.size - 1))
    end
  end
end
