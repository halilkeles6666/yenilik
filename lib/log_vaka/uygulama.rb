# frozen_string_literal: true

module LogVaka
  # CLI akışları: ölçüm (önce/sonra, 5 koşu) ve oyun (sen vs Jev, sonuç simülasyonla ölçülür).
  class Uygulama
    README_BASLA = "<!-- OLCUM:BASLA -->"
    README_BITIR = "<!-- OLCUM:BITIR -->"
    OYUN_SABLONLARI = %i[db_havuz banka_yaniti config_degisti istek_bitti saglik metrik ham_dokum dolandiricilik].freeze

    class Cikis < StandardError; end

    def initialize(istemci:, veri: Veri.yukle, giris: $stdin, cikti: $stdout,
                   renk: Yenilik::Renk.ortama_gore(cikti), saat: nil)
      @veri = veri
      @giris = giris
      @cikti = cikti
      @renk = renk
      @siniflandirici = Siniflandirici.new(istemci:, veri:)
      @olcum = saat ? Olcum.new(veri:, saat:) : Olcum.new(veri:)
      @rapor = Rapor.new(veri:, olcum: @olcum, renk:)
      @model_adi = istemci.model
    end

    # Önce (sabit DEBUG, sabit WARN) ↔ Sonra (Jev + kara kutu), her biri N koşu.
    def olc(tohumlar: @veri.deger(:olcum, :tohumlar), satir: @veri.deger(:olcum, :satir), readme: nil)
      baslik
      @cikti.puts @renk.boya("1) Jev her log şablonunu sınıflandırıyor (canlı karar süresi):", :kalin)
      kararlar = @siniflandirici.siniflandir { |k| @cikti.puts @rapor.karar_satiri(k) }
      @cikti.puts "", @rapor.jev_karnesi(kararlar, satir)

      @cikti.puts @renk.boya("2) #{tohumlar.size} koşu × 3 politika (#{satir} satır, #{@veri.deger(:olcum, :olay)} olay/koşu):", :kalin)
      sonuclar = tohumlar.flat_map { |t| kosu(t, satir, siniflar(kararlar)) }
      @cikti.puts "", @rapor.kosu_tablosu(sonuclar), ""

      jev_ms = ortalama_ms(kararlar)
      ozet = @rapor.ozet_tablosu(sonuclar, jev_ms:)
      @cikti.puts @renk.boya("3) Öncesi / sonrası (README tablosu):", :kalin), ozet, ""
      @cikti.puts @rapor.celiski_ozeti(sonuclar)
      rozetler = @rapor.rozetler(sonuclar)
      @cikti.puts "🏅 Rozetler: #{rozetler.empty? ? '—' : rozetler.join('  ')}"
      readme_guncelle(readme, ozet, sonuclar, kararlar) if readme
      sonuclar
    rescue Cikis, Interrupt
      @cikti.puts "\nÇıkış yapıldı."
    end

    # Oyun: 8 şablonu SEN sınıflandır; Jev aynı anda (thread) karar verir. Sonra iki politika simülasyonla yarışır.
    def oyun(tohumlar: @veri.deger(:olcum, :tohumlar), satir: @veri.deger(:olcum, :satir))
      baslik
      oyun_kodlari = OYUN_SABLONLARI
      digerleri = @veri.sablonlar.reject { |s| oyun_kodlari.include?(s.kod) }
      arka_plan = Thread.new { @siniflandirici.siniflandir(digerleri) }

      turlar = oyun_kodlari.each_with_index.map { |kod, i| oyun_turu(@veri.sablon(kod), i + 1, oyun_kodlari.size) }
      jev_kararlari = turlar.map { |t| t.fetch(:karar) } + arka_plan.value

      oyun_karnesi(turlar)
      jev_siniflari = siniflar(jev_kararlari)
      senin_siniflarin = jev_siniflari.merge(turlar.to_h { |t| [t.fetch(:karar).sablon.kod, t.fetch(:sen)] })
      yaris(tohumlar, satir, jev_siniflari, senin_siniflarin)
    rescue Cikis, Interrupt
      @cikti.puts "\nÇıkış yapıldı."
    end

    private

    def baslik
      @cikti.puts @renk.boya("🛩  Log Kara Kutusu — #{@veri.deger(:vaka, :ad)}", :kalin, :camgobegi)
      @cikti.puts "↑ Gözlemlenebilirlik (teşhis edilen olay %)  ↔  ↓ Disk (KB) · Maliyet ($/ay) · Yazma süresi (ms)"
      @cikti.puts @renk.boya("TRIZ: #15 Dinamiklik + koşulda ayırma (ayrıntı yalnızca hata anında diske) · Model: #{@model_adi}", :soluk), ""
    end

    def kosu(tohum, satir, siniflar)
      uretici = Uretici.new(veri: @veri, tohum:, satir:)
      kara_kutu = KaraKutu.new(siniflar:, tampon_satir: @veri.deger(:kara_kutu, :tampon_satir),
                               hata_sonrasi_pencere: @veri.deger(:kara_kutu, :hata_sonrasi_pencere))
      [HepsiniYaz.new, SabitSeviye.new(esik: :WARN), kara_kutu].map do |p|
        @olcum.kos(p, uretici, tohum:).tap do |s|
          @cikti.puts "  tohum #{tohum} · #{s.politika.ljust(22)} teşhis #{s.teshis}/#{s.olay} · #{format('%.1f', s.kb)} KB · #{s.yazma_ms} ms"
        end
      end
    end

    def siniflar(kararlar) = kararlar.to_h { |k| [k.sablon.kod, k.sinif] }

    def ortalama_ms(kararlar)
      sureler = kararlar.map(&:sure_ms).select(&:positive?)
      sureler.empty? ? nil : Istatistik.ortalama(sureler).round
    end

    def oyun_turu(sablon, no, toplam)
      jev = Thread.new { @siniflandirici.karar_ver(sablon) } # sen düşünürken Jev çalışır
      @cikti.puts "", @renk.boya("Tur #{no}/#{toplam}: Bu satır türü üretimde ne olmalı?", :kalin)
      @cikti.puts "  #{sablon.ornek}"
      secenekler = @veri.jev_secenekleri
      secenekler.each.with_index(1) { |s, i| @cikti.puts "  #{i}) #{s.etiket} — #{@renk.boya(s.tanim, :soluk)}" }
      sen = secenekler.fetch(sayi_al("Seçimin (1-#{secenekler.size}): ", 1..secenekler.size) - 1).anahtar
      karar = jev.value
      @cikti.puts @renk.boya("  ✓ Jev kararını verdi (#{karar.sure_ms} ms) — karnede açılacak", :soluk)
      { karar:, sen: }
    end

    def oyun_karnesi(turlar)
      @cikti.puts "", @renk.boya("🧾 KARNE — Sen vs Jev", :kalin, :mor)
      cezalar = turlar.map do |t|
        k = t.fetch(:karar)
        sen = t.fetch(:sen)
        sira = k.olasiliklar.sort_by { |(_a, p)| -p }.map(&:first).index(sen)&.+(1)
        ceza = k.otomatik? && sira ? [(sira - 1) * 2, 6].min : 0
        not_metni = if !k.otomatik? then "Jev emin değil / Hiçbiri → ceza yok"
                    elsif ceza.zero? then "Jev ile aynı ✓"
                    else "Jev'in #{sira}. tercihi → #{ceza} ceza"
                    end
        @cikti.puts "  #{@rapor.karar_satiri(k).strip}"
        @cikti.puts "      Sen: #{Rapor::ETIKET.fetch(sen)} → #{not_metni}"
        ceza
      end
      @cikti.puts @renk.boya("  Toplam ceza: #{cezalar.sum}", :sari)
    end

    def yaris(tohumlar, satir, jev_siniflari, senin_siniflarin)
      @cikti.puts "", @renk.boya("🏁 Politikan simülasyonda yarışıyor (#{tohumlar.size} koşu):", :kalin)
      tampon = @veri.deger(:kara_kutu, :tampon_satir)
      pencere = @veri.deger(:kara_kutu, :hata_sonrasi_pencere)
      sonuc = { "Jev" => jev_siniflari, "Sen" => senin_siniflarin }.transform_values do |sinif_tablosu|
        tohumlar.map do |t|
          @olcum.kos(KaraKutu.new(siniflar: sinif_tablosu, tampon_satir: tampon, hata_sonrasi_pencere: pencere),
                     Uretici.new(veri: @veri, tohum: t, satir:), tohum: t)
        end
      end
      sonuc.each do |kim, liste|
        @cikti.puts format("  %-4s teşhis %%%3d · kritik korunan %%%3d · %7.1f KB · $%4.0f/ay", kim,
                           (Istatistik.ortalama(liste.map(&:teshis_orani)) * 100).round,
                           (Istatistik.ortalama(liste.map(&:kritik_orani)) * 100).round,
                           Istatistik.ortalama(liste.map(&:kb)), Istatistik.ortalama(liste.map { |s| @olcum.usd_ay(s) }))
      end
      @cikti.puts "  🏅 #{oyun_rozeti(sonuc.fetch('Sen'), sonuc.fetch('Jev'))}"
    end

    # Önce kritik kayıp (güvenlik/config uyarısı kaybolduysa disk tasarrufu sayılmaz), sonra teşhis, sonra disk.
    def oyun_rozeti(sen, jev)
      k_sen = Istatistik.ortalama(sen.map(&:kritik_orani))
      k_jev = Istatistik.ortalama(jev.map(&:kritik_orani))
      if k_sen < k_jev - 0.005
        kayip = sen.sum { |s| s.kritik_toplam - s.kritik_korunan } - jev.sum { |s| s.kritik_toplam - s.kritik_korunan }
        return "Kritik Kaçıran: #{kayip} kritik satır (dolandırıcılık/config/deploy uyarısı) diske hiç yazılmadı. " \
               "Disk tasarrufu bu yüzden sayılmaz."
      end

      t_sen = Istatistik.ortalama(sen.map(&:teshis_orani))
      t_jev = Istatistik.ortalama(jev.map(&:teshis_orani))
      mb_sen = Istatistik.ortalama(sen.map(&:kb))
      mb_jev = Istatistik.ortalama(jev.map(&:kb))
      case [t_sen <=> t_jev, mb_sen <=> mb_jev]
      in [1, -1 | 0] then "Jev'i Geçtin: daha çok teşhis, daha az disk!"
      in [0, -1] then "Cimri Pilot: aynı teşhis, daha az disk"
      in [0, 0] then "Jev'in İkizi"
      in [-1, _] then "Kör Pilot: kök nedenleri kaybettin (teşhis düştü)"
      else "Disk Canavarı: aynı/daha iyi teşhis ama daha çok disk"
      end
    end

    def readme_guncelle(yol, ozet, sonuclar, kararlar)
      metin = File.read(yol, encoding: "UTF-8")
      bas = metin.index(README_BASLA) or raise KeyError, "README'de #{README_BASLA} işareti yok"
      son = metin.index(README_BITIR) or raise KeyError, "README'de #{README_BITIR} işareti yok"
      tarih = Time.now.strftime("%Y-%m-%d %H:%M")
      blok = <<~MD
        #{README_BASLA}
        _Son ölçüm: #{tarih} · `ruby log_ornekleyici.rb --readme` · model: #{@model_adi} · #{sonuclar.map(&:tohum).uniq.size} koşu (tohum #{sonuclar.map(&:tohum).uniq.join(', ')})_

        #{ozet}

        <details><summary>Koşu koşu ayrıntı</summary>

        #{@rapor.kosu_tablosu(sonuclar)}

        </details>

        Jev: #{kararlar.count { |k| k.sinif == k.sablon.gercek }}/#{kararlar.size} şablon doğru · Hiçbiri/düşük güven: #{kararlar.reject(&:otomatik?).map { |k| "`#{k.sablon.kod}`" }.join(', ').then { |s| s.empty? ? '—' : s }}
        #{README_BITIR}
      MD
      File.write(yol, metin[0...bas] + blok.chomp + metin[(son + README_BITIR.size)..])
      @cikti.puts "", @renk.boya("📝 README.md ölçüm tablosu güncellendi.", :yesil)
    end

    def sayi_al(soru, aralik)
      loop do
        @cikti.print soru
        satir = @giris.gets or raise Cikis
        sayi = Integer(satir.scrub("?").strip, 10, exception: false)
        return sayi if sayi && aralik.cover?(sayi)

        @cikti.puts @renk.boya("#{aralik.min}-#{aralik.max} arası bir sayı gir.", :kirmizi)
      end
    end
  end
end
