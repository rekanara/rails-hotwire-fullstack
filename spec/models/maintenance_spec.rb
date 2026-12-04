require "rails_helper"

RSpec.describe Maintenance do
  let(:user) { create_user }

  it "purges spent and old data, keeping what is fresh" do
    UserToken.issue_link!(user, UserToken::EMAIL_VERIFY, -1.year)
    fresh = UserToken.issue_link!(user, UserToken::INVITE, 1.day)
    old_session = Session.start!(user, user_agent: "x", ip: nil).tap { it.update_columns(last_seen_at: 1.year.ago) }
    live_session = Session.start!(user, user_agent: "y", ip: nil)
    Notifier.notify([ user.id ], kind: "info", title: "Old", body: "x", dedupe_key: "old")
    user.notifications.update_all(read_at: 1.year.ago, created_at: 1.year.ago)

    result = described_class.cleanup
    expect(result[:ran]).to be(true)
    expect(result[:deleted]).to include(userTokens: 1, sessions: 1, notifications: 1)
    expect(Session.exists?(old_session.id)).to be(false)
    expect(Session.exists?(live_session.id)).to be(true)
    expect(UserToken.count).to eq(1)
    expect(fresh).to be_present
  end

  it "runs registered purgers" do
    described_class.purgers[:probe] = ->(_cutoff) { 7 }
    expect(described_class.cleanup[:deleted][:probe]).to eq(7)
  ensure
    described_class.purgers.delete(:probe)
  end

  it "skips while another connection holds the lock" do
    # A separate session (the test pool shares one connection across threads).
    db = ActiveRecord::Base.connection_db_config.configuration_hash
    other = PG.connect(host: db[:host], port: db[:port], dbname: db[:database], user: db[:username], password: db[:password], gssencmode: "disable")
    other.exec("SELECT pg_advisory_lock(#{Maintenance::LOCK_ID})")
    expect(described_class.cleanup).to include(ran: false)
  ensure
    other&.close
  end
end
