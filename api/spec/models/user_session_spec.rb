require "rails_helper"

RSpec.describe UserSession, type: :model do
  let(:user) { create(:user) }

  describe ".purge!" do
    it "删除超过保留期的撤销会话，保留近期撤销记录" do
      old_revoked = create(:user_session, user: user, revoked_at: 31.days.ago)
      recent_revoked = create(:user_session, user: user, revoked_at: 2.days.ago)

      described_class.purge!

      expect(described_class.exists?(old_revoked.id)).to be false
      expect(described_class.exists?(recent_revoked.id)).to be true
    end

    it "删除长期无活动的会话，保留最近活跃的会话" do
      idle = create(:user_session, user: user, last_seen_at: 8.days.ago)
      active = create(:user_session, user: user, last_seen_at: 1.hour.ago)

      described_class.purge!

      expect(described_class.exists?(idle.id)).to be false
      expect(described_class.exists?(active.id)).to be true
    end

    it "返回两类删除条数" do
      create(:user_session, user: user, revoked_at: 31.days.ago)
      create(:user_session, user: user, last_seen_at: 10.days.ago)

      expect(described_class.purge!).to eq(revoked: 1, idle: 1)
    end
  end
end
