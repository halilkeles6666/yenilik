# frozen_string_literal: true

module Yenilik
  # Altshuller çelişki matrisinin yazılım mühendisliği uyarlaması:
  # [iyileştirilen problem][kötüleşen parametre] → önerilen TRIZ çözümleri (öncelik sırasıyla).
  module CeliskiMatrisi
    ADAY_SAYISI = 5

    MATRIS = {
      performans: {
        kaynak_maliyeti:  %i[toplu_isleme asenkron_kuyruk dinamiklik],
        karmasiklik:      %i[soyutlama onbellekleme modulerlestirme],
        review_darbogazi: %i[kademeli_dogrulama self_servis modulerlestirme],
        tutarlilik:       %i[onceden_yastiklama asenkron_kuyruk replikasyon],
        bagimlilik:       %i[soyutlama onbellekleme onceden_yastiklama]
      },
      olceklenebilirlik: {
        kaynak_maliyeti:  %i[dinamiklik toplu_isleme asenkron_kuyruk],
        karmasiklik:      %i[modulerlestirme soyutlama self_servis],
        review_darbogazi: %i[self_servis kademeli_dogrulama modulerlestirme],
        tutarlilik:       %i[replikasyon asenkron_kuyruk onceden_yastiklama],
        bagimlilik:       %i[soyutlama replikasyon dinamiklik]
      },
      gelistirme_hizi: {
        kaynak_maliyeti:  %i[dinamiklik replikasyon toplu_isleme],
        karmasiklik:      %i[modulerlestirme soyutlama kademeli_dogrulama],
        review_darbogazi: %i[kademeli_dogrulama self_servis modulerlestirme],
        tutarlilik:       %i[kademeli_dogrulama replikasyon dinamiklik],
        bagimlilik:       %i[soyutlama modulerlestirme self_servis]
      },
      guvenilirlik: {
        kaynak_maliyeti:  %i[onceden_yastiklama dinamiklik replikasyon],
        karmasiklik:      %i[soyutlama modulerlestirme self_servis],
        review_darbogazi: %i[kademeli_dogrulama self_servis dinamiklik],
        tutarlilik:       %i[onceden_yastiklama kademeli_dogrulama asenkron_kuyruk],
        bagimlilik:       %i[onceden_yastiklama soyutlama replikasyon]
      },
      guvenlik: {
        kaynak_maliyeti:  %i[self_servis toplu_isleme dinamiklik],
        karmasiklik:      %i[soyutlama self_servis modulerlestirme],
        review_darbogazi: %i[self_servis kademeli_dogrulama soyutlama],
        tutarlilik:       %i[kademeli_dogrulama onceden_yastiklama replikasyon],
        bagimlilik:       %i[soyutlama self_servis replikasyon]
      }
    }.freeze

    # Hücre eksik kalırsa adayları tamamlamak için genel güçlü çözümler.
    GENEL_YEDEK = %i[onbellekleme paralellestirme asenkron_kuyruk kademeli_dogrulama soyutlama].freeze

    module_function

    def onerilen(problem, bozulan)
      MATRIS.fetch(problem) { raise KeyError, "Matriste problem yok: #{problem.inspect}" }
            .fetch(bozulan) { raise KeyError, "Matriste çelişki yok: #{bozulan.inspect}" }
    end

    # Kullanıcıya ve modele sunulacak çözüm adayları: 5 güçlü aday + diğer/yok.
    def adaylar(problem, bozulan)
      anahtarlar = (onerilen(problem, bozulan) + GENEL_YEDEK).uniq.first(ADAY_SAYISI)
      anahtarlar.map { |a| Katalog.bul(Katalog::COZUMLER, a) } + [Katalog::DIGER_YOK_SECENEGI]
    end
  end
end
