require "rails_helper"

RSpec.describe LoginLog, type: :model do
  let(:user) { create(:user, email: "risk_user@example.com") }

  def login!(ip:, user_agent:)
    described_class.record_success(user: user, email: user.email, ip: ip, user_agent: user_agent)
  end

  describe ".record_success" do
    it "首次登录不算异常，也不发提醒" do
      expect { login!(ip: "10.0.0.1", user_agent: "Mozilla/5.0 Chrome") }
        .not_to have_enqueued_mail(UserMailer, :login_alert)

      log = described_class.recent.first
      expect(log.abnormal).to be false
      expect(log.abnormal_reason).to be_nil
    end

    it "新 IP + 新设备登录标记异常，站内信与邮件各一条" do
      login!(ip: "10.0.0.1", user_agent: "Mozilla/5.0 Chrome")

      expect { login!(ip: "8.8.8.8", user_agent: "Mozilla/5.0 Safari") }
        .to have_enqueued_mail(UserMailer, :login_alert)

      log = described_class.recent.first
      expect(log.abnormal).to be true
      expect(log.abnormal_reason).to include("首次使用该 IP 登录")
      expect(log.abnormal_reason).to include("首次使用该设备登录")
      expect(user.notifications.where(title: "异常登录提醒").count).to eq(1)
    end

    it "相同 IP 与设备再次登录不算异常" do
      login!(ip: "10.0.0.1", user_agent: "Mozilla/5.0 Chrome")

      expect { login!(ip: "10.0.0.1", user_agent: "Mozilla/5.0 Chrome") }
        .not_to have_enqueued_mail(UserMailer, :login_alert)

      expect(described_class.recent.first.abnormal).to be false
    end

    it "LOGIN_ALERT_ENABLED=false 时只记异常不发邮件" do
      login!(ip: "10.0.0.1", user_agent: "Mozilla/5.0 Chrome")
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("LOGIN_ALERT_ENABLED", "true").and_return("false")

      expect { login!(ip: "8.8.8.8", user_agent: "Mozilla/5.0 Safari") }
        .not_to have_enqueued_mail(UserMailer, :login_alert)

      expect(described_class.recent.first.abnormal).to be true
    end
  end

  describe ".record_failure" do
    it "两步验证码错误写入失败日志，后台可按原因排查" do
      log = described_class.record_failure(
        user: user,
        email: user.email,
        ip: "8.8.8.8",
        user_agent: "Mozilla/5.0 Chrome",
        reason: "两步验证码错误"
      )

      expect(log.success).to be false
      expect(log.failure_reason).to eq("两步验证码错误")
      expect(described_class.failed.search(user.email)).to include(log)
    end
  end
end
