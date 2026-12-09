# Passkey（WebAuthn）凭证：一个用户可以绑定多台设备，登录时用私钥签名挑战
class WebauthnCredential < ApplicationRecord
  belongs_to :user

  validates :external_id, presence: true, uniqueness: true
  validates :public_key, presence: true
  validates :sign_count, numericality: { greater_than_or_equal_to: 0 }
  validates :nickname, length: { maximum: 40 }, allow_nil: true

  normalizes :nickname, with: ->(value) { value.to_s.strip.presence }

  scope :recent, -> { order(created_at: :desc) }
end
