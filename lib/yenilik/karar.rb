# frozen_string_literal: true

module Yenilik
  # Karar modelinin bir sorudaki cevabı: kalibreli olasılık dağılımı + ölçülen gecikme.
  # olasiliklar: { Symbol => Float } (tüm kümeyi kapsar, toplam ~1.0)
  Karar = Data.define(:olasiliklar, :guven, :sure_ms, :model) do
    def self.hata(mesaj, sure_ms: 0)
      new(olasiliklar: {}, guven: 0.0, sure_ms:, model: "HATA: #{mesaj}")
    end

    def hatali? = olasiliklar.empty?

    def siralama = olasiliklar.sort_by { |(_anahtar, p)| -p }

    def secim = siralama.dig(0, 0)

    def ikinci = siralama.dig(1, 0)

    def olasilik(anahtar) = olasiliklar.fetch(anahtar, 0.0)

    # 1 = modelin en güçlü adayı. Kümede yoksa nil.
    def sira(anahtar)
      indeks = siralama.index { |(a, _p)| a == anahtar }
      indeks&.+(1)
    end
  end
end
