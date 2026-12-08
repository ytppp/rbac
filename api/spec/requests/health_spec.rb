require "rails_helper"

RSpec.describe "GET /health", type: :request do
  # 队列状态依赖 Redis 里的真实数据，用例里统一打桩，保证结果稳定
  def stub_redis_queue(size:, latency:)
    require "sidekiq/api"

    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("REDIS_URL").and_return("redis://localhost:6379/0")
    allow(Sidekiq).to receive(:redis) { |&block| block.call(double(ping: "PONG")) }
    allow(Sidekiq::Queue).to receive(:new).and_return(double(size: size, latency: latency))
  end

  it "依赖正常时返回 ok 与各组件状态" do
    stub_redis_queue(size: 3, latency: 0.5)

    get "/health"

    expect(response).to have_http_status(:ok)
    expect(json_body["status"]).to eq("ok")
    expect(json_body["checks"].map { |check| check["name"] }).to include("database", "redis", "sidekiq_queue")
    # 指标用于监控画趋势：数据库延迟与队列积压
    expect(json_body["metrics"]["database_latency_ms"]).to be_a(Numeric)
    expect(json_body.dig("metrics", "queue", "size")).to eq(3)
  end

  it "队列积压时返回 503，并在 detail 里说明积压量" do
    stub_redis_queue(size: 5000, latency: 900.0)

    get "/health"

    expect(response).to have_http_status(:service_unavailable)
    expect(json_body["status"]).to eq("error")

    queue_check = json_body["checks"].find { |check| check["name"] == "sidekiq_queue" }
    expect(queue_check["ok"]).to be(false)
    expect(queue_check["detail"]).to include("size=5000")
  end
end
