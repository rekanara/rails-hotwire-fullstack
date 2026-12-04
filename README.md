# rails-hotwire-fullstack

(Full README written in the docs phase.)

## Removing the JSON API

The mobile JSON API (`/api/v1`, JWT + rotating refresh tokens, same contract
as railsvite-fullstack) is isolated: nothing outside these paths depends on
it. To drop it:

```sh
git rm -r app/controllers/api app/models/api spec/api config/openapi \
          config/routes/api.rb config/initializers/api.rb
sed -i '' '/draw :api/d;/JSON API for mobile clients/d' config/routes.rb   # GNU sed: sed -i
sed -i '' '/rack-cors/d' Gemfile && bundle install
bin/rails db:migrate   # nothing to migrate; the refresh_tokens table may stay or be dropped
bundle exec rspec      # the web suite passes on its own
```

Optional clean-up: drop the `refresh_tokens` table with a migration
(`drop_table :refresh_tokens`), remove `CORS_ORIGIN` from `.env.example`, and
the two comments that mention `Api::` (`app/models/session.rb`,
`app/controllers/application_controller.rb`). The `jwt` gem stays: push
notifications use it to sign the FCM service-account grant.
