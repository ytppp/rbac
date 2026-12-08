# 邮件基类：统一发件人，模板放 app/views/<mailer_name>/
class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAIL_FROM", "no-reply@example.com")
end
