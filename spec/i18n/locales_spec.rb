require "rails_helper"

# Indonesian and English carry the same keys and the same %{placeholders}.
RSpec.describe "Locale files" do
  def flat(hash, prefix = nil)
    hash.flat_map do |key, value|
      path = [ prefix, key ].compact.join(".")
      value.is_a?(Hash) ? flat(value, path).to_a : [ [ path, value ] ]
    end.to_h
  end

  let(:en) { flat(YAML.load_file(Rails.root.join("config/locales/en.yml"))["en"]) }
  let(:id) { flat(YAML.load_file(Rails.root.join("config/locales/id.yml"))["id"]) }

  it "have the same keys" do
    expect(id.keys - en.keys).to be_empty, "only in id: #{id.keys - en.keys}"
    expect(en.keys - id.keys).to be_empty, "only in en: #{en.keys - id.keys}"
  end

  it "use the same interpolations" do
    placeholders = ->(v) { v.to_s.scan(/%\{(\w+)\}/).flatten.sort }
    mismatched = en.keys.reject { placeholders.(en[it]) == placeholders.(id[it]) }
    expect(mismatched).to be_empty
  end

  it "translate every permission and error code" do
    Policy::KEYS.each { expect(I18n.t("permissions.#{it}", locale: :id, raise: true)).to be_present }
    Rails.application.eager_load!
    # API-only errors answer through Api::Envelope, not the locale files.
    codes = ObjectSpace.each_object(Class).select { it < AppError && it.code && !it.name.to_s.start_with?("Api::") }.map(&:code).uniq
    missing = codes.reject { I18n.exists?("errors.codes.#{it}", :id) && I18n.exists?("errors.codes.#{it}", :en) }
    expect(missing).to be_empty, "untranslated error codes: #{missing.join(', ')}"
  end
end
