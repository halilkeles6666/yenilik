# frozen_string_literal: true

module LogVaka
  # Terminal ve README için ölçüm tabloları, Jev karnesi ve rozetler.
  class Rapor
    ETIKET = { kritik: "Kritik", tanilama: "Tanılama", gurultu: "Gürültü", hicbiri: "Hiçbiri" }.freeze
    # ↩ = sınıf uydurulmadı, satır olduğu gibi yazılır (fail-closed)
    DURUM = { hicbiri: "Hiçbiri ↩", dusuk_guven: "Emin değil ↩", hata: "HATA ↩" }.freeze

    def initialize(veri:, olcum:, renk:)
      @veri = veri
      @olcum = olcum
      @renk = renk
    end

    # Canlı karar satırı: "[ 412 ms] db_havuz (DEBUG) → Tanılama %91 · 2. Kritik %6  ✓"
    def karar_satiri(k)
      sure = format("[%5d ms]", k.sure_ms)
      dagilim = k.olasiliklar.sort_by { |(_a, p)| -p }.first(2)
                 .map { |(a, p)| "#{ETIKET.fetch(a)} %#{(p * 100).round}" }.join(" · ")
      dogru = k.sinif == k.sablon.gercek
      isaret = dogru ? @renk.boya("✓", :yesil) : @renk.boya("✗ (beklenen #{ETIKET.fetch(k.sablon.gercek)})", :kirmizi)
      sonuc = k.otomatik? ? ETIKET.fetch(k.sinif).ljust(12) : @renk.boya(DURUM.fetch(k.durum).ljust(12), :sari)
      "  #{@renk.boya(sure, :camgobegi)} #{k.sablon.kod.to_s.ljust(18)} (#{k.sablon.seviye.to_s.ljust(5)}) → " \
        "#{sonuc} #{@renk.boya(dagilim, :soluk)}  #{isaret}"
    end

    def jev_karnesi(kararlar, satir_sayisi)
      sureler = kararlar.map(&:sure_ms).select(&:positive?)
      dogru = kararlar.count { |k| k.sinif == k.sablon.gercek }
      hicbiri = kararlar.reject(&:otomatik?)
      ort = sureler.empty? ? 0 : Istatistik.ortalama(sureler).round
      en_hizli, en_yavas = sureler.minmax
      <<~METIN
        #{@renk.boya('🧠 Jev karnesi (karar noktası: log şablonu → kritik / tanılama / gürültü / Hiçbiri)', :kalin)}
          Doğruluk: #{dogru}/#{kararlar.size} şablon · Hiçbiri / düşük güven / hata: #{hicbiri.size} (#{hicbiri.map { |k| k.sablon.kod }.join(', ').then { |s| s.empty? ? '—' : s }})
          ↩ = Jev "Hiçbiri" dedi, emin değildi (< %#{(@veri.deger(:jev, :guven_esigi) * 100).round}) ya da cevap veremedi: sınıf uydurulmaz, satır olduğu gibi yazılır
          Karar süresi: ort #{ort} ms · en hızlı #{en_hizli || '—'} ms · en yavaş #{en_yavas || '—'} ms · #{kararlar.size} çağrı
          Satır başına sorulsaydı: #{satir_sayisi} çağrı × #{ort} ms ≈ #{(satir_sayisi * ort / 60_000.0).round(1)} dk (tahmini) → şablon başına 1 karar (#10 Ön eylem)
      METIN
        .then { |m| (hatalar = kararlar.select { |k| k.durum == :hata }).empty? ? m : m + "  ⚠ Hata sebebi: #{hatalar.first.aciklama}\n" }
    end

    # Her koşu ayrı satır: tek koşu gürültüdür, dağılım görünsün.
    def kosu_tablosu(sonuclar)
      basliklar = ["Koşu (tohum)", "Politika", "Teşhis", "Kritik korunan", "Disk (KB)", "$/ay", "Yazma (ms)"]
      satirlar = sonuclar.map do |s|
        [s.tohum.to_s, s.politika, "#{s.teshis}/#{s.olay}", yuzde(s.kritik_orani), format("%.1f", s.kb),
         format("%.1f", @olcum.usd_ay(s)), format("%.1f", s.yazma_ms)]
      end
      tablo(basliklar, satirlar)
    end

    # README'nin ilk ekranındaki öncesi/sonrası tablosu (5 koşu ortalaması ± std).
    def ozet_tablosu(sonuclar, jev_ms: nil)
      gruplar = sonuclar.group_by(&:politika)
      basliklar = ["Ölçüm (#{gruplar.values.first&.size} koşu ort. ± std)", *gruplar.keys]
      satirlar = [
        ["↑ Gözlemlenebilirlik: teşhis edilen olay (%)", *gruplar.values.map { |g| ort_std(g.map { |s| s.teshis_orani * 100 }, "%.0f") }],
        ["↑ Kritik satır korunma (%)", *gruplar.values.map { |g| ort_std(g.map { |s| s.kritik_orani * 100 }, "%.0f") }],
        ["↓ Disk (KB / #{gruplar.values.first&.first&.satir} satır)", *gruplar.values.map { |g| ort_std(g.map(&:kb), "%.1f") }],
        ["↓ Maliyet ($/ay, varsayım: #{@veri.deger(:maliyet, :satir_per_saniye)} satır/sn)", *gruplar.values.map { |g| ort_std(g.map { |s| @olcum.usd_ay(s) }, "%.1f") }],
        ["↓ Performans: yazma süresi (ms)", *gruplar.values.map { |g| ort_std(g.map(&:yazma_ms), "%.1f") }]
      ]
      satirlar << ["Jev karar süresi (ms, ort.)", *gruplar.keys.map { |ad| ad.start_with?("Sonra") && jev_ms ? jev_ms.to_s : "—" }]
      tablo(basliklar, satirlar)
    end

    def rozetler(sonuclar)
      g = sonuclar.group_by(&:politika)
      debug, warn, sonra = g.values_at(*g.keys.first(3))
      return [] unless debug && warn && sonra

      ort = ->(liste, &blk) { Istatistik.ortalama(liste.map(&blk)) }
      rozet = []
      rozet << "🛩 Kara Kutu Ustası (teşhis ≥ %90, disk ≤ DEBUG'ın %40'ı)" if ort.(sonra, &:teshis_orani) >= 0.9 && ort.(sonra, &:kb) <= 0.4 * ort.(debug, &:kb)
      rozet << "🛡 Kritik Kaybı Yok (5 koşuda %100)" if sonra.all? { |s| s.kritik_orani >= 1.0 }
      rozet << "💸 Fatura Avcısı (aylık maliyet DEBUG'ın yarısından az)" if ort.(sonra) { |s| @olcum.usd_ay(s) } < 0.5 * ort.(debug) { |s| @olcum.usd_ay(s) }
      rozet << "🔍 WARN'dan İyi Teşhis" if ort.(sonra, &:teshis_orani) > ort.(warn, &:teshis_orani)
      rozet
    end

    def celiski_ozeti(sonuclar)
      g = sonuclar.group_by(&:politika).values
      debug, warn, sonra = g
      return "" unless sonra

      o = ->(liste, &blk) { Istatistik.ortalama(liste.map(&blk)) }
      disk = 100 * (1 - o.(sonra, &:kb) / o.(debug, &:kb))
      <<~METIN
        #{@renk.boya('⚖  Çelişki (ölçülmüş):', :kalin)}
          Önce DEBUG : teşhis %#{(o.(debug, &:teshis_orani) * 100).round} · #{format('%.1f', o.(debug, &:kb))} KB · $#{o.(debug) { |s| @olcum.usd_ay(s) }.round(1)}/ay
          Önce WARN  : teşhis %#{(o.(warn, &:teshis_orani) * 100).round} · #{format('%.1f', o.(warn, &:kb))} KB · $#{o.(warn) { |s| @olcum.usd_ay(s) }.round(1)}/ay
          Sonra      : teşhis %#{(o.(sonra, &:teshis_orani) * 100).round} · #{format('%.1f', o.(sonra, &:kb))} KB · $#{o.(sonra) { |s| @olcum.usd_ay(s) }.round(1)}/ay  → DEBUG'a göre disk %#{disk.round} daha az
      METIN
    end

    def tablo(basliklar, satirlar)
      (["| #{basliklar.join(' | ')} |", "|#{basliklar.map { '---' }.join('|')}|"] +
        satirlar.map { |s| "| #{s.join(' | ')} |" }).join("\n")
    end

    private

    def yuzde(oran) = "%#{(oran * 100).round}"

    def ort_std(sayilar, bicim)
      "#{format(bicim, Istatistik.ortalama(sayilar))} ± #{format(bicim, Istatistik.sapma(sayilar))}"
    end
  end
end
