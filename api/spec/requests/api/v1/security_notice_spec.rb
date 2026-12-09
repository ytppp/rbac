require "rails_helper"

RSpec.describe "安全操作邮件通知", type: :request do
  let(:user) { create(:user, email: "notice_user@example.com", password: "Password@123") }

  before { ActionMailer::Base.deliveries.clear }

  def change_password!
    patch "/api/v1/profile/password",
          params: {
            current_password: "Password@123",
            password: "NewPass@123",
            password_confirmation: "NewPass@123"
          },
          headers: auth_headers(user),
          as: :json
  end

  it "修改密码后异步发出安全通知" do
    expect { change_password! }.to have_enqueued_mail(UserMailer, :security_notice)

    expect(response).to have_http_status(:ok)
  end

  it "换邮箱时通知发到旧邮箱" do
    old_email = user.email

    perform_enqueued_jobs do
      patch "/api/v1/profile",
            params: { email: "new_notice@example.com" },
            headers: auth_headers(user),
            as: :json
    end

    expect(response).to have_http_status(:ok)
    mail = ActionMailer::Base.deliveries.last
    expect(mail.to).to eq([ old_email ])
    expect(mail.subject).to include("登录邮箱已修改")
  end

  it "解绑 Passkey 后发出安全通知" do
    record = create(:webauthn_credential, user: user, nickname: "旧手机")

    expect do
      delete "/api/v1/profile/passkeys/#{record.id}", headers: auth_headers(user)
    end.to have_enqueued_mail(UserMailer, :security_notice)
  end

  it "通过邮件重置密码后发出安全通知" do
    token = user.signed_id(purpose: :password_reset, expires_in: 30.minutes)

    expect do
      post "/api/v1/auth/password/reset",
           params: { token: token, password: "NewPass@123", password_confirmation: "NewPass@123" },
           as: :json
    end.to have_enqueued_mail(UserMailer, :security_notice)
  end

  it "SECURITY_NOTICE_ENABLED=false 时不发信" do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("SECURITY_NOTICE_ENABLED", "true").and_return("false")

    expect { change_password! }.not_to have_enqueued_mail(UserMailer, :security_notice)
    expect(response).to have_http_status(:ok)
  end
end
