# frozen_string_literal: true

require_relative "test_helper"

class JevIstemcisiTest < Minitest::Test
  K = Yenilik::Katalog

  def istemci(tasiyici, saat: nil)
    zamanlar = [1000.0, 1187.4].each
    Yenilik::JevIstemcisi.new(api_anahtari: "test-anahtar", tasiyici:, saat: saat || -> { zamanlar.next })
  end

  def basarili_yanit
    JSON.generate(
      model: "jev-1.14.0",
      answers: { "karar" => { type: "choice", choice: "performans",
                              probabilities: { "performans" => 0.72, "olceklenebilirlik" => 0.18, "diger_yok" => 0.10 },
                              confidence: 0.66 } }
    )
  end

  def test_istek_govdesi_jev_choice_semasina_uyar
    yakalanan = nil
    tasiyici = lambda do |uri, govde, basliklar|
      yakalanan = { uri:, govde: JSON.parse(govde), basliklar: }
      [200, basarili_yanit]
    end
    istemci(tasiyici).sec(state: "Uygulamam yavaş", talimat: "Hangi problem?", kume: K::PROBLEMLER)

    assert_equal "https://api.typesafe.ai/v1/systemone", yakalanan.fetch(:uri).to_s
    assert_equal "Bearer test-anahtar", yakalanan.dig(:basliklar, "Authorization")
    soru = yakalanan.dig(:govde, "questions", "karar")
    assert_equal "choice", soru.fetch("type")
    assert_equal K::PROBLEMLER.map { |s| s.anahtar.to_s }, soru.fetch("criteria").keys
    assert_equal "Uygulamam yavaş", yakalanan.dig(:govde, "state")
  end

  def test_yanit_symbol_anahtarli_karara_donusur_ve_sure_olculur
    k = istemci(->(*) { [200, basarili_yanit] }).sec(state: "x", talimat: "y", kume: K::PROBLEMLER)
    refute k.hatali?
    assert_equal :performans, k.secim
    assert_equal :olceklenebilirlik, k.ikinci
    assert_in_delta 0.72, k.olasilik(:performans)
    assert_equal 0.0, k.olasilik(:guvenlik) # kümede olup yanıtta olmayan → 0
    assert_equal 187, k.sure_ms
    assert_equal "jev-1.14.0", k.model
  end

  def test_http_hatasi_fail_closed
    k = istemci(->(*) { [401, '{"error":"unauthorized"}'] }).sec(state: "x", talimat: "y", kume: K::PROBLEMLER)
    assert k.hatali?
    assert_match "401", k.model
  end

  def test_bozuk_json_ve_eksik_alan_fail_closed
    assert istemci(->(*) { [200, "<html>"] }).sec(state: "x", talimat: "y", kume: K::PROBLEMLER).hatali?
    assert istemci(->(*) { [200, '{"answers":{}}'] }).sec(state: "x", talimat: "y", kume: K::PROBLEMLER).hatali?
  end

  def test_ag_istisnasi_fail_closed
    k = istemci(->(*) { raise SocketError, "DNS yok" }).sec(state: "x", talimat: "y", kume: K::PROBLEMLER)
    assert k.hatali?
  end

  def test_anahtar_env_fetch_ile_okunur
    assert_raises(KeyError) { Yenilik::JevIstemcisi.ortamdan(env: {}) }
    i = Yenilik::JevIstemcisi.ortamdan(env: { "TYPESAFE_API_KEY" => "k", "JEV_MODEL" => "typesafe/jev-1.14" })
    assert_equal "typesafe/jev-1.14", i.model
  end

  def test_confidence_null_gelirse_en_yuksek_olasilik_kullanilir
    govde = JSON.generate(answers: { "karar" => { probabilities: { "performans" => 0.7, "guvenlik" => 0.3 }, confidence: nil } })
    k = istemci(->(*) { [200, govde] }).sec(state: "x", talimat: "y", kume: K::PROBLEMLER)
    refute k.hatali?
    assert_in_delta 0.7, k.guven
  end

  def test_hata_mesaji_okunabilir
    k = istemci(->(*) { [401, "unauthorized"] }).sec(state: "x", talimat: "y", kume: K::PROBLEMLER)
    assert_match "HTTP 401", k.hata_mesaji
    refute_match "HATA:", k.hata_mesaji
  end
end
