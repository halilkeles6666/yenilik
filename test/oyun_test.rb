# frozen_string_literal: true

require_relative "test_helper"

class OyunTest < Minitest::Test
  include TestYardimcilari

  def oyna(girdiler, istemci)
    cikti = StringIO.new
    Yenilik::Oyun.new(istemci:, giris: StringIO.new(girdiler.join("\n") + "\n"), cikti:,
                      renk: Yenilik::Renk.new(aktif: false)).calistir
    cikti.string
  end

  def test_tam_akis_karne_basar
    istemci = SahteIstemci.new(
      problem: { gelistirme_hizi: 0.83, guvenilirlik: 0.1, diger_yok: 0.07 },
      celiski: { review_darbogazi: 0.9, karmasiklik: 0.1 },
      cozum: { kademeli_dogrulama: 0.8, self_servis: 0.15, diger_yok: 0.05 }
    )
    # senaryo 1, problem 3 (geliştirme hızı), çelişki 3 (review), çözüm 2 (self servis), çık
    cikti = oyna(%w[1 3 3 2 h], istemci)

    assert_equal 3, istemci.cagrilar.size
    assert_match "YENİLİK KARNESİ", cikti
    assert_match "Adım 3 (Çözüm): Model %80 Kademeli doğrulama", cikti
    assert_match "Sen Kendi kendine hizmet (TRIZ #25) dedin", cikti
    assert_match "2 ceza puanı", cikti
    assert_match "Hız ölçümü", cikti
    assert_match "150 ms", cikti
    assert_includes istemci.cagrilar.last.fetch(:state), "Code review"
  end

  def test_gecersiz_girdi_tekrar_sorulur
    istemci = SahteIstemci.new(problem: { performans: 0.9 }, celiski: { karmasiklik: 0.9 }, cozum: { soyutlama: 0.9 })
    cikti = oyna(%w[9 2 x 1 2 1 h], istemci)
    assert_match "Geçersiz seçim", cikti
    assert_match "Refleks uyumu", cikti
  end

  def test_ikisi_de_diger_yok_derse_fail_closed_tur_durur
    istemci = SahteIstemci.new(problem: { diger_yok: 0.75, performans: 0.25 }, celiski: nil, cozum: nil)
    cikti = oyna(%w[0 Kahve\ makinesi\ bozuldu 6 h], istemci)
    assert_match "FAIL-CLOSED", cikti
    assert_match "bekçi bonusu", cikti
    assert_equal 1, istemci.cagrilar.size
  end

  def test_kullanici_diger_dese_de_model_eminse_akis_surer
    istemci = SahteIstemci.new(problem: { guvenlik: 0.9, diger_yok: 0.1 },
                               celiski: { bagimlilik: 0.7, diger_yok: 0.3 },
                               cozum: { soyutlama: 0.6, self_servis: 0.4 })
    cikti = oyna(%w[5 6 5 1 h], istemci)
    assert_match "akış modelin seçimiyle sürüyor: Güvenlik", cikti
    assert_equal 3, istemci.cagrilar.size
  end

  def test_birden_fazla_tur_genel_skor
    istemci = SahteIstemci.new(problem: { performans: 0.9 }, celiski: { karmasiklik: 0.9 }, cozum: { soyutlama: 0.9 })
    cikti = oyna(%w[2 1 2 1 e 2 1 2 1 h], istemci)
    assert_equal 6, istemci.cagrilar.size
    assert_match "Genel (tüm turlar): 54 / 60", cikti
  end

  def test_model_hatasi_akisi_kirmaz
    istemci = SahteIstemci.new(problem: nil, celiski: nil, cozum: nil)
    cikti = oyna(%w[2 1 2 1 h], istemci)
    assert_match "Model cevap veremedi", cikti
    assert_match "YENİLİK KARNESİ", cikti
  end

  def test_model_hatasinin_sebebi_ekranda_gorunur
    istemci = SahteIstemci.new(problem: nil, celiski: nil, cozum: nil)
    cikti = oyna(%w[2 1 2 1 h], istemci)
    assert_match "fail-closed (sahte hata)", cikti
  end

  def test_gecersiz_utf8_niyet_jsona_bozuk_bayt_gondermez
    istemci = SahteIstemci.new(problem: { performans: 0.9 }, celiski: { karmasiklik: 0.9 }, cozum: { soyutlama: 0.9 })
    bozuk = "Uygulamam \xFC\xE7ok yava\xFE".b.force_encoding(Encoding::UTF_8)
    oyna(["0", bozuk, "1", "2", "1", "h"], istemci)
    state = istemci.cagrilar.first.fetch(:state)
    assert state.valid_encoding?
    JSON.generate(state: state) # patlamamalı
  end
end
