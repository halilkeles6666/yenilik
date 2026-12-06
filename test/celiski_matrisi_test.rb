# frozen_string_literal: true

require_relative "test_helper"

class CeliskiMatrisiTest < Minitest::Test
  K = Yenilik::Katalog
  M = Yenilik::CeliskiMatrisi

  def gercek_anahtarlar(kume) = kume.map(&:anahtar) - [K::DIGER_YOK]

  def test_matris_tum_problem_ve_celiskileri_kapsar
    assert_equal gercek_anahtarlar(K::PROBLEMLER).sort, M::MATRIS.keys.sort
    M::MATRIS.each_value do |satir|
      assert_equal gercek_anahtarlar(K::BOZULANLAR).sort, satir.keys.sort
    end
  end

  def test_her_hucre_gecerli_cozumlere_isaret_eder
    gecerli = gercek_anahtarlar(K::COZUMLER)
    M::MATRIS.each_value do |satir|
      satir.each_value { |cozumler| assert_empty cozumler - gecerli }
    end
  end

  def test_adaylar_5_guclu_aday_arti_diger_yok
    adaylar = M.adaylar(:gelistirme_hizi, :review_darbogazi)
    assert_equal 6, adaylar.size
    assert_equal K::DIGER_YOK, adaylar.last.anahtar
    assert_equal :kademeli_dogrulama, adaylar.first.anahtar
    assert_equal adaylar.map(&:anahtar).uniq, adaylar.map(&:anahtar)
  end

  def test_performans_bagimlilik_hucresi
    assert_equal %i[soyutlama onbellekleme onceden_yastiklama], M.onerilen(:performans, :bagimlilik)
  end

  def test_bilinmeyen_anahtar_sessiz_nil_dondurmez
    assert_raises(KeyError) { M.onerilen(:uydurma, :karmasiklik) }
    assert_raises(KeyError) { M.onerilen(:performans, :uydurma) }
  end
end
