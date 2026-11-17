# frozen_string_literal: true

# Attach the site logo to every outgoing email as an inline (CID) image and
# expose it to the layout.
#
# The logo used to be an <img src> pointing at the public site, but Cloudflare
# serves a bot challenge (HTTP 403) to the image proxies that Gmail, Outlook and
# others use to fetch remote email images, so the logo never loaded. Shipping the
# bytes with the message sidesteps that entirely and also avoids the open-tracking
# leak a remote fetch would create.
module InlineLogo
  extend ActiveSupport::Concern

  LOGO_FILENAME = "ficaquarium-logo.png"
  LOGO_PATH = Rails.root.join("public/images/ficaquarium/logo-84.png")

  included do
    before_action :attach_inline_logo
  end

  private

  def attach_inline_logo
    return unless File.exist?(LOGO_PATH)

    attachments.inline[LOGO_FILENAME] = File.binread(LOGO_PATH)
  rescue StandardError => e
    # Never let a missing/unreadable logo stop an email going out.
    Rails.logger.warn("[mailer] could not attach inline logo: #{e.class}: #{e.message}")
  end
end
