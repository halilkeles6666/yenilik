# frozen_string_literal: true

require "yaml"

module LogVaka
  SEVIYELER = %i[DEBUG INFO WARN ERROR].freeze
  SINIFLAR = %i[kritik tanilama gurultu hicbiri].freeze

  Sablon = Data.define(:kod, :seviye, :gercek, :metin) do
    def initialize(kod:, seviye:, gercek:, metin:)
      seviye = seviye.to_sym
      gercek = gercek.to_sym
      raise ArgumentError, "bilinmeyen seviye: #{seviye}" unless SEVIYELER.include?(seviye)
      raise ArgumentError, "bilinmeyen sınıf: #{gercek}" unless SINIFLAR.include?(gercek)

      super(kod: kod.to_sym, seviye:, gercek:, metin:)
    end

    # Jev'e gönderilen örnek: yer tutucular okunur adlarla görünür, gerçek etiket gönderilmez.
    def ornek = "#{seviye} #{metin.gsub(/%\{(\w+)\}/) { "<#{Regexp.last_match(1)}>" }}"
  end

  # Ayarlar ve şablonlar data/ altından güvenle yüklenir (YAML.safe_load_file, Symbol anahtar).
  class Veri
    VARSAYILAN_KLASOR = File.expand_path("../../data", __dir__)

    attr_reader :ayar, :sablonlar

    def self.yukle(klasor = VARSAYILAN_KLASOR)
      ayar = YAML.safe_load_file(File.join(klasor, "vaka.yml"), symbolize_names: true)
      ham = YAML.safe_load_file(File.join(klasor, "sablonlar.yml"), symbolize_names: true)
      new(ayar:, sablonlar: ham.fetch(:sablonlar).map { |s| Sablon.new(**s) })
    end

    def initialize(ayar:, sablonlar:)
      @ayar = ayar
      @sablonlar = sablonlar.freeze
      kodlar = sablonlar.map(&:kod)
      raise ArgumentError, "şablon kodu tekrar ediyor" unless kodlar.uniq.size == kodlar.size

      secenek_anahtarlari = jev_secenekleri.map(&:anahtar)
      raise ArgumentError, "Jev seçeneklerinde 'hicbiri' yok" unless secenek_anahtarlari.include?(:hicbiri)
    end

    def sablon(kod) = sablonlar.detect { |s| s.kod == kod } || raise(KeyError, "şablon yok: #{kod}")

    def deger(*yol) = ayar.dig(*yol).tap { |d| raise KeyError, "ayar yok: #{yol.join('.')}" if d.nil? }

    # Önceki ödevdeki Jev istemcisi Secenek(anahtar, etiket, tanim) bekler → aynı arayüzle veriyoruz (#24 Aracı).
    def jev_secenekleri
      deger(:jev, :secenekler).map do |s|
        Yenilik::Katalog::Secenek.new(anahtar: s.fetch(:anahtar).to_sym, etiket: s.fetch(:etiket), tanim: s.fetch(:tanim))
      end
    end
  end
end
