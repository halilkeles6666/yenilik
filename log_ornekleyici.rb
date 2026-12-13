#!/usr/bin/env ruby
# frozen_string_literal: true

# Vaka #6 — Log ayrıntı düzeyi: Jev + kara kutu log örnekleyici.
#   ruby log_ornekleyici.rb            → önce/sonra ölçümü (5 koşu) + Jev karnesi
#   ruby log_ornekleyici.rb --readme   → aynı ölçüm + README tablosunu günceller
#   ruby log_ornekleyici.rb oyun       → sen vs Jev: şablonları sen sınıflandır, politikan yarışsın
#   seçenekler: --satir N  --kosu K

require_relative "lib/log_vaka"

def secenek(ad)
  i = ARGV.index(ad) or return nil
  Integer(ARGV.fetch(i + 1), 10, exception: false) || abort("#{ad} için bir sayı gir (ör. #{ad} 5)")
end

if ARGV.intersect?(%w[-h --yardim])
  puts File.foreach(__FILE__, encoding: "UTF-8").drop(3).take(5).map { |s| s.sub(/^# ?/, "") }.join
  exit 0
end

anahtar = ENV.fetch("TYPESAFE_API_KEY") do
  abort <<~MESAJ
    🛑 TYPESAFE_API_KEY tanımlı değil.
       PowerShell: $env:TYPESAFE_API_KEY="..."    bash/zsh: export TYPESAFE_API_KEY=...
       Anahtar koda, README'ye veya git geçmişine yazılmaz. Jev olmadan sahte karar üretilmez (fail-closed).
  MESAJ
end

veri = LogVaka::Veri.yukle
istemci = Yenilik::JevIstemcisi.new(api_anahtari: anahtar,
                                    url: ENV.fetch("JEV_API_URL", Yenilik::JevIstemcisi::VARSAYILAN_URL),
                                    model: ENV.fetch("JEV_MODEL", Yenilik::JevIstemcisi::VARSAYILAN_MODEL))
uygulama = LogVaka::Uygulama.new(istemci:, veri:)
satir = secenek("--satir") || veri.deger(:olcum, :satir)
kosu = secenek("--kosu")
tohumlar = kosu ? (1..kosu).to_a : veri.deger(:olcum, :tohumlar)
abort "En az 5 koşu gerekir (tek koşu gürültüdür)." if ARGV.include?("--readme") && tohumlar.size < 5

if ARGV.include?("oyun")
  uygulama.oyun(tohumlar:, satir:)
else
  uygulama.olc(tohumlar:, satir:, readme: ARGV.include?("--readme") ? File.expand_path("README.md", __dir__) : nil)
end
