require "openssl"

# Token hashing and randomness. Token digests are HMACs keyed with a pepper
# derived from secret_key_base, so a database dump alone can't verify guesses.
module Secrets
  module_function

  def digest(value) = OpenSSL::HMAC.hexdigest("SHA256", pepper, value)
  def sha256(value) = OpenSSL::Digest::SHA256.hexdigest(value)
  def token(bytes = 32) = SecureRandom.urlsafe_base64(bytes)
  def digits(n) = SecureRandom.random_number(10**n).to_s.rjust(n, "0")
  def secure_compare(a, b) = ActiveSupport::SecurityUtils.secure_compare(a.to_s, b.to_s)
  def pepper = @pepper ||= Rails.application.key_generator.generate_key("tokens/pepper", 32)
end
