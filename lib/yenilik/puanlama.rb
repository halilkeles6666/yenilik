# frozen_string_literal: true

module Yenilik
  # Olasılık tabanlı puan/ceza. Saf fonksiyonlar → ağsız test edilebilir.
  module Puanlama
    FAIL_CLOSED_ESIK = 0.40   # modelin en güçlü adayı bunun altındaysa "emin değil"
    CEZA_BASAMAGI = 2         # model sıralamasında her basamak geride kalış = 2 ceza
    AZAMI_CEZA = 8
    BEKCI_BONUSU = 5
    HIZ_AVCISI_MS = 500       # TypeSafe'in açıkladığı üst sınır (70–500 ms)

    AdimSonucu = Data.define(:adim, :kume, :kullanici, :karar)

    Degerlendirme = Data.define(:durum, :puan, :ceza, :sira, :not_metni) do
      def net = puan - ceza
    end

    module_function

    def fail_closed?(karar)
      karar.hatali? || karar.secim == Katalog::DIGER_YOK || karar.olasilik(karar.secim) < FAIL_CLOSED_ESIK
    end

    def degerlendir(sonuc)
      karar = sonuc.karar
      kullanici = sonuc.kullanici

      if karar.hatali?
        return Degerlendirme.new(durum: :model_yok, puan: 0, ceza: 0, sira: nil,
                                 not_metni: "Model cevap veremedi (fail-closed) → puanlanmadı")
      end

      if fail_closed?(karar)
        if kullanici == Katalog::DIGER_YOK
          return Degerlendirme.new(durum: :bekci, puan: BEKCI_BONUSU, ceza: 0, sira: karar.sira(kullanici),
                                   not_metni: "İkiniz de 'kümede doğru cevap yok' dediniz → +#{BEKCI_BONUSU} bekçi bonusu")
        end
        return Degerlendirme.new(durum: :fail_closed, puan: 0, ceza: 0, sira: karar.sira(kullanici),
                                 not_metni: "⚠ Model emin değil / seçenek kümesi yetersiz → insan incelemesi, ceza yok")
      end

      sira = karar.sira(kullanici) || karar.olasiliklar.size
      puan = (karar.olasilik(kullanici) * 10).round
      ceza = [(sira - 1) * CEZA_BASAMAGI, AZAMI_CEZA].min
      durum = sira == 1 ? :uyum : :sapma
      Degerlendirme.new(durum:, puan:, ceza:, sira:, not_metni: ceza.zero? ? "Refleks uyumu ✓" : "#{ceza} ceza puanı")
    end

    def toplam(sonuclar) = sonuclar.sum { |s| degerlendir(s).net }

    PUANLANAN = %i[uyum sapma bekci].freeze

    # Fail-closed / model hatası olan adımlar puanlanmaz → azami puana da girmez.
    def azami_puan(sonuclar) = sonuclar.count { |s| PUANLANAN.include?(degerlendir(s).durum) } * 10

    def seviye(sonuclar)
      azami = azami_puan(sonuclar)
      oran = azami.zero? ? 0.0 : toplam(sonuclar).to_f / azami
      case oran
      when 0.8.. then "Refleks Ustası ⚡"
      when 0.5...0.8 then "TRIZ Kalfası 🛠"
      when 0.2...0.5 then "TRIZ Çırağı 🔧"
      else "Çaylak Mühendis 🐣"
      end
    end

    def rozetler(sonuclar)
      degerler = sonuclar.map { |s| degerlendir(s) }
      sureler = sonuclar.map { |s| s.karar.sure_ms }.select(&:positive?)
      rozet = []
      rozet << "🎯 Tam Refleks (her adımda modelin 1. adayı)" if degerler.any? && degerler.all? { |d| d.durum == :uyum }
      rozet << "🛡 Fail-Closed Bekçisi" if degerler.any? { |d| d.durum == :bekci }
      rozet << "⚔ Çelişki Avcısı" if sonuclar.zip(degerler).any? { |s, d| s.adim == :celiski && d.durum == :uyum }
      rozet << "🏎 Hız Avcısı (ort. < #{HIZ_AVCISI_MS} ms)" if sureler.any? && ortalama(sureler) < HIZ_AVCISI_MS
      rozet
    end

    def ortalama(sayilar) = sayilar.sum.to_f / sayilar.size
  end
end
