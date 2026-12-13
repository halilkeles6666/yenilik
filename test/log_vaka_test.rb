# frozen_string_literal: true

require_relative "test_helper"
require_relative "../lib/log_vaka"
require "tmpdir"

# Ağa çıkmayan sahte Jev: şablon başına önceden yazılmış dağılım döndürür (ördek tipleme: #sec, #model).
class SahteJev
  attr_reader :cagrilar

  def initialize(veri, dagilim = nil, &kural)
    @veri = veri
    @kural = kural || ->(sablon) { { sablon.gercek => 0.9 } }
    @cagrilar = 0
    @sabit = dagilim
  end

  def model = "jev-sahte"

  def sec(state:, talimat:, kume:)
    @cagrilar += 1
    sablon = @veri.sablonlar.detect { |s| state.include?(s.ornek) } or raise "şablon bulunamadı: #{state}"
    olas = @sabit || @kural.call(sablon)
    return Yenilik::Karar.hata("sahte ağ hatası") if olas.nil?

    tam = kume.to_h { |s| [s.anahtar, 0.0] }.merge(olas)
    Yenilik::Karar.new(olasiliklar: tam, guven: tam.values.max, sure_ms: 120, model:)
  end
end

module LogTestYardimcisi
  def veri = (@veri ||= LogVaka::Veri.yukle)
  def satir(id, sablon, seviye: veri.sablon(sablon).seviye, olay: nil, kok: false)
    LogVaka::LogSatiri.new(id:, seviye:, sablon:, metin: "#{seviye} #{sablon} #{id}", olay:, kok:)
  end

  def kara_kutu(siniflar = veri.sablonlar.to_h { |s| [s.kod, s.gercek] }, tampon: 3, pencere: 1)
    LogVaka::KaraKutu.new(siniflar:, tampon_satir: tampon, hata_sonrasi_pencere: pencere)
  end
end

class LogVeriTest < Minitest::Test
  include LogTestYardimcisi

  def test_secenekler_data_klasorunden_gelir_ve_hicbiri_icerir
    assert_equal %i[kritik tanilama gurultu hicbiri], veri.jev_secenekleri.map(&:anahtar)
  end

  def test_jeve_gonderilen_ornek_gercek_etiketi_icermez
    s = veri.sablon(:db_havuz)
    assert_equal "DEBUG db pool stats active=<aktif> waiting=<bekleyen> max=20", s.ornek
    refute_includes s.ornek, "tanilama"
  end

  def test_bilinmeyen_sablon_sessiz_nil_dondurmez
    assert_raises(KeyError) { veri.sablon(:yok) }
    assert_raises(KeyError) { veri.deger(:yok, :boyle) }
  end
end

class LogUreticiTest < Minitest::Test
  include LogTestYardimcisi

  def test_ayni_tohum_ayni_akis_farkli_tohum_farkli_akis
    a = LogVaka::Uretici.new(veri:, tohum: 7, satir: 3000).satirlar.map(&:metin)
    b = LogVaka::Uretici.new(veri:, tohum: 7, satir: 3000).satirlar.map(&:metin)
    c = LogVaka::Uretici.new(veri:, tohum: 8, satir: 3000).satirlar.map(&:metin)
    assert_equal a, b
    refute_equal a, c
  end

  def test_her_olayin_hatasi_ve_kok_nedeni_var_ve_kok_once_gelir
    u = LogVaka::Uretici.new(veri:, tohum: 3, satir: 5000, olay_sayisi: 10)
    satirlar = u.satirlar
    assert_equal 10, u.olaylar.size
    u.olaylar.each do |o|
      ilgili = satirlar.select { |s| s.olay == o.id }
      hata = ilgili.detect(&:hata?)
      kok = ilgili.detect(&:kok)
      assert hata, "olay #{o.id} hatasız"
      assert kok, "olay #{o.id} kök nedensiz"
      assert_operator kok.id, :<, hata.id
    end
  end

  def test_uzak_kok_neden_tamponun_disinda
    u = LogVaka::Uretici.new(veri:, tohum: 1, satir: 20_000, olay_sayisi: 5)
    uzak = u.olaylar.detect { |o| o.tur == :uzak_kok_neden }
    ilgili = u.satirlar.select { |s| s.olay == uzak.id }
    assert_operator ilgili.detect(&:hata?).id - ilgili.detect(&:kok).id, :>, veri.deger(:kara_kutu, :tampon_satir)
  end
end

class LogKararAyristirmaTest < Minitest::Test
  include LogTestYardimcisi

  def siniflandirici(jev) = LogVaka::Siniflandirici.new(istemci: jev, veri:)

  def test_normal_karar_sinifa_donusur
    k = siniflandirici(SahteJev.new(veri, { tanilama: 0.8, kritik: 0.2 })).karar_ver(veri.sablon(:db_havuz))
    assert_equal :tamam, k.durum
    assert_equal :tanilama, k.sinif
    assert_equal 120, k.sure_ms
  end

  def test_hicbiri_derse_sinif_uydurulmaz
    k = siniflandirici(SahteJev.new(veri, { hicbiri: 0.7, gurultu: 0.3 })).karar_ver(veri.sablon(:ham_dokum))
    assert_equal :hicbiri, k.durum
    assert_equal :hicbiri, k.sinif
    refute k.otomatik?
  end

  def test_dusuk_guven_hicbiri_gibi_davranir
    k = siniflandirici(SahteJev.new(veri, { gurultu: 0.4, tanilama: 0.35, kritik: 0.25 })).karar_ver(veri.sablon(:metrik))
    assert_equal :dusuk_guven, k.durum
    assert_equal :hicbiri, k.sinif
  end

  def test_ag_hatasi_fail_closed
    k = siniflandirici(SahteJev.new(veri) { nil }).karar_ver(veri.sablon(:saglik))
    assert_equal :hata, k.durum
    assert_equal :hicbiri, k.sinif
    assert_match "sahte ağ hatası", k.aciklama
  end

  def test_gercek_istemci_json_yanitini_ayristirir
    govde = JSON.generate(answers: { "karar" => { probabilities: { "kritik" => 0.88, "tanilama" => 0.1, "hicbiri" => 0.02 }, confidence: 0.8 } })
    gelen = nil
    istemci = Yenilik::JevIstemcisi.new(api_anahtari: "test", tasiyici: ->(_u, g, _b) { gelen = JSON.parse(g); [200, govde] })
    k = siniflandirici(istemci).karar_ver(veri.sablon(:config_degisti))
    assert_equal :kritik, k.sinif
    assert_equal %w[kritik tanilama gurultu hicbiri], gelen.dig("questions", "karar", "criteria").keys
    assert_includes gelen.fetch("state"), "config reloaded"
  end

  def test_tum_sablonlar_sablon_basina_bir_cagri
    jev = SahteJev.new(veri)
    kararlar = siniflandirici(jev).siniflandir
    assert_equal veri.sablonlar.size, jev.cagrilar
    assert_equal veri.sablonlar.map(&:kod), kararlar.map { |k| k.sablon.kod }
  end
end

class LogKaraKutuTest < Minitest::Test
  include LogTestYardimcisi

  def test_gurultu_atilir_kritik_ve_hicbiri_yazilir
    k = kara_kutu
    assert_empty k.isle(satir(1, :saglik))
    assert_equal [1], k.isle(satir(1, :config_degisti)).map(&:id)
    assert_equal [2], k.isle(satir(2, :ham_dokum)).map(&:id) # gercek: hicbiri → olduğu gibi
  end

  def test_tanilama_tamponda_bekler_hata_aninda_sirasiyla_dokulur
    k = kara_kutu
    assert_empty k.isle(satir(1, :db_havuz))
    assert_empty k.isle(satir(2, :yeniden_deneme))
    assert_equal [1, 2, 3], k.isle(satir(3, :odeme_hatasi)).map(&:id)
    assert_equal 1, k.bosaltma_sayisi
  end

  def test_tampon_halka_gibi_en_eskiyi_atar
    k = kara_kutu(tampon: 2)
    [1, 2, 3].each { |i| k.isle(satir(i, :db_havuz)) }
    assert_equal [2, 3, 4], k.isle(satir(4, :odeme_hatasi)).map(&:id)
  end

  def test_hatadan_sonra_pencere_kadar_tanilama_dogrudan_yazilir
    k = kara_kutu(pencere: 2)
    k.isle(satir(1, :odeme_hatasi))
    assert_equal [2], k.isle(satir(2, :db_havuz)).map(&:id)
    assert_equal [3], k.isle(satir(3, :db_havuz)).map(&:id)
    assert_empty k.isle(satir(4, :db_havuz))
  end

  def test_error_jev_gurultu_dese_bile_atilmaz
    k = kara_kutu({ odeme_hatasi: :gurultu })
    assert_equal [1], k.isle(satir(1, :odeme_hatasi)).map(&:id)
  end

  def test_karari_olmayan_sablon_guvenli_tarafta_yazilir
    assert_equal [1], kara_kutu({}).isle(satir(1, :metrik)).map(&:id)
  end
end

class LogOlcumTest < Minitest::Test
  include LogTestYardimcisi

  def setup
    @olcum = LogVaka::Olcum.new(veri:)
    @uretici = LogVaka::Uretici.new(veri:, tohum: 2, satir: 6000, olay_sayisi: 10)
  end

  def test_debug_hepsini_teshis_eder_warn_hicbirini
    debug = @olcum.kos(LogVaka::HepsiniYaz.new, @uretici, tohum: 2)
    warn = @olcum.kos(LogVaka::SabitSeviye.new(esik: :WARN), @uretici, tohum: 2)
    assert_equal 10, debug.teshis
    assert_equal 0, warn.teshis
    assert_equal @uretici.satirlar.sum { |s| s.metin.bytesize + 1 }, debug.bayt
  end

  def test_kara_kutu_diski_azaltir_teshisi_korur
    debug = @olcum.kos(LogVaka::HepsiniYaz.new, @uretici, tohum: 2)
    kk = @olcum.kos(kara_kutu(veri.sablonlar.to_h { |s| [s.kod, s.gercek] }, tampon: 400, pencere: 40), @uretici, tohum: 2)
    assert_operator kk.bayt, :<, debug.bayt * 0.5
    assert_operator kk.teshis_orani, :>=, 0.7
    assert_in_delta 1.0, kk.kritik_orani
  end

  def test_jev_her_seye_hicbiri_derse_hicbir_satir_kaybolmaz
    hepsi_hicbiri = veri.sablonlar.to_h { |s| [s.kod, :hicbiri] }
    debug = @olcum.kos(LogVaka::HepsiniYaz.new, @uretici, tohum: 2)
    kk = @olcum.kos(kara_kutu(hepsi_hicbiri), @uretici, tohum: 2)
    assert_equal debug.bayt, kk.bayt
    assert_equal debug.teshis, kk.teshis
  end

  def test_aylik_maliyet_formulu
    s = LogVaka::KosuSonucu.new(politika: "x", tohum: 1, satir: 1000, yazilan: 1000, bayt: 100_000, yazma_ms: 1.0,
                                teshis: 0, olay: 0, kritik_korunan: 0, kritik_toplam: 0)
    beklenen = 100.0 * 2000 * 30 * 24 * 3600 / 1024**3 * 0.50
    assert_in_delta beklenen, @olcum.usd_ay(s), 0.001
  end

  def test_istatistik
    assert_in_delta 3.0, LogVaka::Istatistik.ortalama([1, 3, 5])
    assert_in_delta 2.0, LogVaka::Istatistik.sapma([1, 3, 5])
    assert_in_delta 0.0, LogVaka::Istatistik.sapma([4])
  end
end

class LogUygulamaTest < Minitest::Test
  include LogTestYardimcisi

  def uygulama(girdi = "", jev: SahteJev.new(veri))
    cikti = StringIO.new
    [LogVaka::Uygulama.new(istemci: jev, veri:, giris: StringIO.new(girdi), cikti:, renk: Yenilik::Renk.new(aktif: false)), cikti]
  end

  def test_olcum_akisi_tablo_karne_ve_ms_basar
    app, cikti = uygulama
    sonuclar = app.olc(tohumlar: [1, 2, 3, 4, 5], satir: 2000)
    assert_equal 15, sonuclar.size
    metin = cikti.string
    assert_match "[  120 ms]", metin
    assert_match "Jev karnesi", metin
    assert_match "Sonra: Jev + kara kutu", metin
    assert_match "5 koşu ort. ± std", metin
  end

  def test_readme_isaretler_arasini_gunceller
    Dir.mktmpdir do |d|
      yol = File.join(d, "README.md")
      File.write(yol, "# Başlık\n<!-- OLCUM:BASLA -->\neski\n<!-- OLCUM:BITIR -->\nalt kısım\n")
      app, = uygulama
      app.olc(tohumlar: [1, 2, 3, 4, 5], satir: 1500, readme: yol)
      yeni = File.read(yol)
      refute_includes yeni, "eski"
      assert_includes yeni, "| ↑ Gözlemlenebilirlik"
      assert_includes yeni, "alt kısım"
      assert_equal 1, yeni.scan("<!-- OLCUM:BASLA -->").size
    end
  end

  def test_oyun_karnesi_ve_yaris
    girdiler = (%w[2 2 1 2 3 3 4 1] + ["x", "9"]).first(8).join("\n") + "\n" # Jev ile birebir aynı etiketler
    app, cikti = uygulama(girdiler)
    app.oyun(tohumlar: [1, 2, 3, 4, 5], satir: 1500)
    metin = cikti.string
    assert_match "KARNE — Sen vs Jev", metin
    assert_match "Toplam ceza: 0", metin
    assert_match "Jev'in İkizi", metin
  end

  def test_her_seye_tanilama_diyen_kritik_kaybi_rozeti_alir
    app, cikti = uygulama((["2"] * 8).join("\n") + "\n")
    app.oyun(tohumlar: [1, 2, 3, 4, 5], satir: 4000)
    assert_match "Kritik Kaçıran", cikti.string
    assert_match "kritik korunan %", cikti.string
  end

  def test_oyunda_gecersiz_girdi_tekrar_sorulur
    girdiler = (["abc", "08", "0"] + %w[2 2 1 2 3 3 4 1]).join("\n") + "\n"
    app, cikti = uygulama(girdiler)
    app.oyun(tohumlar: [1, 2, 3, 4, 5], satir: 1500)
    assert_equal 3, cikti.string.scan("1-4 arası bir sayı gir").size
  end
end
