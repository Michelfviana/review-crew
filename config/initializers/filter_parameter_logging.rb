# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :diff, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc
]

# Rails filters query strings before decoding the parameter names.
Rails.application.config.filter_parameters << lambda do |key, value|
  # Keys can be Symbols too (attribute hashes), not only request Strings.
  key = key.to_s
  if key.include?("%") && URI::DEFAULT_PARSER.unescape(key).casecmp?("token") && value.is_a?(String)
    value.replace("[FILTERED]")
  end
end
