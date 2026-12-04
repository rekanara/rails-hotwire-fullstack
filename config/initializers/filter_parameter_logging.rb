# Kept out of logs, Sentry and the error pages.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :code, :backup_code, :backupCode, :csv
]
