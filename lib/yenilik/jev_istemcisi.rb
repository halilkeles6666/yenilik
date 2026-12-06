# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

module Yenilik
  # TypeSafe Jev (System 1) Choice istemcisi — sadece standart kütüphane.
  # Doküman: https://docs.typesafe.ai/primitives/choice  (POST /v1/systemone)
  class JevIstemcisi
    VARSAYILAN_URL = "https://api.typesafe.ai/v1/systemone"
    VARSAYILAN_MODEL = "jev-latest"
    SORU_ID = "karar"

    class Hata < StandardError; end

    # Ağ katmanı enjekte edilebilir: testlerde gerçek HTTP yerine sahte (fake) taşıyıcı verilir.
    # Taşıyıcı: ->(uri, govde, basliklar) { [http_kodu(Integer), yanit_govdesi(String)] }
    def self.ortamdan(env: ENV, tasiyici: nil)
      new(
        api_anahtari: env.fetch("TYPESAFE_API_KEY"),
        url: env.fetch("JEV_API_URL", VARSAYILAN_URL),
        model: env.fetch("JEV_MODEL", VARSAYILAN_MODEL),
        tasiyici:
      )
    end

    attr_reader :model

    def initialize(api_anahtari:, url: VARSAYILAN_URL, model: VARSAYILAN_MODEL, tasiyici: nil, saat: nil)
      raise ArgumentError, "API anahtarı boş olamaz" if api_anahtari.to_s.strip.empty?

      @api_anahtari = api_anahtari
      @uri = URI(url)
      @model = model
      @tasiyici = tasiyici || method(:http_post)
      @saat = saat || -> { Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond) }
    end

    # state: kullanıcının niyeti + bağlam (String)
    # kume: Katalog::Secenek dizisi
    # Dönüş: Karar (hata durumunda Karar.hata → fail-closed)
    def sec(state:, talimat:, kume:)
      govde = JSON.generate(
        model: @model,
        state:,
        questions: { SORU_ID => { type: "choice", instructions: talimat, criteria: Katalog.kriterler(kume) } }
      )
      basla = @saat.call
      kod, yanit = @tasiyici.call(@uri, govde, basliklar)
      sure_ms = (@saat.call - basla).round
      cozumle(kod, yanit, kume, sure_ms)
    rescue StandardError => e
      # Fail-closed: ağ/JSON/şema hatası asla sessizce "rastgele cevap"a dönüşmez.
      Karar.hata("#{e.class}: #{e.message}", sure_ms: sure_ms || 0)
    end

    private

    def basliklar
      { "Authorization" => "Bearer #{@api_anahtari}", "Content-Type" => "application/json" }
    end

    def cozumle(kod, yanit, kume, sure_ms)
      raise Hata, "HTTP #{kod}: #{yanit.to_s[0, 200]}" unless (200..299).cover?(kod)

      veri = JSON.parse(yanit) # String anahtarlar: dış dünya (JSON) sınırı
      cevap = veri.dig("answers", SORU_ID) or raise Hata, "Yanıtta answers.#{SORU_ID} yok"
      ham = cevap.fetch("probabilities")
      gecerli = kume.map(&:anahtar)

      olasiliklar = gecerli.to_h { |a| [a, Float(ham.fetch(a.to_s, 0.0))] }
      raise Hata, "Olasılıklar kümeyle eşleşmedi" if olasiliklar.values.sum <= 0.0

      Karar.new(olasiliklar:, guven: Float(cevap.fetch("confidence", nil) || olasiliklar.values.max),
                sure_ms:, model: veri.fetch("model", @model))
    end

    def http_post(uri, govde, basliklar)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = 5
      http.read_timeout = 15
      istek = Net::HTTP::Post.new(uri, basliklar)
      istek.body = govde
      yanit = http.request(istek)
      [yanit.code.to_i, yanit.body]
    end
  end
end
