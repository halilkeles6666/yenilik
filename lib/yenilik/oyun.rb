# frozen_string_literal: true

module Yenilik
  # 4 adımlı akış: Niyet → Problem → Çelişki + TRIZ Çözüm → Karne.
  # Giriş/çıkış ve istemci enjekte edilir → tüm akış ağsız test edilebilir.
  class Oyun
    class Cikis < StandardError; end

    def initialize(istemci:, giris: $stdin, cikti: $stdout, renk: Renk.ortama_gore(cikti))
      @istemci = istemci
      @giris = giris
      @cikti = cikti
      @renk = renk
      @genel = []
    end

    def calistir
      karsilama
      loop do
        niyet = niyet_al
        sonuclar = tur(niyet)
        @genel.concat(sonuclar)
        @cikti.puts Karne.new(sonuclar, renk: @renk, niyet:) unless sonuclar.empty?
        genel_durum
        break unless evet_mi?("\nYeni tur / senaryo? (e/h): ")
      end
      @cikti.puts @renk.boya("Görüşmek üzere — doğru yerde sabır, doğru yerde hız. 👋", :mor)
    rescue Cikis, Interrupt
      @cikti.puts "\nÇıkış yapıldı."
    end

    # Tek tur; puanlanan adım sonuçlarını döndürür (fail-closed ile erken bitebilir).
    def tur(niyet)
      sonuclar = []

      # Adım 2 — Problem
      problem_sonuc = adim(:problem, Katalog::PROBLEMLER, niyet,
                           baslik: "Adım 2 — Hangi problemi İYİLEŞTİRMEK istiyorsun?",
                           talimat: "Which software engineering problem does the developer most want to improve?")
      sonuclar << problem_sonuc
      problem = etkin_secim(problem_sonuc) or return fail_closed_bitir(sonuclar, "problem")

      # Adım 3a — Çelişki (bozulan parametre)
      baglam = "#{niyet}\nİyileştirilecek problem: #{Katalog.etiket(Katalog::PROBLEMLER, problem)}"
      celiski_sonuc = adim(:celiski, Katalog::BOZULANLAR, baglam,
                           baslik: "Adım 3 — Bu problemi çözerken ne BOZULUR / negatif etkilenir?",
                           talimat: "When fixing this problem, which parameter is most likely to get worse (the TRIZ contradiction)?")
      sonuclar << celiski_sonuc
      bozulan = etkin_secim(celiski_sonuc) or return fail_closed_bitir(sonuclar, "çelişki")

      # Adım 3b — TRIZ çözüm adayları (çelişki matrisinden)
      adaylar = CeliskiMatrisi.adaylar(problem, bozulan)
      baglam += "\nÇelişki (kötüleşen): #{Katalog.etiket(Katalog::BOZULANLAR, bozulan)}"
      sonuclar << adim(:cozum, adaylar, baglam,
                       baslik: "Adım 3 — Bu çelişkiyi aşan TRIZ çözümü hangisi?",
                       talimat: "Which solution best resolves this contradiction without sacrificing the improved problem?")
      sonuclar
    end

    private

    def karsilama
      @cikti.puts @renk.boya("⚡ Yazılım Mühendisliği için Yenilik Algoritması — TRIZ × System 1 (Jev)", :kalin, :camgobegi)
      @cikti.puts "Her adımda sen seçiyorsun; karar modeli aynı kümeden PARALELDE seçiyor (cevabı karnede görürsün)."
      @cikti.puts @renk.boya("Model: #{@istemci.model}", :soluk)
    end

    def niyet_al
      @cikti.puts "\n#{@renk.boya('Adım 1 — Niyet / Problem girişi', :kalin)}"
      SENARYOLAR.each.with_index(1) { |s, i| @cikti.puts "  #{i}) #{s}" }
      @cikti.puts "  0) Kendi niyetimi yazacağım"
      secim = sayi_al("Senaryo seç (0-#{SENARYOLAR.size}): ", 0..SENARYOLAR.size)
      return SENARYOLAR.fetch(secim - 1) unless secim.zero?

      loop do
        metin = satir_oku("Niyetin / yaşadığın problem: ").strip
        return metin unless metin.empty?

        @cikti.puts @renk.boya("Boş olamaz.", :kirmizi)
      end
    end

    # Model çağrısı thread'de başlar, kullanıcı aynı anda seçer → paralel ve kör karşılaştırma.
    def adim(ad, kume, state, baslik:, talimat:)
      model_isi = Thread.new { @istemci.sec(state:, talimat:, kume:) }
      @cikti.puts "\n#{@renk.boya(baslik, :kalin)}"
      kume.each.with_index(1) { |s, i| @cikti.puts "  #{i}) #{s.etiket} — #{@renk.boya(s.tanim, :soluk)}" }
      kullanici = kume.fetch(sayi_al("Seçimin (1-#{kume.size}): ", 1..kume.size) - 1).anahtar
      karar = model_isi.value
      if karar.hatali?
        @cikti.puts @renk.boya("  ⚠ Model cevap veremedi — fail-closed (#{karar.hata_mesaji[0, 160]})", :sari)
      else
        @cikti.puts @renk.boya("  ✓ Model kararını verdi (karnede açılacak).", :soluk)
      end
      Puanlama::AdimSonucu.new(adim: ad, kume:, kullanici:, karar:)
    end

    # Akışı hangi seçimle sürdüreceğiz? Kullanıcının seçimi; o "diğer/yok" ise modelin
    # emin olduğu seçim; ikisi de yoksa nil → fail-closed (uydurma yol yok).
    def etkin_secim(sonuc)
      return sonuc.kullanici unless sonuc.kullanici == Katalog::DIGER_YOK
      return nil if Puanlama.fail_closed?(sonuc.karar)

      secim = sonuc.karar.secim
      @cikti.puts @renk.boya("  ↪ Sen 'Diğer/Hiçbiri' dedin; akış modelin seçimiyle sürüyor: #{Katalog.etiket(sonuc.kume, secim)}", :sari)
      secim
    end

    def fail_closed_bitir(sonuclar, asama)
      @cikti.puts @renk.boya(
        "\n🛑 FAIL-CLOSED: #{asama} için sabit kümede doğru cevap yok (sen ve/veya model 'Diğer/Hiçbiri' / düşük güven).\n" \
        "   Tahmin yürütmek yerine tur burada durduruldu; bu durum insan incelemesine gider. Karne kısmi basılıyor.", :sari
      )
      sonuclar
    end

    def genel_durum
      return if @genel.empty?

      @cikti.puts @renk.boya(
        "📈 Genel (tüm turlar): #{Puanlama.toplam(@genel)} / #{Puanlama.azami_puan(@genel)} — #{Puanlama.seviye(@genel)}", :kalin
      )
    end

    def sayi_al(soru, aralik)
      loop do
        girdi = satir_oku(soru).strip
        sayi = Integer(girdi, exception: false)
        return sayi if sayi && aralik.cover?(sayi)

        @cikti.puts @renk.boya("Geçersiz seçim: #{girdi.inspect}. #{aralik.min}-#{aralik.max} arası bir sayı gir.", :kirmizi)
      end
    end

    def evet_mi?(soru) = satir_oku(soru).strip.downcase.start_with?("e", "y")

    def satir_oku(soru)
      @cikti.print soru
      satir = @giris.gets or raise Cikis
      # Windows konsolu UTF-8 dışı kodlama verebilir; JSON'a geçersiz bayt gitmesin.
      satir.encode(Encoding::UTF_8, invalid: :replace, undef: :replace, replace: "?").scrub("?")
    end
  end
end
