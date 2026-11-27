require "rails_helper"

RSpec.describe User, type: :model do
  describe "昵称同步到内容署名" do
    it "改名后历史内容的 author_name 同步更新" do
      user = create(:user, name: "旧昵称")
      note = create(:note, user: user, author_name: "旧昵称")

      user.update!(name: "新昵称")

      expect(note.reload.author_name).to eq("新昵称")
    end

    it "只改邮箱时不影响内容署名" do
      user = create(:user, name: "昵称")
      note = create(:note, user: user, author_name: "昵称")

      user.update!(email: "another@example.com")

      expect(note.reload.author_name).to eq("昵称")
    end
  end
end
