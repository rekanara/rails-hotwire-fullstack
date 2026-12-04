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
  end
end
