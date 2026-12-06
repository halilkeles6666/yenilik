# frozen_string_literal: true

require_relative "test_helper"

class PuanlamaTest < Minitest::Test
  include TestYardimcilari
  K = Yenilik::Katalog
  P = Yenilik::Puanlama

  def test_odevdeki_ornek_ikinci_aday_2_ceza
    # "Model %80 Önbellekleme dedi (2. güçlü: %15 Paralelleştirme). Sen Paralelleştirme dedin → 2 ceza puanı."
    s = sonuc(:cozum, K::COZUMLER, :paralellestirme, { onbellekleme: 0.80, paralellestirme: 0.15, diger_yok: 0.05 })
    d = P.degerlendir(s)
    assert_equal :sapma, d.durum
    assert_equal 2, d.sira
    assert_equal 2, d.ceza
    assert_equal 2, d.puan # round(0.15 * 10)
    assert_equal 0, d.net
  end

  def test_uyum_cezasiz_ve_olasilik_kadar_puan
    d = P.degerlendir(sonuc(:problem, K::PROBLEMLER, :performans, { performans: 0.9, guvenlik: 0.1 }))
    assert_equal :uyum, d.durum
    assert_equal 0, d.ceza
    assert_equal 9, d.puan
  end

  def test_ceza_sira_ile_artar_ve_tavanlidir
    olas = { performans: 0.5, olceklenebilirlik: 0.2, gelistirme_hizi: 0.1, guvenilirlik: 0.08,
             guvenlik: 0.07, diger_yok: 0.05 }
    assert_equal 4, P.degerlendir(sonuc(:problem, K::PROBLEMLER, :gelistirme_hizi, olas)).ceza
    assert_equal 8, P.degerlendir(sonuc(:problem, K::PROBLEMLER, :diger_yok, olas)).ceza # 6. sıra → 10, tavan 8
  end

  def test_fail_closed_model_diger_yok_diyorsa_ceza_yok
    d = P.degerlendir(sonuc(:problem, K::PROBLEMLER, :performans, { diger_yok: 0.7, performans: 0.3 }))
    assert_equal :fail_closed, d.durum
    assert_equal 0, d.ceza
  end

  def test_fail_closed_dusuk_guven
    d = P.degerlendir(sonuc(:problem, K::PROBLEMLER, :guvenlik, { performans: 0.35, guvenlik: 0.33, diger_yok: 0.32 }))
    assert_equal :fail_closed, d.durum
  end

  def test_ikisi_de_diger_yok_derse_bekci_bonusu
    d = P.degerlendir(sonuc(:problem, K::PROBLEMLER, :diger_yok, { diger_yok: 0.8, performans: 0.2 }))
    assert_equal :bekci, d.durum
    assert_equal P::BEKCI_BONUSU, d.net
  end

  def test_model_hatasi_puanlanmaz
    s = Yenilik::Puanlama::AdimSonucu.new(adim: :problem, kume: K::PROBLEMLER, kullanici: :performans,
                                          karar: Yenilik::Karar.hata("ağ yok"))
    d = P.degerlendir(s)
    assert_equal :model_yok, d.durum
    assert_equal 0, d.net
  end

  def test_seviye_ve_rozetler
    tam = [
      sonuc(:problem, K::PROBLEMLER, :performans, { performans: 0.9, guvenlik: 0.1 }, sure_ms: 120),
      sonuc(:celiski, K::BOZULANLAR, :karmasiklik, { karmasiklik: 0.85, bagimlilik: 0.15 }, sure_ms: 200),
      sonuc(:cozum, K::COZUMLER, :soyutlama, { soyutlama: 0.8, onbellekleme: 0.2 }, sure_ms: 160)
    ]
    assert_equal 26, P.toplam(tam) # 9 + 9 (0.85→9) + 8
    assert_match "Refleks Ustası", P.seviye(tam)
    rozetler = P.rozetler(tam).join(" ")
    assert_match "Tam Refleks", rozetler
    assert_match "Çelişki Avcısı", rozetler
    assert_match "Hız Avcısı", rozetler
  end

  def test_karar_siralama_ve_ikinci
    k = karar({ a: 0.1, b: 0.7, c: 0.2 })
    assert_equal :b, k.secim
    assert_equal :c, k.ikinci
    assert_equal 3, k.sira(:a)
    assert_nil k.sira(:yok)
  end

  def test_esit_olasilikta_secim_ve_sira_tutarli
    k = karar({ performans: 0.45, guvenlik: 0.45, diger_yok: 0.10 })
    assert_equal :performans, k.secim
    assert_equal 1, k.sira(k.secim)
    assert_equal :guvenlik, k.ikinci
  end

  def test_puanlanmayan_adim_azami_puana_girmez
    sonuclar = [
      sonuc(:problem, K::PROBLEMLER, :performans, { performans: 0.9, guvenlik: 0.1 }),
      Yenilik::Puanlama::AdimSonucu.new(adim: :celiski, kume: K::BOZULANLAR, kullanici: :karmasiklik,
                                        karar: Yenilik::Karar.hata("ağ yok"))
    ]
    assert_equal 10, P.azami_puan(sonuclar)
    assert_equal 9, P.toplam(sonuclar)
  end

  def test_hic_puanlanan_adim_yoksa_seviye_sifira_bolunmez
    s = Yenilik::Puanlama::AdimSonucu.new(adim: :problem, kume: K::PROBLEMLER, kullanici: :performans,
                                          karar: Yenilik::Karar.hata("ağ yok"))
    assert_equal 0, P.azami_puan([s])
    assert_match "Çaylak", P.seviye([s])
  end
end
