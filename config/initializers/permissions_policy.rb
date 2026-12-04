# Browser features this app never uses are switched off.
Rails.application.config.permissions_policy do |policy|
  policy.camera      :none
  policy.gyroscope   :none
  policy.microphone  :none
  policy.usb         :none
  policy.payment     :none
  policy.geolocation :none
end
