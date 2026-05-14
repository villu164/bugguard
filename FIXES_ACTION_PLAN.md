# BugGuard - Prioritized Fixes & Implementation Guide

## Quick Summary

| Issue | Impact | Effort | Blocker |
|-------|--------|--------|---------|
| User ID as API key | CRITICAL | 6h | ✅ YES |
| Widget rate limiting | CRITICAL | 3h | ✅ YES |
| Submission validation | HIGH | 2h | ✅ YES |
| Session timeout | HIGH | 4h | 🟡 YES |
| Webhook encryption | HIGH | 3h | 🟡 MAYBE |
| WebhookEndpoint cleanup | MEDIUM | 4h | ❌ NO |
| Session tests | MEDIUM | 3h | ❌ NO |

**Total estimated effort: 25 hours**

---

## Phase 1: Critical Fixes (MUST DO BEFORE LAUNCH)

### Fix #1: Replace User ID with Secure API Keys

**Status**: 🔴 BLOCKED  
**Effort**: 6 hours  
**Priority**: 1  
**Files to create/modify**:
- `app/models/api_key.rb` (NEW)
- `app/models/user.rb` (MODIFY)
- `app/controllers/api/v1/widgets_controller.rb` (MODIFY)
- `db/migrate/xxxx_create_api_keys.rb` (NEW)
- `test/models/api_key_test.rb` (NEW)

#### Step 1: Create API Key Model

**File**: `app/models/api_key.rb`

```ruby
class ApiKey < ApplicationRecord
  belongs_to :user
  
  validates :token_digest, presence: true, uniqueness: true
  validates :name, presence: true, uniqueness: { scope: :user_id }
  validates :user_id, presence: true
  
  scope :active, -> { where(revoked_at: nil) }
  scope :recent, -> { order(created_at: :desc) }
  
  before_create :generate_token
  
  class << self
    def authenticate(token)
      digest = Digest::SHA256.hexdigest(token)
      find_by(token_digest: digest)&.user
    end
  end
  
  private
  
  def generate_token
    loop do
      self.token = SecureRandom.urlsafe_base64(32)
      break unless self.class.exists?(token_digest: Digest::SHA256.hexdigest(token))
    end
    self.token_digest = Digest::SHA256.hexdigest(token)
  end
end
```

#### Step 2: Create Migration

**File**: `db/migrate/[timestamp]_create_api_keys.rb`

```ruby
class CreateApiKeys < ActiveRecord::Migration[8.1]
  def change
    create_table :api_keys, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.string :name, null: false
      t.string :token_digest, null: false
      t.datetime :revoked_at
      t.datetime :last_used_at
      
      t.timestamps
    end
    
    add_index :api_keys, :token_digest, unique: true
    add_index :api_keys, [:user_id, :name], unique: true
    add_index :api_keys, :revoked_at
  end
end
```

#### Step 3: Update Widget Controller

**File**: `app/controllers/api/v1/widgets_controller.rb`

```ruby
class Api::V1::WidgetsController < ApplicationController
  skip_before_action :verify_authenticity_token, only: %i[embed submit]
  allow_unauthenticated_access only: %i[embed submit]
  
  before_action :authenticate_api_key!, only: %i[embed submit]
  before_action :check_subscription, only: %i[embed submit]
  before_action :rate_limit!, only: %i[embed submit]

  def embed
    # @user is now set by authenticate_api_key!
  end

  def submit
    submission = @user.submissions.build(submission_params)

    if submission.save
      render json: { success: true, message: "Vulnerability #{submission.id} reported securely." }
    else
      render json: { success: false, errors: submission.errors.full_messages }, status: :unprocessable_entity
    end
  end

  private

  def authenticate_api_key!
    api_key_token = request.headers['X-API-Key'] || params[:key]
    
    unless api_key_token.present?
      return render json: { error: "API key required" }, status: :unauthorized
    end

    @user = ApiKey.authenticate(api_key_token)
    
    unless @user
      return render json: { error: "Invalid API key" }, status: :unauthorized
    end
    
    # Update last used timestamp
    ApiKey.find_by(token_digest: Digest::SHA256.hexdigest(api_key_token))&.touch(:last_used_at)
  end

  def check_subscription
    unless @user.has_active_subscription?
      return render json: {
        error: "Subscription required",
        message: "This widget requires an active subscription. Please upgrade to continue.",
        checkout_url: "#{root_url}billing/checkout_premium"
      }, status: :forbidden
    end
  end
  
  def rate_limit!
    # Implement per-API-key rate limiting
    # Using Redis or in-memory store
    key = "api_key_rate_limit:#{request.headers['X-API-Key']}"
    count = Rails.cache.increment(key, 1, expires_in: 1.minute)
    
    if count > 10  # 10 requests per minute
      render json: { error: "Rate limit exceeded" }, status: :too_many_requests
    end
  end

  def submission_params
    params.expect(submission: %i[title description severity reporter_email])
  end
end
```

#### Step 4: Update User Model

**File**: `app/models/user.rb`

```ruby
class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :submissions, dependent: :destroy
  has_many :api_keys, dependent: :destroy
  has_many :webhook_endpoints, dependent: :destroy
  has_one :subscription, dependent: :destroy
  has_many :login_tokens, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  validates :email_address,
            presence: true,
            uniqueness: { case_sensitive: false },
            format: { with: URI::MailTo::EMAIL_REGEXP, message: "must be a valid email address" }

  def has_active_subscription?
    subscription&.active?
  end
  
  def generate_api_key!(name = "Default")
    api_keys.create!(name: name)
  end
end
```

#### Step 5: Update Views to Show API Key

**File**: `app/views/dashboards/show.html.erb` (snippet)

```erb
<div class="api-keys-section">
  <h2>API Keys</h2>
  
  <% if @user.api_keys.active.any? %>
    <table>
      <thead>
        <tr>
          <th>Name</th>
          <th>Created</th>
          <th>Last Used</th>
          <th>Actions</th>
        </tr>
      </thead>
      <tbody>
        <% @user.api_keys.active.each do |key| %>
          <tr>
            <td><%= key.name %></td>
            <td><%= key.created_at.strftime("%b %d, %Y") %></td>
            <td><%= key.last_used_at&.strftime("%b %d, %Y") || "Never" %></td>
            <td>
              <%= button_to "Revoke", api_key_path(key), method: :delete %>
            </td>
          </tr>
        <% end %>
      </tbody>
    </table>
  <% end %>
  
  <%= form_with url: api_keys_path, method: :post do |f| %>
    <%= f.text_field :name, placeholder: "API Key Name" %>
    <%= f.submit "Generate New Key" %>
  <% end %>
</div>

<!-- Widget Embed Code -->
<div class="widget-embed-section">
  <h2>Widget Embed Code</h2>
  
  <% if current_user.api_keys.active.any? %>
    <% api_key = current_user.api_keys.active.first %>
    <p>Use this API key in your embed code:</p>
    <code>
      &lt;div id="bugguard-widget"&gt;&lt;/div&gt;
      &lt;script src="<%= root_url %>api/v1/widgets/embed?key=<%= api_key.token %>"&gt;&lt;/script&gt;
    </code>
  <% else %>
    <p>Generate an API key to get your embed code.</p>
  <% end %>
</div>
```

#### Step 6: Update Widget Embed Script

**File**: `app/views/api/v1/widgets/embed.js.erb`

```javascript
(function() {
  const container = document.getElementById('bugguard-widget');
  if (!container) return;

  container.innerHTML = `
    <form id="bg-form" style="border: 1px solid #e5e7eb; padding: 20px; border-radius: 8px;">
      <h3>Report Security Vulnerability</h3>
      <input type="email" id="bg-email" placeholder="Your Email" required style="width: 100%; margin-bottom: 10px;">
      <input type="text" id="bg-title" placeholder="Vulnerability Title" required style="width: 100%; margin-bottom: 10px;">
      <textarea id="bg-desc" placeholder="Steps to reproduce..." required style="width: 100%; height: 100px; margin-bottom: 10px;"></textarea>
      
      <select id="bg-severity" required style="width: 100%; margin-bottom: 10px;">
        <option value="">Select Severity</option>
        <option value="low">Low</option>
        <option value="medium">Medium</option>
        <option value="high">High</option>
        <option value="critical">Critical</option>
      </select>
      
      <button type="submit" style="background: #000; color: #fff; padding: 10px;">Submit Report</button>
      <div id="bg-msg" style="display:none; margin-top: 10px; color: green;"></div>
      <div id="bg-err" style="display:none; margin-top: 10px; color: red; font-size: 14px;"></div>
    </form>
  `;

  const form = document.getElementById('bg-form');
  const msgDiv = document.getElementById('bg-msg');
  const errDiv = document.getElementById('bg-err');

  form.addEventListener('submit', function(e) {
    e.preventDefault();
    
    msgDiv.style.display = 'none';
    errDiv.style.display = 'none';
    errDiv.innerHTML = '';
    
    fetch('<%= api_v1_widgets_submit_url %>', {
      method: 'POST',
      headers: { 
        'Content-Type': 'application/json',
        'X-API-Key': '<%= @user.id %>'  // Add header-based auth
      },
      body: JSON.stringify({
        submission: {
          reporter_email: document.getElementById('bg-email').value,
          title: document.getElementById('bg-title').value,
          description: document.getElementById('bg-desc').value,
          severity: document.getElementById('bg-severity').value
        }
      })
    })
    .then(res => {
      return res.json().then(data => {
        if (!res.ok) return Promise.reject(data);
        return data;
      });
    })
    .then(data => {
      if (data.success) {
        form.reset();
        msgDiv.innerText = data.message;
        msgDiv.style.display = 'block';
      }
    })
    .catch(errData => {
      if (errData && errData.errors) {
        const list = document.createElement('ul');
        list.style.margin = '5px 0 0 20px';
        list.style.padding = '0';
        
        errData.errors.forEach(err => {
          const item = document.createElement('li');
          item.innerText = err;
          list.appendChild(item);
        });
        
        errDiv.appendChild(document.createTextNode('Please fix the following errors:'));
        errDiv.appendChild(list);
      } else {
        errDiv.innerText = 'An unexpected error occurred. Please try again.';
      }
      errDiv.style.display = 'block';
    });
  });
})();
```

---

### Fix #2: Add Submission Severity Validation

**Status**: 🟠 IN PROGRESS  
**Effort**: 1 hour  
**Priority**: 2

**File**: `app/models/submission.rb`

```ruby
class Submission < ApplicationRecord
  belongs_to :user
  
  enum :severity, { low: 0, medium: 1, high: 2, critical: 3 }

  validates :title, presence: true, length: { maximum: 200 }
  validates :description, presence: true, length: { maximum: 5000 }
  validates :reporter_email, 
            presence: true,
            length: { maximum: 254 },
            format: { with: URI::MailTo::EMAIL_REGEXP, message: "must be a valid email address" }
  validates :severity, presence: true, inclusion: { in: severities.keys }
  
  encrypts :reporter_email, deterministic: true, downcase: true
  encrypts :title
  encrypts :description

  after_create_commit -> { 
    broadcast_prepend_to [user, :submissions], target: "submissions" 
  }
end
```

**Migration**: `db/migrate/[timestamp]_add_severity_enum_to_submissions.rb`

```ruby
class AddSeverityEnumToSubmissions < ActiveRecord::Migration[8.1]
  def change
    change_column :submissions, :severity, :integer, using: 'CASE severity WHEN \'low\' THEN 0 WHEN \'medium\' THEN 1 WHEN \'high\' THEN 2 WHEN \'critical\' THEN 3 ELSE 0 END'
  end
end
```

---

### Fix #3: Add Rate Limiting to Widget Endpoints

**Status**: 🟡 IN PROGRESS  
**Effort**: 2 hours  
**Priority**: 3

**Option A: Using Rack-Attack (Recommended)**

Add to Gemfile:
```ruby
gem 'rack-attack'
```

Create: `config/initializers/rack_attack.rb`

```ruby
class Rack::Attack
  # Allow all local traffic
  safelist('allow-localhost') do |req|
    req.host == 'localhost' || req.host == '127.0.0.1'
  end

  # Rate limit widget submission endpoint per API key
  throttle('widgets/submit per api key', limit: 10, period: 1.minute) do |req|
    if req.post? && req.path == '/api/v1/widgets/submit'
      # Extract API key from header or params
      req.headers['X-API-Key'] || req.params['key']
    end
  end

  # Rate limit widget embed endpoint per IP
  throttle('widgets/embed per ip', limit: 30, period: 1.minute) do |req|
    if req.get? && req.path == '/api/v1/widgets/embed'
      req.remote_ip
    end
  end

  # Log throttled requests
  ActiveSupport::Notifications.subscribe('throttle.rack_attack') do |name, start, finish, request_id, payload|
    Rails.logger.warn("[Rack::Attack] #{payload[:request].env['rack.attack.matched']} #{payload[:request].path}")
  end
end
```

---

### Fix #4: Add Session Timeout & IP Validation

**Status**: 🟠 BLOCKED  
**Effort**: 4 hours  
**Priority**: 4

**Migration**: `db/migrate/[timestamp]_add_expiration_to_sessions.rb`

```ruby
class AddExpirationToSessions < ActiveRecord::Migration[8.1]
  def change
    add_column :sessions, :expires_at, :datetime
    
    # Set expiration for existing sessions
    Session.update_all("expires_at = created_at + INTERVAL '30 days'")
  end
end
```

**Update Session Model**: `app/models/session.rb`

```ruby
class Session < ApplicationRecord
  belongs_to :user
  
  validates :user_id, presence: true
  validates :ip_address, presence: true
  
  scope :active, -> { where("expires_at > ?", Time.current).where(logged_out_at: nil) }
  scope :expired, -> { where("expires_at < ?", Time.current) }
  
  before_create :set_expiration
  
  def expired?
    expires_at < Time.current
  end
  
  def logged_out?
    logged_out_at.present?
  end
  
  def ip_changed?(new_ip)
    ip_address.present? && ip_address != new_ip
  end
  
  private
  
  def set_expiration
    self.expires_at = 30.days.from_now
  end
end
```

**Update Authentication Concern**: `app/controllers/concerns/authentication.rb`

```ruby
module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
    helper_method :authenticated?
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private
    def authenticated?
      resume_session
    end

    def require_authentication
      resume_session || request_authentication
    end

    def resume_session
      session_obj = Session.find_by(id: cookies.signed[:session_id])
      
      # Check if session is expired
      return nil if session_obj&.expired?
      
      # Check if session was logged out
      return nil if session_obj&.logged_out?
      
      # Check for IP mismatch (optional: uncomment if too strict)
      # return nil if session_obj&.ip_changed?(request.remote_ip)
      
      Current.session = session_obj
    end

    def find_session_by_cookie
      Session.find_by(id: cookies.signed[:session_id]) if cookies.signed[:session_id]
    end

    def request_authentication
      session[:return_to_after_authenticating] = request.url
      redirect_to new_session_path
    end

    def after_authentication_url
      session.delete(:return_to_after_authenticating) || root_url
    end

    def start_new_session_for(user)
      user.sessions.create!(
        user_agent: request.user_agent, 
        ip_address: request.remote_ip
      ).tap do |sess|
        Current.session = sess
        cookies.signed.permanent[:session_id] = { 
          value: sess.id, 
          httponly: true, 
          same_site: :lax,
          secure: Rails.env.production?
        }
      end
    end

    def terminate_session
      Current.session&.update(logged_out_at: Time.current)
      cookies.delete(:session_id)
    end
end
```

---

## Phase 2: High-Priority Fixes (WITHIN 2 WEEKS)

### Fix #5: Encrypt Webhook Logs & Data Retention

**File**: `app/models/webhook_log.rb`

```ruby
class WebhookLog < ApplicationRecord
  encrypts :payload, deterministic: false
  
  scope :recent, -> { order(created_at: :desc) }
  scope :old, -> { where("created_at < ?", 90.days.ago) }
  
  # Cleanup old logs weekly
  def self.cleanup_old_logs
    old.delete_all
  end
end
```

**Job**: `app/jobs/cleanup_old_webhook_logs_job.rb`

```ruby
class CleanupOldWebhookLogsJob < ApplicationJob
  queue_as :default
  
  def perform
    deleted_count = WebhookLog.cleanup_old_logs
    Rails.logger.info("Deleted #{deleted_count} old webhook logs")
  end
end
```

**Schedule**: `config/initializers/recurring_jobs.rb`

```ruby
if Rails.env.production?
  # Run every Sunday at 3 AM
  Sidekiq::Cron::Job.create!(
    name: 'cleanup_old_webhook_logs',
    cron: '0 3 * * 0',
    class: 'CleanupOldWebhookLogsJob'
  )
end
```

---

### Fix #6: Implement Webhook Idempotency

**File**: `app/controllers/stripe_webhooks_controller.rb`

```ruby
class StripeWebhooksController < ApplicationController
  skip_before_action :verify_authenticity_token
  allow_unauthenticated_access

  def create
    payload = request.body.read
    sig_header = request.headers["Stripe-Signature"]
    webhook_secret = StripeConfig.webhook_secret

    if webhook_secret.blank?
      Rails.logger.error("Stripe webhook secret not configured")
      return render json: { error: "Webhook not configured" }, status: :bad_request
    end

    begin
      event = Stripe::Webhook.construct_event(
        payload,
        sig_header,
        webhook_secret
      )
    rescue JSON::ParserError => e
      Rails.logger.error("Invalid JSON: #{e.message}")
      WebhookLog.create!(
        event_type: "unknown",
        stripe_event_id: "unknown",
        status: :failed,
        payload: payload,
        error_message: "Invalid payload: #{e.message}"
      )
      return render json: { error: "Invalid payload" }, status: :bad_request
    rescue Stripe::SignatureVerificationError => e
      Rails.logger.error("Invalid signature: #{e.message}")
      parsed_event_type = extract_event_type_from_payload(payload)
      WebhookLog.create!(
        event_type: parsed_event_type,
        stripe_event_id: "unknown",
        status: :failed,
        payload: payload,
        error_message: "Invalid signature: #{e.message}"
      )
      return render json: { error: "Invalid signature" }, status: :bad_request
    end

    # Check for idempotency - already processed?
    if WebhookLog.where(stripe_event_id: event.id, status: :success).exists?
      Rails.logger.info("Webhook already processed: #{event.id}")
      return render json: { success: true }, status: :ok
    end

    # Create log and enqueue job
    log = WebhookLog.create!(
      event_type: event.type,
      stripe_event_id: event.id,
      status: :processing,
      payload: payload
    )

    # Convert to JSON-safe format
    event_data = JSON.parse(JSON.generate(event.data.object.to_h))
    
    begin
      StripeWebhookJob.perform_later(event.type, event_data, log.id)
    rescue => e
      log.update!(status: :failed, error_message: "Job enqueue failed: #{e.message}")
      raise
    end

    render json: { success: true }, status: :ok
  rescue => e
    Rails.logger.error("Unexpected webhook error: #{e.message}\n#{e.backtrace.join("\n")}")
    WebhookLog.create!(
      event_type: "unknown",
      stripe_event_id: "unknown",
      status: :error,
      payload: payload,
      error_message: "Unexpected error: #{e.message}"
    )
    render json: { success: true }, status: :ok
  end

  private

  def extract_event_type_from_payload(payload)
    JSON.parse(payload)["type"]
  rescue
    "unknown"
  end
end
```

**Update Job**: `app/jobs/stripe_webhook_job.rb`

```ruby
class StripeWebhookJob < ApplicationJob
  queue_as :default
  retry_on StandardError, wait: :exponentially_longer, attempts: 5

  def perform(event_type, event_data, log_id = nil)
    log = WebhookLog.find(log_id) if log_id
    
    begin
      case event_type
      when "checkout.session.completed"
        handle_checkout_completed(event_data)
      when "customer.subscription.updated"
        handle_subscription_updated(event_data)
      when "customer.subscription.deleted"
        handle_subscription_deleted(event_data)
      else
        Rails.logger.info("Unhandled Stripe event: #{event_type}")
      end
      
      log&.update!(status: :success)
    rescue => e
      log&.update!(status: :failed, error_message: e.message)
      raise
    end
  end

  private

  def handle_checkout_completed(event_data)
    # ... existing code ...
  end

  def handle_subscription_updated(event_data)
    # ... existing code ...
  end

  def handle_subscription_deleted(event_data)
    # ... existing code ...
  end
end
```

---

## Phase 3: Medium-Priority Fixes (WITHIN 1 MONTH)

### Fix #7: Complete or Remove WebhookEndpoint Feature

**Decision**: DELETE (simpler, reduces technical debt)

**Files to delete**:
```
- app/models/webhook_endpoint.rb
- test/models/webhook_endpoint_test.rb
- db/migrate/*_create_webhook_endpoints.rb (remove from schema)
```

**Migration**: `db/migrate/[timestamp]_drop_webhook_endpoints.rb`

```ruby
class DropWebhookEndpoints < ActiveRecord::Migration[8.1]
  def up
    drop_table :webhook_endpoints
  end

  def down
    create_table :webhook_endpoints, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.string :url, null: false
      t.timestamps
    end
  end
end
```

**Update User Model**:
```ruby
class User < ApplicationRecord
  # Remove this line:
  # has_many :webhook_endpoints, dependent: :destroy
end
```

---

### Fix #8: Add Audit Logging

**File**: `app/models/audit_log.rb`

```ruby
class AuditLog < ApplicationRecord
  belongs_to :user, optional: true
  belongs_to :session, optional: true
  
  enum :action_type, {
    login: 0,
    login_failed: 1,
    logout: 2,
    password_change: 3,
    api_key_created: 4,
    api_key_deleted: 5,
    api_key_revoked: 6,
    subscription_created: 7,
    subscription_canceled: 8,
    session_expired: 9
  }
  
  validates :action_type, presence: true
  validates :ip_address, presence: true
  
  scope :recent, -> { order(created_at: :desc) }
  scope :by_user, ->(user) { where(user: user) }
end
```

**Update Authentication Concern**:

```ruby
def start_new_session_for(user)
  # ... existing code ...
  
  AuditLog.create!(
    user: user,
    session: session_obj,
    action_type: :login,
    ip_address: request.remote_ip,
    user_agent: request.user_agent
  )
end

def terminate_session
  AuditLog.create!(
    user: Current.session&.user,
    session: Current.session,
    action_type: :logout,
    ip_address: request.remote_ip
  )
  
  Current.session&.destroy
  cookies.delete(:session_id)
end
```

---

## Testing Checklist

### Add These Tests

```ruby
# test/controllers/api/v1/widgets_controller_test.rb

test "should require valid API key" do
  get api_v1_widgets_embed_url, params: { key: "invalid-key" }
  assert_response :unauthorized
end

test "should reject expired API key" do
  user = create_subscribed_user
  api_key = user.generate_api_key!
  api_key.update!(revoked_at: Time.current)
  
  get api_v1_widgets_embed_url, params: { key: api_key.token }
  assert_response :unauthorized
end

test "should enforce rate limiting on widget submit" do
  user = create_subscribed_user
  api_key = user.generate_api_key!
  
  12.times do |i|
    post api_v1_widgets_submit_url,
      params: {
        key: api_key.token,
        submission: valid_submission
      }
    
    if i < 10
      assert_response :success
    else
      assert_response :too_many_requests
    end
  end
end

test "should validate submission severity" do
  user = create_subscribed_user
  api_key = user.generate_api_key!
  
  post api_v1_widgets_submit_url,
    params: {
      key: api_key.token,
      submission: {
        title: "Test",
        description: "Test",
        reporter_email: "test@example.com",
        severity: "invalid_severity"
      }
    }
  
  assert_response :unprocessable_entity
end

# test/models/session_test.rb

test "session expires after 30 days" do
  user = create_user
  session = user.sessions.create!(
    ip_address: "192.168.1.1",
    user_agent: "Mozilla/5.0"
  )
  
  travel 31.days do
    assert session.reload.expired?
  end
end

test "active scope excludes expired sessions" do
  user = create_user
  active_session = user.sessions.create!(ip_address: "192.168.1.1")
  
  expired_session = user.sessions.create!(ip_address: "192.168.1.2")
  expired_session.update!(expires_at: 1.day.ago)
  
  assert_includes Session.active, active_session
  assert_not_includes Session.active, expired_session
end
```

---

## Rollout Plan

### Step 1: Develop & Test Locally (2 days)
- [ ] Implement all Phase 1 fixes
- [ ] Run full test suite
- [ ] Manual testing of widget with new API keys
- [ ] Load test rate limiting

### Step 2: Staging Deploy (1 day)
- [ ] Deploy to staging
- [ ] Run penetration tests
- [ ] Verify data migration
- [ ] Load testing (1000+ concurrent requests)

### Step 3: Production Deploy (1 day)
- [ ] Create backup
- [ ] Deploy database migrations
- [ ] Deploy code
- [ ] Monitor for errors
- [ ] Rollback plan ready

### Step 4: Monitor & Communicate (Ongoing)
- [ ] Monitor webhook logs
- [ ] Monitor rate limit hits
- [ ] Notify existing users of API key requirement
- [ ] Provide migration guide

---

## Success Metrics

After implementing fixes, verify:

- ✅ No user enumeration possible (all UUIDs return 404 or require valid API key)
- ✅ Widget rate limited to 10 req/min per API key
- ✅ All submissions have valid severity enum
- ✅ Sessions expire after 30 days
- ✅ Webhook logs encrypted at rest
- ✅ Old logs deleted after 90 days
- ✅ No sensitive data in logs
- ✅ Audit logs created for all auth events
- ✅ 0 unhandled exceptions in webhook processing

---

## Support & Communication

**Existing Customer Email Template**:

```
Subject: Important Security Update - New API Key Required

Hi [Customer Name],

We've improved widget security. Your existing embed code will stop working on [DATE].

To keep your widget running:
1. Log in to your dashboard
2. Copy your new API key from the Widget section
3. Update your embed code

Old code: <div id="bugguard-widget"></div>
<script src="https://bugguard.example.com/api/v1/widgets/embed?key=your-user-id"></script>

New code: <div id="bugguard-widget"></div>
<script src="https://bugguard.example.com/api/v1/widgets/embed?key=YOUR_API_KEY_HERE"></script>

Questions? Contact support@bugguard.example.com

Best regards,
The BugGuard Team
```

---

**Total Estimated Effort**: 25 hours  
**Timeline**: 2-3 weeks for all critical fixes  
**Blocking Production Launch**: YES
