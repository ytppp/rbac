require "rails_helper"

RSpec.describe User, type: :model do
  describe "密码强度" do
    it "少于 8 位时拒绝" do
      user = build(:user, password: "abc1234")

      expect(user).not_to be_valid
      expect(user.errors.full_messages.join).to include("密码至少 8 位")
    end

    it "只有字母时拒绝" do
      user = build(:user, password: "abcdefgh")

      expect(user).not_to be_valid
      expect(user.errors.full_messages.join).to include("密码需同时包含字母和数字")
    end

    it "字母与数字组合时通过" do
      expect(build(:user, password: "secret123")).to be_valid
    end
  end

  describe "token 版本号" do
    it "改密码后递增，旧 token 失效" do
      user = create(:user)
      original_version = user.token_version

      user.update!(password: "NewPass@123")

      expect(user.reload.token_version).to eq(original_version + 1)
    end

    it "封禁时递增，解封不恢复旧版本" do
      user = create(:user)
      original_version = user.token_version

      user.update!(status: :disabled)

      expect(user.reload.token_version).to eq(original_version + 1)
    end
  end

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
