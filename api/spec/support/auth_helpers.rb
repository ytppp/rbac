module AuthHelpers
  def auth_headers(user)
    token = JsonWebToken.encode_access(user.id, token_version: user.token_version)
    { "Authorization" => "Bearer #{token}" }
  end

  def json_body
    JSON.parse(response.body)
  end
end

RSpec.configure do |config|
  config.include AuthHelpers, type: :request
end
