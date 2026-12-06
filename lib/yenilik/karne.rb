# frozen_string_literal: true

module Yenilik
  # Terminal karnesi: tablo + örnek formatta açıklama satırları + hız ölçüm notu.
  class Karne
    ADIM_ADLARI = { problem: "Adım 2 (Problem)", celiski: "Adım 3 (Çelişki)", cozum: "Adım 3 (Çözüm)" }.freeze
    # Ödev metnindeki generative LLM referansı: 5–11 sn
    LLM_REFERANS_MS = (5_000..11_000)
    SUTUNLAR = [["Adım", 17], ["Model 1. aday", 26], ["Model 2. aday", 22], ["Sen", 22], ["Süre", 8], ["Net", 5]].freeze

    def initialize(sonuclar, renk:, niyet:)
      @sonuclar = sonuclar
      @renk = renk
      @niyet = niyet
    end

    def to_s = [baslik, tablo, aciklamalar, hiz_notu, ozet].flatten.join("\n")

    private

    def baslik
      cizgi = "═" * 108
      [@renk.boya(cizgi, :mor),
       @renk.boya("  🧾 YENİLİK KARNESİ — Sen vs. System 1 (Jev)", :kalin, :mor),
       "  Niyet: #{kisalt(@niyet, 95)}",
       @renk.boya(cizgi, :mor)]
    end

    def tablo
      ust = SUTUNLAR.map { |(ad, gen)| ad.ljust(gen) }.join(" │ ")
      ayrac = SUTUNLAR.map { |(_ad, gen)| "─" * gen }.join("─┼─")
      satirlar = @sonuclar.map { |s| tablo_satiri(s) }
      [@renk.boya(ust, :kalin), ayrac, *satirlar, ayrac]
    end

    def tablo_satiri(sonuc)
      d = Puanlama.degerlendir(sonuc)
      k = sonuc.karar
      hucreler = [
        ADIM_ADLARI.fetch(sonuc.adim),
        k.hatali? ? "— (cevap yok)" : "%#{yuzde(k, k.secim)} #{etiket(sonuc, k.secim)}",
        k.ikinci ? "%#{yuzde(k, k.ikinci)} #{etiket(sonuc, k.ikinci)}" : "—",
        etiket(sonuc, sonuc.kullanici),
        "#{k.sure_ms} ms",
        format("%+d", d.net)
      ]
      metin = SUTUNLAR.zip(hucreler).map { |(_ad, gen), h| kisalt(h, gen).ljust(gen) }.join(" │ ")
      @renk.boya(metin, renk_for(d.durum))
    end

    def aciklamalar
      ["", @renk.boya("  Ayrıntı:", :kalin)] + @sonuclar.map { |s| "  • #{aciklama(s)}" }
    end

    # Örnek: "Adım 3 (Çözüm): Model %80 Önbellekleme dedi (2. güçlü: %15 Paralelleştirme).
    #         Sen Paralelleştirme dedin → 2 ceza puanı."
    def aciklama(sonuc)
      d = Puanlama.degerlendir(sonuc)
      k = sonuc.karar
      ad = ADIM_ADLARI.fetch(sonuc.adim)
      return "#{ad}: #{d.not_metni}. Sen #{etiket(sonuc, sonuc.kullanici)} dedin." if k.hatali?

      ikinci = k.ikinci ? " (2. güçlü: %#{yuzde(k, k.ikinci)} #{etiket(sonuc, k.ikinci)})" : ""
      "#{ad}: Model %#{yuzde(k, k.secim)} #{etiket(sonuc, k.secim)} dedi#{ikinci}. " \
        "Sen #{etiket(sonuc, sonuc.kullanici)} dedin (model sende %#{yuzde(k, sonuc.kullanici)}) → " \
        "#{d.not_metni} [+#{d.puan} / -#{d.ceza}]"
    end

    def hiz_notu
      sureler = @sonuclar.map { |s| s.karar.sure_ms }.select(&:positive?)
      return ["", "  ⏱ Hız ölçümü: model cevabı alınamadı."] if sureler.empty?

      ort = Puanlama.ortalama(sureler).round
      alt = (LLM_REFERANS_MS.begin / ort.to_f).round(1)
      ust = (LLM_REFERANS_MS.end / ort.to_f).round(1)
      ["",
       @renk.boya("  ⏱ Hız ölçümü (canlı, uçtan uca HTTP dahil):", :kalin, :camgobegi),
       "    Jev çağrıları: #{sureler.map { |ms| "#{ms} ms" }.join(', ')}  → ortalama #{ort} ms, en yavaş #{sureler.max} ms",
       "    Generative LLM (System 2) referansı: 5–11 sn/cevap → bu turda Jev ≈ #{alt}×–#{ust}× daha hızlı.",
       @renk.boya("    Not: Ölçüm ağ gecikmesini içerir; TypeSafe kendi ölçümünü 70–500 ms olarak açıklar.", :soluk)]
    end

    def ozet
      toplam = Puanlama.toplam(@sonuclar)
      rozetler = Puanlama.rozetler(@sonuclar)
      ["",
       @renk.boya("  Toplam: #{toplam} / #{Puanlama.azami_puan(@sonuclar)}   Seviye: #{Puanlama.seviye(@sonuclar)}", :kalin, :sari),
       "  Rozetler: #{rozetler.empty? ? '—' : rozetler.join('  ')}",
       @renk.boya("═" * 108, :mor)]
    end

    def etiket(sonuc, anahtar) = Katalog.etiket(sonuc.kume, anahtar)

    def yuzde(karar, anahtar) = (karar.olasilik(anahtar) * 100).round

    def kisalt(metin, gen) = metin.length > gen ? "#{metin[0, gen - 1]}…" : metin

    def renk_for(durum)
      { uyum: :yesil, sapma: :kirmizi, fail_closed: :sari, bekci: :camgobegi, model_yok: :sari }.fetch(durum)
    end
  end
end
