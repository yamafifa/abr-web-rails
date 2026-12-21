require "net/http"

# Elasticsearch の REST API を呼ぶ（gem は入れず、Ruby 標準の Net::HTTP を使う）
# 接続先は環境変数 ES_URL。無ければ abr-batch の compose.yaml の http://127.0.0.1:9200
class EsClient
  # 接続できない・エラーが返った・応答を読めないとき
  class Error < StandardError; end
  # 404（インデックスが無いなど）
  class NotFound < Error; end
  # 応答を読めない（途中で切れた・時間切れ・JSON でない・思っていた形と違う）
  class Unreadable < Error
    # reason には応答の一部が入ることがあるので、UTF-8 として読めない文字を置きかえる
    def initialize(reason) = super("Elasticsearch の応答を読めませんでした: #{EsClient.utf8(reason)[0, 300]}")
  end

  # Net::HTTP の本文は文字コードの印が無い（バイナリ）ので、UTF-8 にする。しないと、日本語の文とつなげない
  def self.utf8(str) = str.to_s.dup.force_encoding(Encoding::UTF_8).scrub

  def initialize(url: ENV.fetch("ES_URL", "http://127.0.0.1:9200"))
    @uri = URI(url)
  end

  def post(path, body) = request(Net::HTTP::Post.new(path, "Content-Type" => "application/json"), body.to_json)
  def get(path) = request(Net::HTTP::Get.new(path))

  private

  def request(req, body = nil)
    req.body = body if body
    res = Net::HTTP.start(@uri.host, @uri.port, open_timeout: 2, read_timeout: 10) { it.request(req) }
    raise NotFound, "Elasticsearch が 404 を返しました（#{req.path}）" if res.is_a?(Net::HTTPNotFound)

    text = self.class.utf8(res.body)
    raise Error, "Elasticsearch が #{res.code} を返しました: #{text[0, 300]}" unless res.is_a?(Net::HTTPSuccess)

    json = JSON.parse(text)
    json.is_a?(Hash) ? json : raise(Unreadable, "JSON のオブジェクトではありません")
  rescue JSON::ParserError, EOFError, Net::ReadTimeout, Net::ProtocolError, Net::HTTPBadResponse, Net::HTTPHeaderSyntaxError, Zlib::Error => e
    raise Unreadable, e.message
  rescue SystemCallError, IOError, Timeout::Error, SocketError => e
    raise Error, "Elasticsearch に接続できません（#{@uri}）: #{e.message}"
  end
end
