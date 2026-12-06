#!/usr/bin/env ruby
# frozen_string_literal: true

# Yazılım Mühendisliği için Yenilik Algoritması — TRIZ × System 1 (TypeSafe Jev)
# Çalıştır: TYPESAFE_API_KEY=... ruby yenilik.rb

require_relative "lib/yenilik"

if ARGV.include?("--yardim") || ARGV.include?("-h")
  puts <<~YARDIM
    Kullanım: ruby yenilik.rb
    Ortam değişkenleri:
      TYPESAFE_API_KEY  (zorunlu) Jev API anahtarı — koda/git'e ASLA yazılmaz
      JEV_API_URL       (ops.)  varsayılan #{Yenilik::JevIstemcisi::VARSAYILAN_URL}
      JEV_MODEL         (ops.)  varsayılan #{Yenilik::JevIstemcisi::VARSAYILAN_MODEL}
      NO_COLOR          (ops.)  renkleri kapatır
  YARDIM
  exit 0
end

begin
  istemci = Yenilik::JevIstemcisi.ortamdan
rescue KeyError
  warn "🛑 TYPESAFE_API_KEY tanımlı değil. Örnek: export TYPESAFE_API_KEY=... (bkz. README.md)"
  warn "   Karar modeli olmadan sahte/rastgele cevap üretilmez (fail-closed)."
  exit 1
end

Yenilik::Oyun.new(istemci:).calistir
