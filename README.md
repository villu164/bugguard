> CAVEAT!!! - Mostly vibe coded and rough on the edges
I tested out, how feasible it is to use claude code to write rails. I started the first commands from gemini and gemini looked a bit lost (I think the blog posts were not up to date yet). Rails is still rails, and it now is shipped with more features and more goodies to get quickly off the ground. Deploy part via docker is also cool and I tried out deploying to local docker instance.
Regardless, I'm pretty happy with the results.

Self goals I set to myself with this project.
* Ruby on Rails 8.1
* Encrypted database fields
* Stripe integration and local callbacks
* Deployment flow
* Vibe coding with claude-code

Back to what claude thinks this project is about

# BugGuard

A vulnerability reporting platform with an embedded widget that allows external websites to collect security reports. Users subscribe to premium features via Stripe to access the widget.

## Overview

- **Widget Access**: Embedded widget for collecting bug reports from your website
- **Stripe Integration**: $5/month subscription model
- **Magic Link Authentication**: Email-based passwordless login
- **Webhook Processing**: Real-time Stripe event handling
- **Development Mode**: Admin bar for quick testing and email preview

## Prerequisites

- Ruby 4.0.2
- Rails 8.1.3
- PostgreSQL
- Stripe account
- Node.js (for asset compilation)

## Local Setup

### 1. Clone and Install Dependencies

```bash
git clone <repository>
cd bugguard
bundle install
npm install
```

### 2. Database Setup

```bash
rails db:create
rails db:migrate
```

### 3. Credentials Configuration

Generate credentials file:
```bash
EDITOR=nano rails credentials:edit
```

Add the following configuration (replace with your actual Stripe keys):

```yaml
# Development Stripe Keys (from https://dashboard.stripe.com/test/apikeys)
stripe:
  webhook_secret: whsec_xxxxxxxxxxxxxxxxxxxxx
  price_id: price_xxxxxxxxxxxxxxxxxxxxx

# Example for testing:
# 1. Create a product in Stripe dashboard
# 2. Create a price for that product (€5/month recommended)
# 3. Create a webhook endpoint pointing to http://localhost:3000/webhooks/stripe
# 4. Copy the webhook secret and price_id below

# Optional: Your Stripe secret key (for development, use test key)
# stripe:
#   secret_key: sk_test_xxxxxxxxxxxxxxxxxxxxx
```

### 4. Start the Server

```bash
./bin/dev
```

This starts:
- Rails server on http://localhost:3000
- Vite dev server for assets
- Stripe webhook listener (if `stripe` CLI is installed)

## Stripe Webhook Setup (Local Testing)

### Option A: Using Stripe CLI (Recommended)

1. Install Stripe CLI: https://stripe.com/docs/stripe-cli
2. Authenticate: `stripe login`
3. Forward webhooks: `stripe listen --forward-to localhost:3000/webhooks/stripe`
4. Note the webhook signing secret and add to credentials

### Option B: Using ngrok

1. Install ngrok: https://ngrok.com/
2. Start tunnel: `ngrok http 3000`
3. Set webhook URL in Stripe dashboard to `https://[your-ngrok-url]/webhooks/stripe`

## Key Features

### Authentication

- **Login**: Email-based magic links (no passwords)
- **Signup**: Email from Stripe checkout automatically creates account
- **Logout**: Available from dashboard header

### Payment Flow

1. User enters email at `/billing/checkout_premium`
2. Redirected to Stripe checkout
3. After payment, redirected to confirmation page
4. Login link sent via email
5. User logs in and accesses dashboard

### Widget Integration

```html
<!-- Embed in external website -->
<div id="bugguard-widget"></div>
<script src="https://bugguard.example.com/api/v1/widgets/embed?key=USER_ID" async></script>
```

## Development Features

### Admin Bar (Development Only)

When running in development mode, an admin bar appears at the top of every page with:

- **Create Test User**: Quickly create a user account
- **Create Test Subscription**: Assign a subscription to a user
- **View Emails**: Opens letter_opener to see sent emails
- **Test Data**: Pre-filled forms to skip repetitive setup

Access at: http://localhost:3000 (visible in development only)

### Email Preview

Emails are captured locally using letter_opener:
```bash
# View sent emails at:
http://localhost:3000/letter_opener
```

## Testing

### Run All Tests

```bash
bin/rails test
```

### Run Specific Test Suite

```bash
bin/rails test test/integration/stripe_webhook_test.rb
bin/rails test test/jobs/stripe_webhook_job_test.rb
```

### Test Coverage

- **66 tests** covering:
  - Stripe integration & webhooks
  - Payment flow
  - Authentication
  - Widget authorization
  - Email delivery

## Deployment

### Using Kamal

```bash
# Setup production environment
kamal setup

# Deploy
kamal deploy
```

#### Production Credentials

Update with your production Stripe keys:

```yaml
stripe:
  webhook_secret: whsec_live_xxxxxxxxxxxxxxxxxxxxx
  price_id: price_live_xxxxxxxxxxxxxxxxxxxxx

db:
  user: bugguard
  password: super_secure_password_123
  name: bugguard_production
  url: postgres://bugguard:super_secure_password_123@bugguard-db/bugguard_production
```

## Environment Variables (Optional)

For Docker deployment, set environment variables instead of credentials:

```bash
export RAILS_MASTER_KEY=xxx  # Your credentials encryption key
export STRIPE_WEBHOOK_SECRET=whsec_xxx
export STRIPE_PRICE_ID=price_xxx
```

## Troubleshooting

### Webhook Not Receiving Events

1. Check credentials: `rails credentials:show`
2. Verify price_id is not a product_id
3. Check Stripe webhook endpoint is active
4. Use Stripe dashboard "Send test event" feature

### Email Not Sending

1. Check letter_opener: http://localhost:3000/letter_opener
2. Check Rails logs: `tail -f log/development.log`
3. For test: `ActionMailer::Base.deliveries.last`

### Login Link Not Working

1. Verify email was sent via letter_opener
2. Check token expiration (24 hours)
3. Check database for login_tokens

## Project Structure

```
app/
├── controllers/      # Request handlers
├── models/          # Data models & business logic
├── views/           # HTML templates
├── jobs/            # Background jobs (Stripe webhooks)
├── services/        # Services (StripeConfig)
├── helpers/         # View helpers (StripeHelper)
└── mailers/         # Email templates

db/
├── migrate/         # Database migrations
└── schema.rb        # Current schema

config/
├── credentials.yml.enc  # Encrypted credentials
├── routes.rb           # URL routing
└── initializers/       # Stripe configuration

test/
├── integration/     # Feature tests
├── jobs/           # Job tests
└── models/         # Model tests
```

## Architecture

### Core Models

- **User**: Account with email, password, Stripe metadata
- **Subscription**: Stripe subscription tracking with status
- **LoginToken**: Magic link tokens (24hr expiration)
- **WebhookLog**: Audit trail of Stripe webhooks

### Key Flows

1. **Checkout → Payment → Email**
   - Form submission → Stripe checkout session → Webhook → User created → Login email sent

2. **Widget Access Control**
   - Widget request → Check user subscription → Return widget or 403

3. **Webhook Processing**
   - Stripe event → WebhookLog → StripeWebhookJob → Update subscription/user

## Contributing

1. Write tests first
2. Implement feature
3. Verify all tests pass: `bin/rails test`
4. Commit with clear messages

## Support

For issues or questions:
- Check existing tests for usage examples
- Review Stripe documentation: https://stripe.com/docs
- Check Rails guides: https://guides.rubyonrails.org
