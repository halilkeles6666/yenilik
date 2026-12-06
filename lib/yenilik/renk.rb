# frozen_string_literal: true

module Yenilik
  # ANSI renkleri — String sınıfına monkey patch YAPMADAN, açık fonksiyonlarla.
  class Renk
    KODLAR = { kalin: 1, soluk: 2, kirmizi: 31, yesil: 32, sari: 33, mavi: 34, mor: 35, camgobegi: 36 }.freeze

    def initialize(aktif:) = @aktif = aktif

    def self.ortama_gore(cikti, env: ENV)
      new(aktif: cikti.respond_to?(:tty?) && cikti.tty? && !env.key?("NO_COLOR"))
    end

    def boya(metin, *stiller)
      return metin.to_s unless @aktif

      kodlar = stiller.map { |s| KODLAR.fetch(s) }.join(";")
      "\e[#{kodlar}m#{metin}\e[0m"
    end
  end
end
