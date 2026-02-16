# Nova Flow

Nova Flow is an AI-powered development workflow tool that coordinates [Cursor Background Agents](https://docs.cursor.com/background-agent) to take a team from idea to pull request. It provides a structured pipeline — **Intake, Plan, Build** — where AI agents handle planning and execution while humans stay in control of decisions.

## How It Works

1. **Intake** — Describe what you want to build in plain language. An AI agent asks clarifying questions and produces a structured plan (user story, scenarios, acceptance criteria).
2. **Plan** — Review and edit the generated plan. Attach design guidance (Figma links, screenshots) and generate technical implementation plans.
3. **Build** — Launch a Cursor Background Agent that implements the plan, commits code, and opens a pull request.

## Tech Stack

| Layer | Technology |
|---|---|
| Backend | Ruby on Rails 8.1 |
| Database | PostgreSQL (Heroku Postgres in production, Supabase in dev) |
| Frontend | Hotwire (Turbo + Stimulus) |
| Styling | Tailwind CSS |
| State machine | AASM |
| HTTP client | Faraday |
| Background jobs | Solid Queue |
| Cache | Redis (production) |
| Auth | Google OAuth2 (omniauth) |
| Hosting | Heroku |

## Prerequisites

- Ruby 3.3+
- Bundler
- A [Cursor API key](https://cursor.com/settings)
- Google OAuth2 credentials (for @launchpadlab.com SSO)

## Setup

```bash
cd nova-flow

# Install dependencies
bundle install

# Configure environment variables
cp .env.example .env
# Edit .env with your values (see Environment Variables below)

# Prepare the database
bin/rails db:prepare

# Start the development server (Rails + Tailwind watcher)
bin/dev
```

The app runs on **http://localhost:3001** by default.

## Environment Variables

| Variable | Description |
|---|---|
| `SUPABASE_DATABASE_URL` | PostgreSQL connection URI for local development |
| `CURSOR_API_KEY` | API key for Cursor Background Agents |
| `GITHUB_TOKEN` | GitHub PAT for PR status backfill and CI log fetching |
| `GITHUB_WEBHOOK_SECRET` | Secret for verifying GitHub webhook signatures |
| `GOOGLE_CLIENT_ID` | Google OAuth2 client ID |
| `GOOGLE_CLIENT_SECRET` | Google OAuth2 client secret |

## Deployment

Nova Flow is deployed on **Heroku** with automatic deploys from the `main` branch.

- **Production URL**: https://nova-flow-e69ca0b6e101.herokuapp.com/
- **Database**: Heroku Postgres (essential-0)
- **Redis**: Heroku Redis (mini) — used for Action Cable and caching
- **Migrations**: Auto-run on deploy via Procfile `release` phase

Push to `main` → GitHub → Heroku auto-deploys.

Production environment variables are set as Heroku Config Vars (see Heroku Dashboard > Settings).

## Authentication

- Google OAuth2 restricted to `@launchpadlab.com` accounts
- All authenticated users are equal project collaborators (no roles)
- Users are added to projects via the project membership UI

## CLI

Nova Flow includes a CLI (`bin/nova`) for managing projects and requests from the terminal.

### Projects

```bash
bin/nova project_create "My App" https://github.com/org/my-app
bin/nova project_list
bin/nova project_configure PROJECT_ID
bin/nova project_context PROJECT_ID --file path/to/context.md
```

### Requests

```bash
bin/nova request_create PROJECT_ID "Add user authentication"
bin/nova request_list PROJECT_ID
bin/nova request_status REQUEST_ID
bin/nova review REQUEST_ID          # Show agent conversation
bin/nova comment REQUEST_ID "Use JWT tokens"
bin/nova build REQUEST_ID           # Launch execution agent
bin/nova complete REQUEST_ID        # Mark complete and save execution
```

## Key Concepts

- **Project** — A codebase/repository with team collaborators
- **Request** — A unit of work that moves through the workflow pipeline
- **Plan** — A versioned implementation plan attached to a request
- **Design Guidance** — Figma links, design specs, and screenshots for the execution agent
- **Technical Guidance** — AI-generated implementation plan with technical details
- **Decomposition Plan** — Breaks large initiatives/epics into multiple smaller requests
- **Execution** — The result of a build: PR URL and summary

## Development

```bash
# Run tests
bundle exec rails test

# Lint
bin/rubocop

# Security scan
bin/brakeman
```

## Troubleshooting

See [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) for common issues including GitHub PR creation errors, agent troubleshooting, and more.
