require "rails_helper"

RSpec.describe "Api::V1::PasswordResets", type: :request do
  describe "POST /api/v1/auth/password/forgot" do
    let!(:user) { create(:user, email: "reset_test@example.com") }

    it "已注册邮箱会投递重置邮件" do
      expect do
        post "/api/v1/auth/password/forgot", params: { email: "reset_test@example.com" }
      end.to have_enqueued_mail(UserMailer, :password_reset)

      expect(response).to have_http_status(:ok)
      expect(json_body["message"]).to include("重置邮件")
    end

    it "未注册邮箱不发送邮件，但提示保持一致（防邮箱探测）" do
      expect do
        post "/api/v1/auth/password/forgot", params: { email: "nobody@example.com" }
      end.not_to have_enqueued_mail(UserMailer, :password_reset)

      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /api/v1/auth/password/reset" do
    let(:user) { create(:user, email: "reset_ok@example.com") }

    def reset_token_for(user)
      user.signed_id(purpose: :password_reset, expires_in: 30.minutes)
    end

    it "token 有效时改成新密码" do
      post "/api/v1/auth/password/reset", params: {
        token: reset_token_for(user),
        password: "NewPass@123",
        password_confirmation: "NewPass@123"
      }

      expect(response).to have_http_status(:ok)
      expect(user.reload.authenticate("NewPass@123")).to be_truthy
    end

    it "token 无效时返回 422，密码不变" do
      post "/api/v1/auth/password/reset", params: {
        token: "invalid-token",
        password: "NewPass@123",
        password_confirmation: "NewPass@123"
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload.authenticate("Password@123")).to be_truthy
    end

    it "两次密码不一致时返回 422" do
      post "/api/v1/auth/password/reset", params: {
        token: reset_token_for(user),
        password: "NewPass@123",
        password_confirmation: "NewPass@456"
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_body["error"]).to include("不一致")
    end
  end
end
