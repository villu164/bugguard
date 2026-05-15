require "test_helper"

class CredentialsTest < ActiveSupport::TestCase
  test "test credentials file exists" do
    assert File.exist?(Rails.root.join("config/credentials/test.key")),
      "config/credentials/test.key not found. Run: bin/rails credentials:edit --environment test"
  end

  test "test credentials loads successfully" do
    assert Rails.application.credentials.present?,
      "Credentials failed to load"
  end

  test "test_credentials marker is set to true" do
    assert_equal true, Rails.application.credentials.test_credentials,
      "test_credentials marker not set to true in config/credentials/test.yml.enc. Run: bin/rails credentials:edit --environment test"
  end
end
