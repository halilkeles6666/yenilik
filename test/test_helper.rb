# frozen_string_literal: true

require "minitest/autorun"
require "stringio"
require "json"
require_relative "../lib/yenilik"

module TestYardimcilari
  def karar(olasiliklar, sure_ms: 180, guven: 0.8)
    Yenilik::Karar.new(olasiliklar:, guven:, sure_ms:, model: "jev-test")
  end

  def sonuc(adim, kume, kullanici, olasiliklar, **)
    Yenilik::Puanlama::AdimSonucu.new(adim:, kume:, kullanici:, karar: karar(olasiliklar, **))
  end

  # Ağsız sahte istemci: kümeye göre önceden yazılmış olasılıkları döndürür.
  class SahteIstemci
    attr_reader :model, :cagrilar

    def initialize(problem:, celiski:, cozum:)
      @cevaplar = { problem:, celiski:, cozum: }
      @model = "jev-sahte"
      @cagrilar = []
    end

    def sec(state:, talimat:, kume:)
      @cagrilar << { state:, talimat:, kume: kume.map(&:anahtar) }
      adim = if kume.equal?(Yenilik::Katalog::PROBLEMLER) then :problem
             elsif kume.equal?(Yenilik::Katalog::BOZULANLAR) then :celiski
             else :cozum
             end
      olasiliklar = @cevaplar.fetch(adim)
      return Yenilik::Karar.hata("sahte hata") if olasiliklar.nil?

      Yenilik::Karar.new(olasiliklar:, guven: 0.8, sure_ms: 150, model: @model)
    end
  end
end
