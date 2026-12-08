require "rails_helper"

RSpec.describe AlertNotifier do
  it "未配置 webhook 时只写日志，不入队" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("ALERT_WEBHOOK_URL").and_return(nil)

    expect do
      described_class.notify(event: "demo", message: "测试告警")
    end.not_to have_enqueued_job(AlertWebhookJob)
  end

  it "配置 webhook 时把告警交给后台任务" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("ALERT_WEBHOOK_URL").and_return("https://alert.example.com/hook")

    expect do
      described_class.notify(event: "demo", message: "测试告警", details: { queue: "default" })
    end.to have_enqueued_job(AlertWebhookJob)
  end
end
