namespace :storage do
  desc "Create the S3 bucket (MinIO in development) when STORAGE_SERVICE=s3 and it is missing"
  task bucket: :environment do
    service = ActiveStorage::Blob.service
    next puts("storage: #{Rails.configuration.app.storage_service}, no bucket needed") unless service.respond_to?(:bucket)
    if service.bucket.exists?
      puts "storage: bucket #{service.bucket.name} exists"
    else
      service.bucket.create
      puts "storage: created bucket #{service.bucket.name}"
    end
    # Browsers PUT direct uploads (Trix attachments) to the bucket.
    service.client.client.put_bucket_cors(bucket: service.bucket.name, cors_configuration: { cors_rules: [
      { allowed_origins: [ Rails.configuration.app.app_url ], allowed_methods: %w[PUT GET], allowed_headers: %w[*],
        expose_headers: %w[ETag], max_age_seconds: 3600 }
    ] })
    puts "storage: CORS allows #{Rails.configuration.app.app_url}"
  rescue Aws::S3::Errors::NotImplemented
    puts "storage: CORS not configurable here (MinIO allows any origin by default)"
  rescue Seahorse::Client::NetworkingError => e
    warn "storage: #{e.message} (is MinIO running? docker compose up -d minio)"
  end
end
