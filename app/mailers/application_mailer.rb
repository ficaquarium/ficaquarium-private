class ApplicationMailer < ActionMailer::Base
  include InlineLogo

  self.delivery_job = ApplicationMailerJob

  layout "mailer"
  helper :mailer
  default from: "FicAquarium " + "<#{ArchiveConfig.RETURN_ADDRESS}>"
end
