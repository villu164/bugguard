# Development Guide

## Quick Start

### 1. Setup Credentials

```bash
EDITOR=nano rails credentials:edit
```

Paste this template and fill in your values:

```yaml
stripe:
  webhook_secret: whsec_test_xxxxxxxxxxxxxxxxxxxxx
  price_id: price_1TX2a2Gj7cKU2L4RndPWDTtb
```

### 2. Create Database

```bash
rails db:create
rails db:migrate
```

### 3. Start Development Server

```bash
./bin/dev
```

This starts:
- Rails on http://localhost:3000
- Vite asset server
- Stripe webhook listener (if CLI installed)

## Development Admin Bar

The admin bar appears at the top of every page in development mode. It provides quick shortcuts for testing:

### 👤 Test User

Create a test user instantly:
- **Email**: Leave blank for auto-generated (testuser12345@example.com)
- **With Subscription**: Check to add active subscription
- Click "Create" to generate user

### 💳 Add Subscription

Add a subscription to an existing user:
1. Enter user email
2. Click "Add"
3. Creates a 1-month active subscription

### 🔑 Login As

Instantly log in as any user:
1. Enter user email
2. Click "Login"
3. You're authenticated as that user

### 📧 Emails

View all emails sent during development:
- Click "Emails" to open letter_opener
- Shows HTML and text versions
- Persists during session

### 📊 Stripe Test

Test card numbers for Stripe checkout:

| Scenario | Card Number | Result |
|----------|------------|--------|
| Success | 4242 4242 4242 4242 | ✓ Charges successfully |
| Declined | 4000 0000 0000 0002 | ✗ Card declined |
| 3D Secure | 4000 0025 0000 0003 | ⚠️ Requires verification |

- **Expiry**: Any future date (e.g., 12/25)
- **CVC**: Any 3 digits (e.g., 123)

## Complete Payment Flow (Manual Testing)

### Step 1: Create Test User

1. Use admin bar: 👤 Test User
2. Create user **without** subscription
3. Note the email address

### Step 2: Test Widget Authorization

1. Login as the test user (🔑 Login As)
2. Go to Dashboard
3. Copy embed code
4. Widget should NOT work yet (no subscription)

### Step 3: Complete Purchase

1. Go to http://localhost:3000/billing/checkout_premium
2. Enter the test user's email
3. Click "Continue to Payment"
4. Redirected to Stripe checkout
5. Use test card: 4242 4242 4242 4242
6. Fill in future date and any CVC
7. Click "Pay"

### Step 4: Verify Email

1. Click 📧 Emails in admin bar
2. Find email with subject "Login Link"
3. Copy login link (or login via admin bar)

### Step 5: Access Widget

1. Login with received link
2. Go to Dashboard
3. Copy embed code
4. Widget should now work
5. Logout button available in header

## Stripe Webhook Testing

### Setup (First Time)

1. Install Stripe CLI: https://stripe.com/docs/stripe-cli
2. Login: `stripe login`
3. Start listening: `stripe listen --forward-to localhost:3000/webhooks/stripe`
4. Copy webhook signing secret
5. Add to credentials: `rails credentials:edit`

```yaml
stripe:
  webhook_secret: whsec_xxxxxxxxxxxxxxxxxxxxx
```

### Test Webhook Events

The easiest way is to complete a real checkout flow:

1. Go to checkout page
2. Use test card 4242 4242 4242 4242
3. Complete payment
4. Webhook automatically fired
5. Check user creation via admin bar

### Verify Webhook Received

1. Go to http://localhost:3000/letter_opener
2. Look for "login link" email
3. Email only sent if webhook fired successfully

## Database Exploration

### Check User

```ruby
rails console
User.last  # See most recent user
User.find_by(email_address: "test@example.com")
```

### Check Subscription

```ruby
user = User.last
user.subscription  # Active, canceled, or past_due
user.subscription.stripe_subscription_id
```

### Check Emails Sent

```ruby
ActionMailer::Base.deliveries.last
ActionMailer::Base.deliveries.last.body
```

### Check Webhooks Logged

```ruby
WebhookLog.all
WebhookLog.where(status: :success)  # Only successful ones
WebhookLog.last.payload  # See webhook data
```

## Troubleshooting

### Webhook Not Arriving

**Symptom**: Email not sent after payment

**Fix**:
1. Verify webhook secret in credentials: `rails credentials:show`
2. Check terminal where `stripe listen` is running
3. Use `stripe trigger checkout.session.completed` to manually test
4. Check http://localhost:3000/letter_opener for errors

### Email Not Sent

**Symptom**: No email in letter_opener after user creation

**Check**:
```ruby
# In Rails console
ActionMailer::Base.deliveries  # Should see email
# OR check the webhook job
WebhookLog.last.status  # Should be "success"
```

### Login Link Not Working

**Symptom**: Clicked login link, got error

**Check**:
```ruby
user = User.find_by(email_address: "your@email.com")
user.login_tokens.active  # Should have 1 active token
token = user.login_tokens.active.first
token.expired?  # Should be false
```

### Widget Not Showing (Even With Subscription)

**Symptom**: Embed code renders but no widget

**Check**:
1. Are you logged in? (`Current.user` should exist)
2. Is user ID correct? Check embed code
3. Does user have active subscription? (admin bar → Add Subscription)
4. Check browser console for JS errors

## Testing Tips

### Quick Payment Cycle (30 seconds)

1. Use admin bar: 👤 Test User (leave email blank)
2. Note generated email
3. Go to `/billing/checkout_premium`
4. Enter that email
5. Stripe test: 4242 4242 4242 4242
6. Complete
7. Check 📧 Emails for login link
8. Click link or use 🔑 Login As

### Repeat Testing

Each test should use a fresh email:
- Admin bar generates random: testuser12345@example.com
- Or enter your own: test-timestamp@example.com

### Reset Database

```bash
rails db:drop
rails db:create
rails db:migrate
```

Then create new test users via admin bar.

## Performance Testing

### Load Testing Widget

1. Create subscription user
2. Get user ID from URL or database
3. Open browser dev tools
4. Insert widget 5 times on a page
5. Check Network tab for issues

### Email Delivery

1. Trigger 5 webhooks
2. Check letter_opener loads all emails
3. Verify no duplicates

## Debugging Stripe Events

### View Recent Events

```bash
stripe events list --limit 10
```

### Replay Event

```bash
stripe events replay evt_xxxxxxxxxxxxx
```

### View Webhook Deliveries

```bash
stripe webhook_endpoints list
# Get endpoint ID, then:
stripe webhook_endpoints list_failed_deliveries whep_xxxxx
```

## Code Navigation

### Key Files for Payment Flow

1. **Routes**: `config/routes.rb` - Webhook URL
2. **Controller**: `app/controllers/billing_controller.rb` - Checkout
3. **Webhook Handler**: `app/controllers/stripe_webhooks_controller.rb` - Receives events
4. **Job**: `app/jobs/stripe_webhook_job.rb` - Processes events
5. **Models**: `app/models/subscription.rb`, `app/models/login_token.rb`
6. **Views**: `app/views/billing/*.html.erb` - Payment pages

### Key Database Tables

```sql
SELECT * FROM users;  -- Accounts
SELECT * FROM subscriptions;  -- Active subscriptions
SELECT * FROM login_tokens;  -- Magic link tokens
SELECT * FROM webhook_logs;  -- Stripe event audit trail
```

## Common Development Tasks

### Create Admin User

```ruby
rails console
User.create!(email_address: "admin@example.com", password: "password123")
```

### Manually Create Subscription

```ruby
user = User.find_by(email_address: "user@example.com")
Subscription.create!(
  user: user,
  stripe_subscription_id: "sub_dev_123",
  stripe_customer_id: "cus_dev_123",
  status: :active,
  current_period_start: Time.current,
  current_period_end: 1.month.from_now
)
```

### View All Test Data

```ruby
rails console
puts "Users: #{User.count}"
puts "Subscriptions: #{Subscription.count}"
puts "Webhook Logs: #{WebhookLog.count}"
puts "Emails: #{ActionMailer::Base.deliveries.count}"
```

## Running Tests

```bash
# All tests
bin/rails test

# Specific file
bin/rails test test/integration/stripe_webhook_test.rb

# With verbose output
bin/rails test -v

# Watch for changes (requires gem)
bundle exec guard
```

## Resources

- [Stripe Dashboard](https://dashboard.stripe.com/test)
- [Stripe API Docs](https://stripe.com/docs/api)
- [Stripe Test Data](https://stripe.com/docs/testing)
- [Rails Guides](https://guides.rubyonrails.org)
