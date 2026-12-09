require "rails_helper"

RSpec.describe SecurityEvent, type: :model do
  let(:user) { create(:user) }

  describe ".purge!" do
    it "删除超过保留期的流水，保留近期记录" do
      old = create(:security_event, user: user, created_at: 91.days.ago)
      recent = create(:security_event, user: user, created_at: 10.days.ago)

      expect(described_class.purge!).to eq(1)
      expect(described_class.exists?(old.id)).to be false
      expect(described_class.exists?(recent.id)).to be true
    end
  end
end
