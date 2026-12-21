require "rails_helper"
require "socket"

# Elasticsearch の応答がおかしいときの動き。決まった応答を返すだけの偽のサーバーを使う
RSpec.describe SearchRsdtEs, :no_db do
  after do
    @thread&.kill
    @server&.close
  end

  # 偽のサーバーに検索を 1 回送り、画面に出すエラーの文を返す
  def error_for(raw_response)
    @server = TCPServer.new("127.0.0.1", 0)
    @thread = Thread.new do
      loop do
        socket = @server.accept
        length = 0
        while (line = socket.gets) && line != "\r\n"
          length = line.split(":").last.to_i if line.downcase.start_with?("content-length:")
        end
        socket.read(length)
        socket.write(raw_response)
        socket.close
      end
    end
    client = EsClient.new(url: "http://127.0.0.1:#{@server.addr[1]}")
    result = described_class.new(client:).call(criteria: criteria, per_page: 10)
    expect([ result.rows, result.total ]).to eq [ [], 0 ]
    result.error
  end

  def http(body, status: "200 OK", length: body.bytesize)
    "HTTP/1.1 #{status}\r\nContent-Length: #{length}\r\nConnection: close\r\n\r\n#{body}"
  end

  unreadable = "Elasticsearch の応答を読めませんでした: "

  {
    "JSON でない" => "<html>",
    "JSON でない（日本語）" => "だめ",
    "空" => "",
    "null" => "null",
    "配列" => "[]",
    "検索結果が入っていない" => "{}",
    "検索結果の形が違う" => '{"hits":1}',
    "件数が無い" => '{"hits":{"hits":[]}}',
    "中の 1 件がオブジェクトでない" => '{"hits":{"total":{"value":1},"hits":[1]}}',
    "中の 1 件に中身が無い" => '{"hits":{"total":{"value":1},"hits":[{}]}}'
  }.each do |name, body|
    it "応答がおかしいとき、読めなかったことを伝える（#{name}）" do
      expect(error_for(http(body))).to start_with(unreadable)
    end
  end

  it "応答が途中で切れたとき、読めなかったことを伝える" do
    expect(error_for(http('{"hits"', length: 999))).to start_with(unreadable)
  end

  it "分けて送る形（chunked）の応答が途中で切れたとき、読めなかったことを伝える" do
    raw = "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n64\r\n{\"hits\""
    expect(error_for(raw)).to start_with(unreadable)
  end

  it "分けて送る形（chunked）の長さが日本語のとき、読めなかったことを伝える" do
    expect(error_for("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\nだめ\r\n")).to start_with(unreadable)
  end

  it "最後の行より後ろから探したときは、0 行で、次へは無い" do
    client = instance_double(EsClient, post: { "hits" => { "total" => { "value" => 5 }, "hits" => [] } }, get: { "rsdt_1" => {} })
    result = described_class.new(client:).call(criteria: criteria, per_page: 10, after: "999999_9999999_999_999_")
    expect([ result.rows, result.total, result.next_key, result.error ]).to eq [ [], 5, nil, nil ]
  end

  it "HTTP でない応答のとき、読めなかったことを伝える" do
    expect(error_for("hello\r\n\r\n")).to start_with(unreadable)
  end

  it "404 と 500 は、それぞれの文のまま（日本語の本文も出せる）" do
    expect(error_for(http("{}", status: "404 Not Found"))).to include("npm run es:index")
    expect(error_for(http("だめ", status: "500 Internal Server Error"))).to eq "Elasticsearch が 500 を返しました: だめ"
  end
end
