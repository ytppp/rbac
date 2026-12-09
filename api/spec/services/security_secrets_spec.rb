require "rails_helper"

RSpec.describe SecuritySecrets do
  let(:secret) { "a" * 64 }
  let(:valid_env) { { "SECRET_KEY_BASE" => secret, "JWT_SECRET" => secret } }

  it "密钥齐全且长度足够时通过" do
    expect(described_class.validate!(valid_env)).to be true
  end

  it "仍是模板占位值时拒绝启动" do
    env = valid_env.merge("JWT_SECRET" => "please-change-me")

    expect { described_class.validate!(env) }
      .to raise_error(RuntimeError, /JWT_SECRET 未配置或仍为示例值/)
  end

  it "未配置时拒绝启动" do
    env = valid_env.except("SECRET_KEY_BASE")

    expect { described_class.validate!(env) }
      .to raise_error(RuntimeError, /SECRET_KEY_BASE 未配置/)
  end

  it "长度不足时拒绝启动" do
    env = valid_env.merge("JWT_SECRET" => "short-secret")

    expect { described_class.validate!(env) }
      .to raise_error(RuntimeError, /JWT_SECRET 长度不足/)
  end
end
