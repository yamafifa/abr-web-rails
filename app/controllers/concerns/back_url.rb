# 編集・削除のあとに戻る URL を扱う
module BackUrl
  extend ActiveSupport::Concern

  private

  # 戻り先は、このサイトの中のパスだけを許す（外のサイトへ飛ばされないように）。許すときは、元の文字列のまま返す
  def safe_back(back)
    back.is_a?(String) && inside_path?(back) ? back : root_path
  end

  # ブラウザは「\」を「/」と読み、タブと改行を読み飛ばすので、「/\evil.example」も外のサイトになる
  # 「/.//evil.example」も、縮めると「//evil.example」になる。そのため、先頭だけでなくパスのどこにも // を許さない
  # ? と # より後ろはパスではないので、// や \ があってもよい
  def inside_path?(back)
    return false if !back.start_with?("/") || back.match?(/[[:cntrl:]]/)

    !back[/\A[^?#]*/].tr("\\", "/").include?("//") && redirectable?(back)
  end

  # URL として読めない値（エンコードしていない日本語など）は、redirect_to が例外にする
  # 更新・削除が済んだあとに 500 にならないように、先に調べる
  def redirectable?(back)
    URI("http://localhost#{back}").present?
  rescue URI::Error
    false
  end
end
