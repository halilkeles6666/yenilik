# frozen_string_literal: true

module Yenilik
  # Çoklu tur için hazır senaryolar (kullanıcı kendi niyetini de yazabilir).
  SENARYOLAR = [
    "AI ile günde 10.000 satır kod üretiyoruz, code review darboğaz oldu.",
    "Uygulamam çok yavaş; ana sayfa açılışı 4 saniye sürüyor.",
    "Kampanya günlerinde trafik 20 katına çıkınca API sunucularımız çöküyor.",
    "Production'da haftada iki kez kesinti yaşıyoruz, testlerimiz flaky.",
    "Bir geliştirici API anahtarını yanlışlıkla public repoya pushladı; tekrar olmasın istiyoruz."
  ].freeze
end
