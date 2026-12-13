# frozen_string_literal: true

module LogVaka
  # Bir şablon için Jev kararı.
  # sinif: politikanın uygulayacağı sınıf. durum :hicbiri / :dusuk_guven / :hata ise sinif her zaman :hicbiri
  # olur ve satır olduğu gibi yazılır (program sınıf UYDURMAZ).
  SablonKarari = Data.define(:sablon, :sinif, :durum, :olasiliklar, :sure_ms, :aciklama) do
    def otomatik? = durum == :tamam
    def guven = olasiliklar.values.max || 0.0
  end

  # Jev karar noktası: her log satırına değil, her log ŞABLONUNA bir kez sorulur.
  # 20 000 satır yerine ~20 çağrı (TRIZ #10 Ön eylem: karar önceden verilir, satır anında tablodan okunur).
  class Siniflandirici
    def initialize(istemci:, veri:)
      @istemci = istemci # ördek tipleme: #sec(state:, talimat:, kume:) → Yenilik::Karar
      @veri = veri
      @esik = veri.deger(:jev, :guven_esigi)
      @kume = veri.jev_secenekleri
    end

    # Şablonları en fazla N eş zamanlı Jev isteğiyle sınıflandırır; her karar gelince bloğa verir (canlı ms).
    def siniflandir(sablonlar = @veri.sablonlar, &canli)
      sablonlar.each_slice(@veri.deger(:jev, :es_zamanli_cagri)).flat_map do |grup|
        grup.map { |s| Thread.new { karar_ver(s) } }.map(&:value).each { |k| canli&.call(k) }
      end
    end

    def karar_ver(sablon)
      karar = @istemci.sec(state: durum_metni(sablon), talimat: @veri.deger(:jev, :soru), kume: @kume)
      yorumla(sablon, karar)
    end

    # Model yanıtı üç biçimde gelir: hata, "Hiçbiri"/düşük güven, normal karar.
    def yorumla(sablon, karar)
      if karar.hatali?
        return SablonKarari.new(sablon:, sinif: :hicbiri, durum: :hata, olasiliklar: {}, sure_ms: karar.sure_ms,
                                aciklama: "Jev cevap veremedi (#{karar.hata_mesaji[0, 80]}) → satır olduğu gibi yazılır")
      end

      secim = karar.secim
      durum, aciklama = case [secim, karar.olasilik(secim)]
                        in [:hicbiri, _] then [:hicbiri, "Jev: Hiçbiri → sınıf uydurulmaz, satır olduğu gibi yazılır"]
                        in [_, Float => p] if p < @esik
                          [:dusuk_guven, "Jev emin değil (%#{(p * 100).round} < %#{(@esik * 100).round}) → olduğu gibi yazılır"]
                        else [:tamam, "Jev: #{secim}"]
                        end
      SablonKarari.new(sablon:, sinif: durum == :tamam ? secim : :hicbiri, durum:, olasiliklar: karar.olasiliklar,
                       sure_ms: karar.sure_ms, aciklama:)
    end

    private

    def durum_metni(sablon)
      "Servis: #{@veri.deger(:vaka, :servis)}. Log satırı şablonu: \"#{sablon.ornek}\""
    end
  end
end
