require "rails_helper"

RSpec.describe BackUrl, :no_db do
  subject(:host) do
    Class.new do
      include BackUrl
      def root_path = "/"
      public :safe_back
    end.new
  end

  [
    "/",
    "/?city=x&page=2",
    "/es?town=%E4%B8%8A%E5%8C%97%E6%B2%A2&per=30&after=131016_0001001_006_001_",
    "/?city=//x",
    "/?city=a\\b"
  ].each do |back|
    it "サイトの中のパスはそのまま（#{back.inspect}）" do
      expect(host.safe_back(back)).to eq back
    end
  end

  # ブラウザが、外のサイト（または // で始まるパス）と読む値
  [
    "//evil.example",
    "/\\evil.example",
    "/\t/evil.example",
    "/\n/evil.example",
    "/\r/evil.example",
    "/\r\\evil.example",
    "\t//evil.example",
    "/.//evil.example",
    "/x/..//evil.example",
    "/x/..\\\\evil.example",
    "/%2e//evil.example",
    "/x/%2e%2e//evil.example",
    "/x/%2E.//evil.example",
    "/..//evil.example",
    "/.//evil.example?city=x",
    "//localhost/x",
    "/\\localhost/x",
    "//",
    "/\\"
  ].each do |back|
    it "外のサイトと読まれる書き方は / にする（#{back.inspect}）" do
      expect(host.safe_back(back)).to eq "/"
    end
  end

  # 後ろの 3 つは、そのまま redirect_to に渡すと例外になる値（更新・削除が済んだあとに 500 になる）
  [ "https://evil.example", "javascript:alert(1)", "", nil, [ "/" ], "x\n/es", "/?city=世田谷", "/\u0001", "/%zz" ].each do |back|
    it "外のサイトや、おかしな値は / にする（#{back.inspect}）" do
      expect(host.safe_back(back)).to eq "/"
    end
  end
end
