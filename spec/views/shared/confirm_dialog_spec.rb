require "rails_helper"

# 開いたときに選ばれるボタン（autofocus）だけを見る。ブラウザでの動きは、ここでは確かめられない
RSpec.describe "shared/_confirm_dialog", :no_db do
  def focused_button(danger:)
    html = ApplicationController.render(
      inline: '<%= render(layout: "shared/confirm_dialog", locals: { title: "題名", confirm_label: "確定する", danger: }) { "本文" } %>',
      locals: { danger: }
    )
    Nokogiri::HTML5.fragment(html).css("button[autofocus]").map(&:text)
  end

  it "取り消せない操作では「キャンセル」を選んでおく" do
    expect(focused_button(danger: true)).to eq [ "キャンセル" ]
  end

  it "取り消せる操作では、確定のボタンを選んでおく" do
    expect(focused_button(danger: false)).to eq [ "確定する" ]
  end
end
