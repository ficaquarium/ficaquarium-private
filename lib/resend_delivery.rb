require "net/http"
require "json"
require "base64"

class ResendDelivery
  ENDPOINT = URI("https://api.resend.com/emails")

  class DeliveryError < StandardError; end

  attr_accessor :settings

  def initialize(settings)
    @settings = settings
  end

  def deliver!(mail)
    payload = {
      from: mail[:from].to_s,
      to: mail.to,
      subject: mail.subject.to_s
    }
    payload[:cc] = mail.cc if mail.cc.present?
    payload[:bcc] = mail.bcc if mail.bcc.present?
    payload[:reply_to] = mail.reply_to if mail.reply_to.present?

    html = mail.html_part&.decoded
    text = mail.text_part&.decoded
    if html.nil? && text.nil?
      mail.mime_type == "text/html" ? html = mail.decoded : text = mail.decoded
    end
    payload[:html] = html if html
    payload[:text] = text if text

    attachments = mail.attachments.map do |a|
      att = {
        filename: a.filename,
        content: Base64.strict_encode64(a.decoded),
        content_type: a.mime_type
      }
      # inline images
      cid = a.content_id
      att[:content_id] = cid.to_s.gsub(/\A<|>\z/, "") if a.inline? && cid.present?
      att
    end
    payload[:attachments] = attachments if attachments.any?

    req = Net::HTTP::Post.new(ENDPOINT)
    req["Authorization"] = "Bearer #{settings.fetch(:api_key)}"
    req["Content-Type"] = "application/json"
    req.body = payload.to_json

    res = Net::HTTP.start(ENDPOINT.host, ENDPOINT.port, use_ssl: true,
                          open_timeout: 10, read_timeout: 20) { |http| http.request(req) }
    raise DeliveryError, "Resend #{res.code}: #{res.body.to_s[0, 300]}" unless res.is_a?(Net::HTTPSuccess)

    res
  end
end
